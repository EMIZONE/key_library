import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import '../../domain/models/processed_key_image.dart';
import '../diagnostics.dart';
import 'key_geometry.dart';

/// Builds a deterministic descriptor from the top and bottom silhouette edges
/// of a canonically framed key blade.
///
/// The descriptor has twice [columns] entries: centered inward edge deviations
/// for the top edge, followed by the same for the bottom edge. It is L2
/// normalized so the existing cosine ranking and storage format still apply.
///
/// Masks may carry antialiased coverage (0-255). Edge crossings are measured
/// at half coverage with subpixel interpolation, and by default no spatial
/// smoothing is applied so narrow teeth keep their depth.
class TeethProfileExtractor {
  const TeethProfileExtractor({this.columns = 384, this.smoothingRadius = 0})
    : assert(columns > 1),
      assert(smoothingRadius >= 0);

  final int columns;

  /// Optional triangular filter radius. Zero keeps the extracted edges sharp.
  final int smoothingRadius;

  static const int _halfCoverage = 127;

  List<double> extract(ProcessedKeyImage image) {
    final mask = image.mask;
    final width = image.width;
    final height = image.height;
    var minX = width;
    var maxX = -1;
    for (var x = 0; x < width; x++) {
      for (var y = 0; y < height; y++) {
        if (mask[y * width + x] >= _halfCoverage) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          break;
        }
      }
    }
    if (maxX < minX) {
      throw StateError('Teeth profile is empty.');
    }

    final topAtX = List<double?>.filled(maxX - minX + 1, null);
    final bottomAtX = List<double?>.filled(maxX - minX + 1, null);
    for (var x = minX; x <= maxX; x++) {
      final top = _topEdge(mask, width, height, x);
      final bottom = _bottomEdge(mask, width, height, x);
      if (top != null && bottom != null && bottom > top) {
        topAtX[x - minX] = top;
        bottomAtX[x - minX] = bottom;
      }
    }
    _fillMissing(topAtX);
    _fillMissing(bottomAtX);
    if (topAtX.any((value) => value == null) ||
        bottomAtX.any((value) => value == null)) {
      throw StateError('Teeth profile has no usable columns.');
    }

    var topPixels = topAtX.map((value) => value!).toList(growable: false);
    var bottomPixels = bottomAtX.map((value) => value!).toList(growable: false);

    // Locate the shoulder from the width profile along the (straightened)
    // spine edge. A wide leading head/shoulder is excluded so the profile
    // covers the tooth-bearing blade region instead of the bow shape.
    final trimStart = _shoulderStart(topPixels, bottomPixels, image.spineSide);
    if (kKeyDiagnostics) {
      debugPrint(
        '[KeyGeometry] shoulder=$trimStart/${topPixels.length} '
        'spine=${image.spineSide.name} tip=${topPixels.length - 1}',
      );
    }
    if (trimStart > 0) {
      topPixels = topPixels.sublist(trimStart);
      bottomPixels = bottomPixels.sublist(trimStart);
    }

    // Remove the residual linear tilt of each silhouette edge before
    // resampling. Small differences in camera angle, perspective taper or
    // midline alignment leave a few pixels of slope along the blade; without
    // this detrending that slope dominates the centred curve and swamps the
    // tooth deviations when two captures are compared.
    topPixels = _detrend(topPixels);
    bottomPixels = _detrend(bottomPixels);

    // One stable descriptor format for every capture: mean-centred top and
    // bottom curves, matching the proven uniform baseline. No per-capture
    // geometry transform changes the descriptor representation.
    var topDepth = _resampleCentered(topPixels, columns);
    final bottomCentered = _resampleCentered(bottomPixels, columns);
    var bottomDepth = Float64List(columns);
    for (var i = 0; i < columns; i++) {
      bottomDepth[i] = -bottomCentered[i];
    }
    if (smoothingRadius > 0) {
      topDepth = _smooth(topDepth, smoothingRadius);
      bottomDepth = _smooth(bottomDepth, smoothingRadius);
      _centerInPlace(topDepth);
      _centerInPlace(bottomDepth);
    }
    // Face-down flips swap the two edges. Canonicalizing the ordering makes
    // both faces of the same teeth produce the same descriptor.
    if (_compareProfiles(topDepth, bottomDepth) < 0) {
      final swapped = topDepth;
      topDepth = bottomDepth;
      bottomDepth = swapped;
    }
    if (kKeyDiagnostics) {
      double maxOf(Float64List values) {
        var result = 0.0;
        for (final value in values) {
          if (value.abs() > result) result = value.abs();
        }
        return result;
      }

      double rmsOf(Float64List values) {
        var sum = 0.0;
        for (final value in values) {
          sum += value * value;
        }
        return math.sqrt(sum / values.length);
      }

      debugPrint(
        '[KeyProfile] columns=$columns len=${columns * 2} '
        'smoothing=$smoothingRadius '
        'topMax=${maxOf(topDepth).toStringAsFixed(3)} '
        'topRms=${rmsOf(topDepth).toStringAsFixed(3)} '
        'bottomMax=${maxOf(bottomDepth).toStringAsFixed(3)} '
        'bottomRms=${rmsOf(bottomDepth).toStringAsFixed(3)}',
      );
    }
    final vector = Float64List(columns * 2);
    var normSquared = 0.0;
    for (var i = 0; i < columns; i++) {
      vector[i] = topDepth[i];
      vector[columns + i] = bottomDepth[i];
      normSquared +=
          topDepth[i] * topDepth[i] + bottomDepth[i] * bottomDepth[i];
    }
    final norm = math.sqrt(normSquared);
    if (!norm.isFinite || norm < 1e-6) {
      throw StateError('Teeth profile is too flat to identify a key.');
    }
    for (var i = 0; i < vector.length; i++) {
      vector[i] /= norm;
    }
    return List<double>.unmodifiable(vector);
  }

  /// Position of the first row whose coverage reaches half foreground.
  static double? _topEdge(Uint8List mask, int width, int height, int x) {
    var row = 0;
    while (row < height && mask[row * width + x] < _halfCoverage) {
      row++;
    }
    if (row >= height) return null;
    if (row == 0) return 0.0;
    final previous = mask[(row - 1) * width + x];
    final current = mask[row * width + x];
    if (current == previous) return row.toDouble();
    final fraction =
        (_halfCoverage - previous) / (current - previous).toDouble();
    return (row - 1) + fraction.clamp(0.0, 1.0);
  }

  /// Position of the last row whose coverage reaches half foreground.
  static double? _bottomEdge(Uint8List mask, int width, int height, int x) {
    var row = height - 1;
    while (row >= 0 && mask[row * width + x] < _halfCoverage) {
      row--;
    }
    if (row < 0) return null;
    if (row == height - 1) return (height - 1).toDouble();
    final current = mask[row * width + x];
    final next = mask[(row + 1) * width + x];
    if (current == next) return row.toDouble();
    final fraction = (current - _halfCoverage) / (current - next).toDouble();
    return row + fraction.clamp(0.0, 1.0);
  }

  /// Detects a sustained, much wider leading head/shoulder from the width
  /// profile measured relative to the spine baseline.
  static int _shoulderStart(
    List<double> topPixels,
    List<double> bottomPixels,
    KeySpineSide spineSide,
  ) {
    // Matching captures always use the uniform tip-anchored geometry. Never
    // trim a variable leading region in fallback mode; doing so shifted the
    // profile start between captures of the same key.
    if (spineSide == KeySpineSide.none) return 0;
    final length = topPixels.length;
    if (length < 24) return 0;
    final xs = <double>[for (var i = 0; i < length; i++) i.toDouble()];
    final widths = List<double>.filled(length, 0);
    if (spineSide == KeySpineSide.none) {
      for (var i = 0; i < length; i++) {
        widths[i] = bottomPixels[i] - topPixels[i];
      }
    } else {
      final spinePixels = spineSide == KeySpineSide.bottom
          ? bottomPixels
          : topPixels;
      final teethPixels = spineSide == KeySpineSide.bottom
          ? topPixels
          : bottomPixels;
      final spineFit = fitProfileBaseline(xs, spinePixels);
      for (var i = 0; i < length; i++) {
        final spineY = spineFit.slope * i + spineFit.intercept;
        widths[i] = spineSide == KeySpineSide.bottom
            ? spineY - teethPixels[i]
            : teethPixels[i] - spineY;
      }
    }
    final positives = widths.where((value) => value > 0).toList()..sort();
    if (positives.isEmpty) return 0;
    final shaft = positives[(positives.length * 0.35).floor()];
    if (!shaft.isFinite || shaft <= 0) return 0;
    final wideThreshold = shaft * 1.8;
    final int wideStart;
    final int end;
    if (spineSide == KeySpineSide.none) {
      // Fallback keys may have teeth on both sides and no reliable head cue.
      // Preserve the conservative leading-region trim used before.
      if (widths.first <= wideThreshold) return 0;
      wideStart = 0;
      var cursor = 0;
      while (cursor < length && widths[cursor] > wideThreshold) {
        cursor++;
      }
      end = cursor;
    } else {
      // A rounded head can start narrow, widen, and then narrow into the
      // shaft. Trim the complete leading wide region relative to the spine.
      final maxStart = (length * 0.35).floor();
      var start = -1;
      for (var i = 0; i <= maxStart && i < length; i++) {
        if (widths[i] > wideThreshold) {
          start = i;
          break;
        }
      }
      if (start < 0) return 0;
      wideStart = start;
      var cursor = start;
      while (cursor < length && widths[cursor] > wideThreshold) {
        cursor++;
      }
      end = cursor;
    }
    final wideRun = end - wideStart;
    final minimumRun = math.max(3, (length * 0.03).floor());
    // A tiny blip can be a tall tooth; a real head/shoulder occupies a
    // substantial leading section. Keep a conservative limit so an unstable
    // spine fit cannot trim half the blade.
    final maximumTrim = spineSide == KeySpineSide.none ? 0.25 : 0.35;
    if (wideRun < minimumRun || end > length * maximumTrim) return 0;
    return math.min(end, length - 16);
  }

  /// Removes the least-squares linear trend and the mean from a pixel curve.
  static List<double> _detrend(List<double> values) {
    final n = values.length;
    if (n < 2) return values;
    final center = (n - 1) / 2.0;
    var sumY = 0.0;
    var sumXY = 0.0;
    for (var i = 0; i < n; i++) {
      final y = values[i];
      sumY += y;
      sumXY += (i - center) * y;
    }
    final mean = sumY / n;
    final slope = sumXY / (n * (n * n - 1) / 12.0);
    final result = List<double>.filled(n, 0.0);
    for (var i = 0; i < n; i++) {
      result[i] = values[i] - (mean + slope * (i - center));
    }
    return result;
  }

  /// Uniformly resamples raw values to [target] points and removes the mean.
  static Float64List _resampleCentered(List<double> values, int target) {
    final output = Float64List(target);
    final span = math.max(1, values.length - 1);
    for (var i = 0; i < target; i++) {
      final position = i / (target - 1) * span;
      final index = position.floor().clamp(0, span);
      final next = math.min(index + 1, span);
      final fraction = position - index;
      output[i] = _lerp(values[index], values[next], fraction);
    }
    _centerInPlace(output);
    return output;
  }

  static void _centerInPlace(Float64List values) {
    var sum = 0.0;
    for (final value in values) {
      sum += value;
    }
    final mean = sum / values.length;
    for (var i = 0; i < values.length; i++) {
      values[i] -= mean;
    }
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  static int _compareProfiles(Float64List a, Float64List b) {
    for (var i = 0; i < a.length; i++) {
      final diff = a[i] - b[i];
      if (diff.abs() < 1e-9) continue;
      return diff > 0 ? 1 : -1;
    }
    return 0;
  }

  static Float64List _smooth(Float64List values, int radius) {
    final result = Float64List(values.length);
    for (var i = 0; i < values.length; i++) {
      var sum = 0.0;
      var weight = 0;
      for (var offset = -radius; offset <= radius; offset++) {
        final index = (i + offset).clamp(0, values.length - 1);
        final w = radius + 1 - offset.abs();
        sum += values[index] * w;
        weight += w;
      }
      result[i] = sum / weight;
    }
    return result;
  }

  static void _fillMissing(List<double?> values) {
    var previous = -1;
    for (var i = 0; i < values.length; i++) {
      if (values[i] != null) {
        if (previous >= 0 && i - previous > 1) {
          final start = values[previous]!;
          final end = values[i]!;
          for (var j = previous + 1; j < i; j++) {
            values[j] = start + (end - start) * (j - previous) / (i - previous);
          }
        }
        previous = i;
      }
    }
    if (previous >= 0) {
      for (var j = previous + 1; j < values.length; j++) {
        values[j] = values[previous];
      }
    }
  }
}
