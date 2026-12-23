import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image/image.dart' as img;

import '../../../domain/models/capture_region.dart';
import '../../../domain/models/capture_quality.dart';
import '../../diagnostics.dart';
import '../pipeline_config.dart';
import '../reference_original.dart';
import 'dimple_band.dart';
import 'dimple_channel_descriptor.dart';

class DimplePoint {
  const DimplePoint({
    required this.u,
    required this.v,
    required this.radiusFraction,
    required this.radiusPx,
    required this.score,
    required this.x,
    required this.y,
  });

  /// Normalised position across the blade width (0..1).
  final double u;

  /// Normalised position along the blade length (0..1).
  final double v;

  /// Apparent radius relative to blade width.
  final double radiusFraction;

  /// Radius in rectified-face pixels (384 grid).
  final double radiusPx;
  final double score;
  final int x;
  final int y;
}

class DimplePreprocessResult {
  const DimplePreprocessResult._({
    required this.success,
    this.rgb,
    this.mask,
    this.thumbnailJpeg,
    this.diagnosticJpeg,
    this.originalJpeg,
    this.originalWidth,
    this.originalHeight,
    this.issues = const <CaptureIssue>[],
    this.points = const <DimplePoint>[],
  });

  factory DimplePreprocessResult.failure(List<CaptureIssue> issues) =>
      DimplePreprocessResult._(success: false, issues: issues);

  final bool success;
  final Uint8List? rgb;
  final Uint8List? mask;
  final Uint8List? thumbnailJpeg;
  final Uint8List? diagnosticJpeg;
  final Uint8List? originalJpeg;
  final int? originalWidth;
  final int? originalHeight;
  final List<CaptureIssue> issues;
  final List<DimplePoint> points;
}

/// Rectifies the dimple face of a key and detects circular dimples.
class DimpleEngine {
  const DimpleEngine({this.enableDiagnostics = kKeyDiagnostics});

  final bool enableDiagnostics;

  static const int faceSize = PipelineContract.dimpleFaceSize;
  static const int gridColumns = PipelineContract.dimpleGridColumns;
  static const int gridRows = PipelineContract.dimpleGridRows;

  DimplePreprocessResult processJpeg(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) {
    final total = Stopwatch()..start();
    // Camera stills are JPEG; fall back to format sniffing for other inputs
    // without letting a failed JPEG probe abort the fallback.
    img.Image? source;
    try {
      source = img.decodeJpg(jpegBytes);
    } on Object {
      source = null;
    }
    if (source == null) {
      try {
        source = img.decodeImage(jpegBytes);
      } on Object {
        source = null;
      }
    }
    if (source != null) {
      // bakeOrientation copies the whole photo when there is nothing to fix;
      // only pay for it when the photo carries a rotation.
      final exif = source.exif.imageIfd;
      if (exif.hasOrientation && exif.orientation != 1) {
        source = img.bakeOrientation(source);
      }
    }
    if (source == null) {
      return DimplePreprocessResult.failure(const <CaptureIssue>[
        CaptureIssue.decodeFailed,
      ]);
    }
    final decodeMs = total.elapsedMilliseconds;
    var mark = decodeMs;
    // Work from a 768 px guide crop for segmentation and rectification.
    const guideSize = 768;
    final crop = _cropGuide(source, region, guideSize);
    // The full decoded photo is no longer needed once the guide crop exists.
    source = null;
    final cropMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    final luma = _lumaOf(crop, guideSize);
    final mask = _segmentBlade(luma, guideSize);
    final segMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    if (mask == null) {
      if (kKeyDiagnostics)
        debugPrint('[KeyDimple] segmentation failed: no blade');
      return DimplePreprocessResult.failure(const <CaptureIssue>[
        CaptureIssue.keyNotFound,
      ]);
    }
    final frame = _rectify(crop, mask, guideSize);
    final rectifyMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    if (frame == null) {
      if (kKeyDiagnostics) debugPrint('[KeyDimple] rectification failed');
      return DimplePreprocessResult.failure(const <CaptureIssue>[
        CaptureIssue.keyNotFound,
      ]);
    }
    final rectified = frame.rgb;
    final rectifiedMask = frame.mask;
    final detection = DimpleDetector.detectDetailed(
      rectified,
      rectifiedMask,
      faceSize,
    );
    final circlesMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    final points = detection.points;
    if (points.isEmpty) {
      return DimplePreprocessResult.failure(const <CaptureIssue>[
        CaptureIssue.noDimples,
      ]);
    }
    // The descriptor compares the whole channel between the guide lines, so
    // it does not depend on the detected circles. Those are kept only for the
    // "Detección" tab and the diagnostic overlay.
    final channel = DimpleChannelDescriptor.analyze(
      rectified,
      rectifiedMask,
      faceSize,
      band: detection.band,
    );
    final channelMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    if (channel == null) {
      if (kKeyDiagnostics) debugPrint('[KeyDimple] channel analysis failed');
      return DimplePreprocessResult.failure(const <CaptureIssue>[
        CaptureIssue.noDimples,
      ]);
    }
    final cropImage = img.Image.fromBytes(
      width: guideSize,
      height: guideSize,
      bytes: crop.buffer,
      bytesOffset: crop.offsetInBytes,
      order: img.ChannelOrder.rgb,
    );
    final img.Image? displayCrop = enableDiagnostics
        ? img.copyResize(
            cropImage,
            width: faceSize,
            height: faceSize,
            interpolation: img.Interpolation.linear,
          )
        : null;
    final thumbnail = _encodeJpeg(
      img.copyResize(
        displayCrop ?? cropImage,
        width: 256,
        height: 256,
        interpolation: img.Interpolation.linear,
      ),
      quality: 82,
    );
    final thumbMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    // Detection overlays are debug-only; normal release builds skip both the
    // 512 px preview and the 832x512 diagnostic JPEG.
    final Uint8List? diagnostic = enableDiagnostics
        ? _buildDiagnostic(displayCrop!, rectified, points, detection, channel)
        : null;
    final diagMs = total.elapsedMilliseconds - mark;
    if (kKeyDiagnostics) {
      debugPrint(
        '[KeyPerf] dimple decode=${decodeMs}ms crop=${cropMs}ms seg=${segMs}ms '
        'rectify=${rectifyMs}ms circles=${circlesMs}ms '
        'channel=${channelMs}ms thumb=${thumbMs}ms diag=${diagMs}ms '
        'total=${total.elapsedMilliseconds}ms '
        'thumbnailBytes=${thumbnail.length} '
        'diagnosticBytes=${diagnostic?.length ?? 0}',
      );
      // In the worker isolate DebugLog.current is null, but debugPrint is
      // forwarded to the main isolate where the persistent log is installed.
      debugPrint(
        '[KeyDimple] points=${points.length} '
        'faceAspect=${frame.aspect.toStringAsFixed(2)} '
        'widthPx=${frame.widthPx.toStringAsFixed(1)} '
        'band=${detection.bandLeftFraction.toStringAsFixed(2)}-'
        '${detection.bandRightFraction.toStringAsFixed(2)} '
        'bandFromLines=${detection.bandFromLines} '
        'bandSource=${detection.bandSource.name} '
        'bandPx=${channel.band.left.round()}-${channel.band.right.round()} '
        'edge=${channel.edgeEnergy.toStringAsFixed(2)} '
        'positions=${points.map((p) => '${p.u.toStringAsFixed(2)},${p.v.toStringAsFixed(2)}:${p.radiusFraction.toStringAsFixed(3)}').join('|')}',
      );
    }
    final original = encodeReferenceOriginal(jpegBytes);
    return DimplePreprocessResult._(
      success: true,
      rgb: rectified,
      mask: rectifiedMask,
      thumbnailJpeg: thumbnail,
      diagnosticJpeg: diagnostic,
      originalJpeg: original?.bytes,
      originalWidth: original?.width,
      originalHeight: original?.height,
      points: points,
    );
  }

  /// Builds the L2-normalised channel descriptor (24×48 in v5) from a
  /// rectified face. Returns null when the channel has no usable detail.
  static List<double>? descriptorFromFace(Uint8List rgb, Uint8List mask) {
    final face = math.sqrt(mask.length).round();
    if (face <= 0 ||
        mask.length != face * face ||
        rgb.length != face * face * 3) {
      return null;
    }
    return DimpleChannelDescriptor.descriptorFromFace(rgb, mask, face);
  }

  static Uint8List _cropGuide(
    img.Image source,
    CaptureRegion? region,
    int size,
  ) {
    final double left;
    final double top;
    final double regionWidth;
    final double regionHeight;
    if (region != null && region.isUsable) {
      left = region.left * source.width;
      top = region.top * source.height;
      regionWidth = region.width * source.width;
      regionHeight = region.height * source.height;
    } else {
      final side =
          math.min(source.width, source.height) *
          PipelineContract.guideCropFraction;
      left = (source.width - side) / 2.0;
      top = (source.height - side) / 2.0;
      regionWidth = side;
      regionHeight = side;
    }
    // Resample the region straight from the decoded RGB bytes: area-average
    // when downscaling (nearest-neighbour from a 12 MP photo lost small
    // dimples to aliasing), bilinear when the region is already small. This
    // avoids materialising a full-resolution crop and the generic resize pass.
    final sw = source.width;
    final sh = source.height;
    final x0 = left.round().clamp(0, sw - 2);
    final y0 = top.round().clamp(0, sh - 2);
    final x1 = (left + regionWidth).round().clamp(x0 + 2, sw);
    final y1 = (top + regionHeight).round().clamp(y0 + 2, sh);
    final cropWidth = x1 - x0;
    final cropHeight = y1 - y0;
    final bytes = source.getBytes(order: img.ChannelOrder.rgb);
    final out = Uint8List(size * size * 3);
    var write = 0;
    if (cropWidth > size) {
      final stepX = cropWidth / size;
      final stepY = cropHeight / size;
      for (var y = 0; y < size; y++) {
        var sy0 = (y0 + y * stepY).floor();
        var sy1 = (y0 + (y + 1) * stepY).ceil();
        if (sy1 <= sy0) sy1 = sy0 + 1;
        if (sy0 < 0) sy0 = 0;
        if (sy1 > sh) sy1 = sh;
        if (sy1 <= sy0) sy0 = math.max(0, sy1 - 1);
        for (var x = 0; x < size; x++) {
          var sx0 = (x0 + x * stepX).floor();
          var sx1 = (x0 + (x + 1) * stepX).ceil();
          if (sx1 <= sx0) sx1 = sx0 + 1;
          if (sx0 < 0) sx0 = 0;
          if (sx1 > sw) sx1 = sw;
          if (sx1 <= sx0) sx0 = math.max(0, sx1 - 1);
          var r = 0;
          var g = 0;
          var b = 0;
          var count = 0;
          for (var sy = sy0; sy < sy1; sy++) {
            var i = (sy * sw + sx0) * 3;
            for (var sx = sx0; sx < sx1; sx++) {
              r += bytes[i];
              g += bytes[i + 1];
              b += bytes[i + 2];
              i += 3;
              count++;
            }
          }
          out[write++] = (r / count).round();
          out[write++] = (g / count).round();
          out[write++] = (b / count).round();
        }
      }
    } else {
      final stepX = cropWidth / size;
      final stepY = cropHeight / size;
      for (var y = 0; y < size; y++) {
        final fy = (y0 + (y + 0.5) * stepY - 0.5).clamp(
          y0.toDouble(),
          (y1 - 1).toDouble(),
        );
        final iy0 = fy.floor();
        final iy1 = math.min(iy0 + 1, y1 - 1);
        final ty = fy - iy0;
        for (var x = 0; x < size; x++) {
          final fx = (x0 + (x + 0.5) * stepX - 0.5).clamp(
            x0.toDouble(),
            (x1 - 1).toDouble(),
          );
          final ix0 = fx.floor();
          final ix1 = math.min(ix0 + 1, x1 - 1);
          final tx = fx - ix0;
          for (var c = 0; c < 3; c++) {
            final p00 = bytes[(iy0 * sw + ix0) * 3 + c];
            final p10 = bytes[(iy0 * sw + ix1) * 3 + c];
            final p01 = bytes[(iy1 * sw + ix0) * 3 + c];
            final p11 = bytes[(iy1 * sw + ix1) * 3 + c];
            final top = p00 + (p10 - p00) * tx;
            final bottom = p01 + (p11 - p01) * tx;
            out[write++] = (top + (bottom - top) * ty).round().clamp(0, 255);
          }
        }
      }
    }
    return out;
  }

  static Uint8List _lumaOf(Uint8List rgb, int size) {
    final out = Uint8List(size * size);
    for (var i = 0; i < out.length; i++) {
      final p = i * 3;
      out[i] = (0.299 * rgb[p] + 0.587 * rgb[p + 1] + 0.114 * rgb[p + 2])
          .round()
          .clamp(0, 255);
    }
    return out;
  }

  /// Otsu threshold against the guide border colour; returns the largest
  /// foreground component or null when no plausible blade is found.
  static Uint8List? _segmentBlade(Uint8List luma, int size) {
    final histogram = List<int>.filled(256, 0);
    var borderSum = 0.0;
    var borderCount = 0;
    final border = math.max(10, size ~/ 24);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final v = luma[y * size + x];
        histogram[v]++;
        if (x < border ||
            y < border ||
            x >= size - border ||
            y >= size - border) {
          borderSum += v;
          borderCount++;
        }
      }
    }
    final total = size * size;
    var sumAll = 0.0;
    for (var i = 0; i < 256; i++) {
      sumAll += i * histogram[i];
    }
    var sumBack = 0.0;
    var weightBack = 0;
    var bestVariance = -1.0;
    var threshold = 128;
    for (var t = 0; t < 256; t++) {
      weightBack += histogram[t];
      if (weightBack == 0) continue;
      final weightFore = total - weightBack;
      if (weightFore == 0) break;
      sumBack += t * histogram[t];
      final meanBack = sumBack / weightBack;
      final meanFore = (sumAll - sumBack) / weightFore;
      final diff = meanBack - meanFore;
      final variance = weightBack * weightFore * diff * diff;
      if (variance > bestVariance) {
        bestVariance = variance;
        threshold = t;
      }
    }
    final borderMean = borderCount == 0 ? 0.0 : borderSum / borderCount;
    final foregroundIsBright = borderMean <= threshold;
    final mask = Uint8List(size * size);
    var foregroundCount = 0;
    for (var i = 0; i < luma.length; i++) {
      final value = luma[i];
      final isFore = foregroundIsBright
          ? value > threshold
          : value <= threshold;
      if (isFore) {
        mask[i] = 255;
        foregroundCount++;
      }
    }
    if (foregroundCount < total * 0.015 || foregroundCount > total * 0.85) {
      return null;
    }
    // Keep the largest connected component.
    final labels = Int32List(size * size);
    var bestLabel = 0;
    var bestCount = 0;
    var nextLabel = 0;
    final stack = <int>[];
    for (var start = 0; start < mask.length; start++) {
      if (mask[start] == 0 || labels[start] != 0) continue;
      nextLabel++;
      var count = 0;
      labels[start] = nextLabel;
      stack.add(start);
      while (stack.isNotEmpty) {
        final current = stack.removeLast();
        count++;
        final x = current % size;
        final y = current ~/ size;
        if (x > 0) _push(mask, labels, current - 1, nextLabel, stack);
        if (x < size - 1) _push(mask, labels, current + 1, nextLabel, stack);
        if (y > 0) _push(mask, labels, current - size, nextLabel, stack);
        if (y < size - 1) _push(mask, labels, current + size, nextLabel, stack);
      }
      if (count > bestCount) {
        bestCount = count;
        bestLabel = nextLabel;
      }
    }
    if (bestCount < total * 0.015) return null;
    final result = Uint8List(size * size);
    var touches = 0;
    for (var i = 0; i < mask.length; i++) {
      if (labels[i] != bestLabel) continue;
      result[i] = 255;
      final x = i % size;
      final y = i ~/ size;
      if (x == 0 || y == 0 || x == size - 1 || y == size - 1) touches++;
    }
    if (touches > math.max(24, size ~/ 16)) return null;
    // Fill enclosed holes: dark dimples, grooves and reflections may fall
    // below the Otsu threshold and must remain part of the blade face.
    final outside = Uint8List(size * size);
    final queue = <int>[];
    void seed(int index) {
      if (result[index] != 0 || outside[index] != 0) return;
      outside[index] = 1;
      queue.add(index);
    }

    for (var x = 0; x < size; x++) {
      seed(x);
      seed((size - 1) * size + x);
    }
    for (var y = 0; y < size; y++) {
      seed(y * size);
      seed(y * size + size - 1);
    }
    var head = 0;
    while (head < queue.length) {
      final current = queue[head++];
      final x = current % size;
      final y = current ~/ size;
      if (x > 0) seed(current - 1);
      if (x < size - 1) seed(current + 1);
      if (y > 0) seed(current - size);
      if (y < size - 1) seed(current + size);
    }
    for (var i = 0; i < result.length; i++) {
      if (result[i] == 0 && outside[i] == 0) result[i] = 255;
    }
    return result;
  }

  static void _push(
    Uint8List mask,
    Int32List labels,
    int index,
    int label,
    List<int> stack,
  ) {
    if (mask[index] == 0 || labels[index] != 0) return;
    labels[index] = label;
    stack.add(index);
  }

  static _RectifiedFace? _rectify(
    Uint8List cropRgb,
    Uint8List mask,
    int srcSize,
  ) {
    var fgCount = 0;
    var sumX = 0.0;
    var sumY = 0.0;
    for (var y = 0; y < srcSize; y++) {
      for (var x = 0; x < srcSize; x++) {
        if (mask[y * srcSize + x] == 0) continue;
        fgCount++;
        sumX += x;
        sumY += y;
      }
    }
    if (fgCount < 200) return null;
    final cx = sumX / fgCount;
    final cy = sumY / fgCount;
    var covXX = 0.0;
    var covYY = 0.0;
    var covXY = 0.0;
    for (var y = 0; y < srcSize; y++) {
      for (var x = 0; x < srcSize; x++) {
        if (mask[y * srcSize + x] == 0) continue;
        final dx = x - cx;
        final dy = y - cy;
        covXX += dx * dx;
        covYY += dy * dy;
        covXY += dx * dy;
      }
    }
    final angle = 0.5 * math.atan2(2 * covXY, covXX - covYY);
    final axisX = math.cos(angle);
    final axisY = math.sin(angle);
    final perpX = -axisY;
    final perpY = axisX;
    var minAlong = double.infinity;
    var maxAlong = double.negativeInfinity;
    const bins = 64;
    final binMin = List<double>.filled(bins, double.infinity);
    final binMax = List<double>.filled(bins, double.negativeInfinity);
    for (var y = 0; y < srcSize; y++) {
      for (var x = 0; x < srcSize; x++) {
        if (mask[y * srcSize + x] == 0) continue;
        final dx = x - cx;
        final dy = y - cy;
        final a = dx * axisX + dy * axisY;
        if (a < minAlong) minAlong = a;
        if (a > maxAlong) maxAlong = a;
      }
    }
    final span = math.max(1e-6, maxAlong - minAlong);
    for (var y = 0; y < srcSize; y++) {
      for (var x = 0; x < srcSize; x++) {
        if (mask[y * srcSize + x] == 0) continue;
        final dx = x - cx;
        final dy = y - cy;
        final a = dx * axisX + dy * axisY;
        final p = dx * perpX + dy * perpY;
        final bin = (((a - minAlong) / span) * (bins - 1)).round().clamp(
          0,
          bins - 1,
        );
        if (p < binMin[bin]) binMin[bin] = p;
        if (p > binMax[bin]) binMax[bin] = p;
      }
    }
    final length = maxAlong - minAlong;
    if (!length.isFinite || length < srcSize * 0.15) return null;
    final widths = List<double>.filled(bins, 0);
    final mids = List<double>.filled(bins, 0);
    for (var i = 0; i < bins; i++) {
      if (binMax[i] >= binMin[i]) {
        widths[i] = binMax[i] - binMin[i] + 1;
        mids[i] = (binMax[i] + binMin[i]) / 2.0;
      }
    }
    // Shaft width and centre from the middle half of the blade (ignores the
    // possibly wider shoulder/collar and the rounded tip).
    final shaftWidths = <double>[];
    final shaftMids = <double>[];
    for (var i = (bins * 0.25).floor(); i <= (bins * 0.75).ceil(); i++) {
      if (i < 0 || i >= bins || widths[i] <= 0) continue;
      shaftWidths.add(widths[i]);
      shaftMids.add(mids[i]);
    }
    if (shaftWidths.length < 4) {
      if (kKeyDiagnostics)
        debugPrint('[KeyDimple] rectify: shaft widths empty');
      return null;
    }
    shaftWidths.sort();
    shaftMids.sort();
    final shaftWidth = shaftWidths[shaftWidths.length ~/ 2];
    final shaftCenter = shaftMids[shaftMids.length ~/ 2];
    if (!shaftWidth.isFinite || shaftWidth < 12) {
      if (kKeyDiagnostics) {
        debugPrint('[KeyDimple] rectify: invalid shaftWidth=$shaftWidth');
      }
      return null;
    }
    // Which end is the tip? The tip end is narrower on average than the
    // shoulder/collar end.
    double meanWidth(int from, int to) {
      var sum = 0.0;
      var n = 0;
      for (var i = from; i <= to; i++) {
        if (i < 0 || i >= bins || widths[i] <= 0) continue;
        sum += widths[i];
        n++;
      }
      return n == 0 ? 0 : sum / n;
    }

    final endBins = math.max(2, (bins * 0.12).round());
    final minEndWidth = meanWidth(0, endBins);
    final maxEndWidth = meanWidth(bins - 1 - endBins, bins - 1);
    final tipAtMin = minEndWidth <= maxEndWidth;
    // Direction along the axis pointing from the tip towards the shoulder.
    final shoulderSign = tipAtMin ? 1.0 : -1.0;
    final tipAlong = tipAtMin ? minAlong : maxAlong;
    // Fixed physical scale: 4.6 blade-widths fill the face height, with the
    // tip always anchored at the bottom.
    final pixelsPerWidth = faceSize / 4.6;
    final scale = pixelsPerWidth / shaftWidth;
    final rgbBytes = Uint8List(faceSize * faceSize * 3);
    final outMask = Uint8List(faceSize * faceSize);
    var maskCount = 0;
    var write = 0;
    for (var oy = 0; oy < faceSize; oy++) {
      final distanceFromTip = (faceSize - 1 - oy) / scale;
      final along = tipAlong + shoulderSign * distanceFromTip;
      for (var ox = 0; ox < faceSize; ox++) {
        final perp = shaftCenter + (ox - faceSize / 2.0) / scale;
        final fx = cx + axisX * along + perpX * perp;
        final fy = cy + axisY * along + perpY * perp;
        final sx = fx.round();
        final sy = fy.round();
        var r = 18;
        var g = 18;
        var b = 18;
        if (sx >= 0 &&
            sy >= 0 &&
            sx < srcSize &&
            sy < srcSize &&
            mask[sy * srcSize + sx] != 0) {
          final x0 = fx.floor().clamp(0, srcSize - 1);
          final y0 = fy.floor().clamp(0, srcSize - 1);
          final x1 = math.min(x0 + 1, srcSize - 1);
          final y1 = math.min(y0 + 1, srcSize - 1);
          final tx = fx - x0;
          final ty = fy - y0;
          final p00 = (y0 * srcSize + x0) * 3;
          final p10 = (y0 * srcSize + x1) * 3;
          final p01 = (y1 * srcSize + x0) * 3;
          final p11 = (y1 * srcSize + x1) * 3;
          double mix(int a, int b2, int c, int d) =>
              (a * (1 - tx) + b2 * tx) * (1 - ty) +
              (c * (1 - tx) + d * tx) * ty;
          r = mix(
            cropRgb[p00],
            cropRgb[p10],
            cropRgb[p01],
            cropRgb[p11],
          ).round().clamp(0, 255);
          g = mix(
            cropRgb[p00 + 1],
            cropRgb[p10 + 1],
            cropRgb[p01 + 1],
            cropRgb[p11 + 1],
          ).round().clamp(0, 255);
          b = mix(
            cropRgb[p00 + 2],
            cropRgb[p10 + 2],
            cropRgb[p01 + 2],
            cropRgb[p11 + 2],
          ).round().clamp(0, 255);
          outMask[oy * faceSize + ox] = 255;
          maskCount++;
        }
        rgbBytes[write++] = r;
        rgbBytes[write++] = g;
        rgbBytes[write++] = b;
      }
    }
    if (maskCount < fgCount * 0.2) {
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeyDimple] rectify: low mask coverage $maskCount/$fgCount '
          'shaft=$shaftWidth length=$length',
        );
      }
      return null;
    }
    return _RectifiedFace(
      rgb: rgbBytes,
      mask: outMask,
      widthPx: pixelsPerWidth,
      aspect: length / shaftWidth,
    );
  }

  static Uint8List _encodeJpeg(img.Image image, {required int quality}) {
    return Uint8List.fromList(img.encodeJpg(image, quality: quality));
  }

  /// Diagnostic image: guide crop (left), rectified face with the detected
  /// channel band (cyan = paired grooves, lime = relief window, magenta =
  /// fallback) and dimple circles (middle) and the contrast-equalised
  /// channel strip that actually feeds the descriptor (right).
  static Uint8List _buildDiagnostic(
    img.Image crop,
    Uint8List rectifiedRgb,
    List<DimplePoint> points,
    DimpleDetectionResult detection,
    DimpleChannelAnalysis channel,
  ) {
    const size = faceSize;
    const stripColumns = DimpleChannelDescriptor.stripWidth;
    const stripRows = DimpleChannelDescriptor.stripHeight;
    const previewScale = 2;
    const previewWidth = stripColumns * previewScale;
    final combined = img.Image(
      width: size * 2 + previewWidth,
      height: size,
      numChannels: 3,
    );
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final p = crop.getPixel(x, y);
        combined.setPixelRgb(x, y, p.r.toInt(), p.g.toInt(), p.b.toInt());
      }
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final i = (y * size + x) * 3;
        combined.setPixelRgb(
          size + x,
          y,
          rectifiedRgb[i],
          rectifiedRgb[i + 1],
          rectifiedRgb[i + 2],
        );
      }
    }
    // Channel band on the rectified face, colour-coded by how it was found:
    // cyan = paired guide lines, lime = strongest relief window, magenta =
    // centred fallback.
    final (int bandR, int bandG, int bandB) = switch (detection.band.source) {
      DimpleBandSource.lines => (0, 220, 255),
      DimpleBandSource.relief => (170, 255, 60),
      DimpleBandSource.fallback => (255, 80, 220),
    };
    final bandLeft = (size + detection.band.left.round()).clamp(
      size + 1,
      size * 2 - 2,
    );
    final bandRight = (size + detection.band.right.round()).clamp(
      size + 1,
      size * 2 - 2,
    );
    for (var y = 0; y < size; y++) {
      combined.setPixelRgb(bandLeft, y, bandR, bandG, bandB);
      combined.setPixelRgb(
        bandLeft + 1,
        y,
        (bandR * 0.75).round(),
        (bandG * 0.75).round(),
        (bandB * 0.75).round(),
      );
      combined.setPixelRgb(bandRight, y, bandR, bandG, bandB);
      combined.setPixelRgb(
        bandRight + 1,
        y,
        (bandR * 0.75).round(),
        (bandG * 0.75).round(),
        (bandB * 0.75).round(),
      );
    }
    for (final point in points) {
      _drawCircle(
        combined,
        size + point.x,
        point.y,
        point.radiusPx.round().clamp(3, 60),
        60,
        255,
        120,
      );
      _drawCircle(combined, size + point.x, point.y, 2, 255, 255, 255);
    }
    // Channel strip preview.
    final preview = channel.enhancedStrip;
    for (var sy = 0; sy < stripRows; sy++) {
      for (var sx = 0; sx < stripColumns; sx++) {
        final value = preview[sy * stripColumns + sx];
        for (var dy = 0; dy < previewScale; dy++) {
          for (var dx = 0; dx < previewScale; dx++) {
            combined.setPixelRgb(
              size * 2 + sx * previewScale + dx,
              sy * previewScale + dy,
              value,
              value,
              value,
            );
          }
        }
      }
    }
    return _encodeJpeg(combined, quality: 78);
  }

  static void _drawCircle(
    img.Image image,
    int cx,
    int cy,
    int radius,
    int r,
    int g,
    int b,
  ) {
    for (var angle = 0; angle < 360; angle += 4) {
      final rad = angle * math.pi / 180.0;
      final x = (cx + radius * math.cos(rad)).round();
      final y = (cy + radius * math.sin(rad)).round();
      if (x < 0 || y < 0 || x >= image.width || y >= image.height) continue;
      image.setPixelRgb(x, y, r, g, b);
      final x2 = (cx + (radius + 1) * math.cos(rad)).round();
      final y2 = (cy + (radius + 1) * math.sin(rad)).round();
      if (x2 < 0 || y2 < 0 || x2 >= image.width || y2 >= image.height) continue;
      image.setPixelRgb(x2, y2, r, g, b);
    }
  }
}

class _RectifiedFace {
  const _RectifiedFace({
    required this.rgb,
    required this.mask,
    required this.widthPx,
    required this.aspect,
  });

  final Uint8List rgb;
  final Uint8List mask;
  final double widthPx;
  final double aspect;
}

class DimpleDetectionResult {
  const DimpleDetectionResult({required this.points, required this.band});

  final List<DimplePoint> points;
  final DimpleBand band;

  double get bandLeftFraction => band.leftFraction;
  double get bandRightFraction => band.rightFraction;
  bool get bandFromLines => band.fromLines;
  DimpleBandSource get bandSource => band.source;
  double get faceWidthPx => band.faceWidthPx;
}

/// Circular-dimple detector restricted to the channel between the two
/// longitudinal guide lines of a dimple key. The circles are used only for
/// visual diagnostics; identification relies on [DimpleChannelDescriptor].
class DimpleDetector {
  const DimpleDetector._();

  static final List<double> _cos8 = List<double>.generate(
    8,
    (i) => math.cos(i * math.pi / 4),
  );
  static final List<double> _sin8 = List<double>.generate(
    8,
    (i) => math.sin(i * math.pi / 4),
  );
  static final List<double> _cos12 = List<double>.generate(
    12,
    (i) => math.cos(i * math.pi / 6),
  );
  static final List<double> _sin12 = List<double>.generate(
    12,
    (i) => math.sin(i * math.pi / 6),
  );

  static List<DimplePoint> detect(Uint8List rgb, Uint8List mask, int size) {
    return detectDetailed(rgb, mask, size).points;
  }

  static DimpleDetectionResult detectDetailed(
    Uint8List rgb,
    Uint8List mask,
    int size,
  ) {
    final g = size;
    final luma = Float64List(g * g);
    final m = Uint8List(g * g);
    for (var i = 0; i < g * g; i++) {
      m[i] = mask[i] == 0 ? 0 : 1;
      final p = i * 3;
      luma[i] = 0.299 * rgb[p] + 0.587 * rgb[p + 1] + 0.114 * rgb[p + 2];
    }
    var minX = g;
    var maxX = -1;
    for (var y = 0; y < g; y++) {
      for (var x = 0; x < g; x++) {
        if (m[y * g + x] == 0) continue;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
      }
    }
    final band = DimpleBandDetector.detect(rgb, mask, size);
    final faceWidth = band.faceWidthPx;
    final bandLeft = band.left;
    final bandRight = band.right;
    // 2. Illumination residual via masked box blur.
    final blurRadius = math.max(10, (g * 0.04).round());
    final integral = Float64List((g + 1) * (g + 1));
    final countIntegral = Int32List((g + 1) * (g + 1));
    for (var y = 0; y < g; y++) {
      var rowSum = 0.0;
      var rowCount = 0;
      for (var x = 0; x < g; x++) {
        final i = y * g + x;
        rowSum += luma[i];
        rowCount += m[i];
        final up = (y + 1) * (g + 1) + (x + 1);
        integral[up] = integral[up - (g + 1)] + rowSum;
        countIntegral[up] = countIntegral[up - (g + 1)] + rowCount;
      }
    }
    final residual = Float64List(g * g);
    for (var y = 0; y < g; y++) {
      final y0 = math.max(0, y - blurRadius);
      final y1 = math.min(g - 1, y + blurRadius);
      for (var x = minX; x <= maxX; x++) {
        final i = y * g + x;
        if (m[i] == 0) continue;
        final x0 = math.max(0, x - blurRadius);
        final x1 = math.min(g - 1, x + blurRadius);
        final sum =
            integral[(y1 + 1) * (g + 1) + (x1 + 1)] -
            integral[y0 * (g + 1) + (x1 + 1)] -
            integral[(y1 + 1) * (g + 1) + x0] +
            integral[y0 * (g + 1) + x0];
        final cnt =
            countIntegral[(y1 + 1) * (g + 1) + (x1 + 1)] -
            countIntegral[y0 * (g + 1) + (x1 + 1)] -
            countIntegral[(y1 + 1) * (g + 1) + x0] +
            countIntegral[y0 * (g + 1) + x0];
        if (cnt < 20) continue;
        residual[i] = luma[i] - sum / cnt;
      }
    }
    final gradX = Float64List(g * g);
    final gradY = Float64List(g * g);
    for (var y = 1; y < g - 1; y++) {
      for (var x = 1; x < g - 1; x++) {
        final i = y * g + x;
        if (m[i] == 0) continue;
        gradX[i] = (luma[i + 1] - luma[i - 1]) * 0.5;
        gradY[i] = (luma[i + g] - luma[i - g]) * 0.5;
      }
    }
    final cos8 = _cos8;
    final sin8 = _sin8;
    final cos12 = _cos12;
    final sin12 = _sin12;

    bool maskAt(double x, double y) {
      final xi = x.round();
      final yi = y.round();
      if (xi < 0 || yi < 0 || xi >= g || yi >= g) return false;
      return m[yi * g + xi] != 0;
    }

    double radialAlignment(double cx, double cy, double r, double sign) {
      var numerator = 0.0;
      var denominator = 0.0;
      var samples = 0;
      for (var i = 0; i < 12; i++) {
        final sx = cx + cos12[i] * r;
        final sy = cy + sin12[i] * r;
        final xi = sx.round();
        final yi = sy.round();
        if (xi < 1 || yi < 1 || xi >= g - 1 || yi >= g - 1) continue;
        final idx = yi * g + xi;
        if (m[idx] == 0) continue;
        final gx = gradX[idx];
        final gy = gradY[idx];
        final mag = math.sqrt(gx * gx + gy * gy);
        if (mag < 0.6) continue;
        final radial = gx * cos12[i] + gy * sin12[i];
        numerator += sign * radial;
        denominator += mag;
        samples++;
      }
      if (samples < 8 || denominator < 1e-6) return 0;
      return numerator / denominator;
    }

    double sampleResidual(double x, double y) {
      final xi = x.round();
      final yi = y.round();
      if (xi < 0 || yi < 0 || xi >= g || yi >= g) return 0.0;
      final idx = yi * g + xi;
      return m[idx] == 0 ? 0.0 : residual[idx];
    }

    // 3. Search candidates only in the central part of the channel band so
    // points sitting on the guide lines themselves are excluded.
    final bandWidthPx = math.max(1.0, bandRight - bandLeft);
    final bandInset = bandWidthPx * 0.20;
    final xStart = math.max(minX + 2, (bandLeft + bandInset).ceil());
    final xStop = math.min(maxX - 2, (bandRight - bandInset).floor());
    final minRadius = math.max(3, (faceWidth * 0.032).round());
    final maxRadius = math.max(minRadius + 1, (faceWidth * 0.11).ceil());
    final radii = <int>[for (var r = minRadius; r <= maxRadius; r++) r];
    final yStartSearch = (g * 0.10).round();
    final yStopSearch = (g * 0.97).round();
    final candidates = <_Candidate>[];
    final sectorMeans = Float64List(8);
    for (var y = yStartSearch; y <= yStopSearch; y++) {
      for (var x = xStart; x <= xStop; x++) {
        final centerIdx = y * g + x;
        if (m[centerIdx] == 0) continue;
        final xd = x.toDouble();
        final yd = y.toDouble();
        var best = _Candidate(0, 0, 0, 0);
        for (final r in radii) {
          final rf = r.toDouble();
          if (!maskAt(xd + 0.5 * rf, yd) ||
              !maskAt(xd - 0.5 * rf, yd) ||
              !maskAt(xd, yd + 0.5 * rf) ||
              !maskAt(xd, yd - 0.5 * rf)) {
            continue;
          }
          final innerMean =
              (residual[centerIdx] +
                  sampleResidual(xd + 0.45 * rf, yd) +
                  sampleResidual(xd - 0.45 * rf, yd) +
                  sampleResidual(xd, yd + 0.45 * rf) +
                  sampleResidual(xd, yd - 0.45 * rf)) /
              5.0;
          var sectorCount = 0;
          var outerMean = 0.0;
          var outerCount = 0;
          var ringMaskHits = 0;
          for (var s = 0; s < 8; s++) {
            var sum = 0.0;
            var c = 0;
            for (var multIndex = 0; multIndex < 2; multIndex++) {
              final mult = multIndex == 0 ? 1.25 : 1.6;
              final sx = xd + cos8[s] * rf * mult;
              final sy = yd + sin8[s] * rf * mult;
              final xi = sx.round();
              final yi = sy.round();
              if (xi < 0 || yi < 0 || xi >= g || yi >= g) continue;
              if (m[yi * g + xi] == 0) continue;
              sum += residual[yi * g + xi];
              c++;
              ringMaskHits++;
            }
            if (c > 0) {
              final mean = sum / c;
              sectorMeans[sectorCount++] = mean;
              outerMean += mean;
              outerCount++;
            }
          }
          if (outerCount < 8 || ringMaskHits < 15) continue;
          outerMean /= outerCount;
          final contrast = innerMean - outerMean;
          if (contrast.abs() < 5.0) continue;
          var agree = 0;
          for (var i = 0; i < sectorCount; i++) {
            if ((innerMean - sectorMeans[i]) * contrast > 0) agree++;
          }
          final consistency = agree / sectorCount;
          if (consistency < 0.80) continue;
          final alignment = radialAlignment(
            xd,
            yd,
            rf,
            contrast > 0 ? -1.0 : 1.0,
          );
          if (alignment < 0.35) continue;
          final score =
              contrast.abs() *
              (0.25 + 0.75 * consistency * consistency) *
              (0.4 + 0.6 * alignment) *
              math.sqrt(rf);
          if (score > best.score) {
            best = _Candidate(xd, yd, rf, score);
          }
        }
        if (best.score > 0) candidates.add(best);
      }
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));
    final kept = <_Candidate>[];
    final minSeparation = math.max(5.0, faceWidth * 0.055);
    for (final candidate in candidates) {
      if (kept.length >= 12) break;
      final conflict = kept.any((existing) {
        final dx = existing.x - candidate.x;
        final dy = existing.y - candidate.y;
        final minDist = math.max(
          math.max(existing.r, candidate.r) * 2.0,
          minSeparation,
        );
        return dx * dx + dy * dy < minDist * minDist;
      });
      if (!conflict) kept.add(candidate);
    }
    final bandCenter = (bandLeft + bandRight) / 2.0;
    final points = <DimplePoint>[];
    if (kept.isNotEmpty) {
      final topScore = kept.first.score;
      final filtered = kept
          .where((candidate) => candidate.score >= topScore * 0.42)
          .toList(growable: false);
      for (final candidate in filtered) {
        final u = (0.5 + (candidate.x - bandCenter) / bandWidthPx)
            .clamp(0.0, 1.0)
            .toDouble();
        // v is anchored at the tip (bottom) and scaled by the fixed physical
        // face height (4.6 blade widths).
        final v = ((g - 1 - candidate.y) / g).clamp(0.0, 1.0).toDouble();
        points.add(
          DimplePoint(
            u: u,
            v: v,
            radiusFraction: (candidate.r / faceWidth).toDouble(),
            radiusPx: candidate.r,
            score: candidate.score,
            x: candidate.x.round(),
            y: candidate.y.round(),
          ),
        );
      }
    }
    return DimpleDetectionResult(
      points: List<DimplePoint>.unmodifiable(points),
      band: band,
    );
  }
}

class _Candidate {
  const _Candidate(this.x, this.y, this.r, this.score);
  final double x;
  final double y;
  final double r;
  final double score;
}
