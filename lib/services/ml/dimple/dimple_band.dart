import 'dart:math' as math;
import 'dart:typed_data';

/// Longitudinal channel between the two guide lines of a dimple key,
/// expressed in rectified-face pixel coordinates.
class DimpleBand {
  const DimpleBand({
    required this.left,
    required this.right,
    required this.fromLines,
    required this.faceWidthPx,
    required this.minX,
    required this.maxX,
  });

  final double left;
  final double right;
  final bool fromLines;
  final double faceWidthPx;
  final int minX;
  final int maxX;

  double get width => math.max(1.0, right - left);
  double get center => (left + right) / 2.0;

  double get leftFraction =>
      ((left - minX) / math.max(1e-6, faceWidthPx)).clamp(0.0, 1.0).toDouble();
  double get rightFraction =>
      ((right - minX) / math.max(1e-6, faceWidthPx)).clamp(0.0, 1.0).toDouble();
}

/// Finds the two persistent longitudinal guide lines (grooves) on a
/// rectified dimple face.
///
/// Each guide line appears as a pair of opposite-sign horizontal edges that
/// stay aligned along most of the blade. When no reliable pair of lines is
/// found, a band centred on the rectified shaft is returned instead.
class DimpleBandDetector {
  const DimpleBandDetector._();

  static DimpleBand detect(Uint8List rgb, Uint8List mask, int size) {
    final g = size;
    if (g < 16 || mask.length != g * g || rgb.length != g * g * 3) {
      return _degenerate(g);
    }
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
    if (maxX < minX) return _degenerate(g);
    final faceWidth = _medianRowWidth(m, g, minX, maxX);

    // Pair persistent opposite-sign horizontal edge columns whose separation
    // matches a thin groove.
    final yStart = (g * 0.12).round();
    final yEnd = (g * 0.88).round();
    final edgeScore = List<double>.filled(g, 0);
    final edgeSign = List<double>.filled(g, 0);
    var maxEdgeScore = 0.0;
    for (var x = math.max(minX + 1, 2); x <= math.min(maxX, g - 2); x++) {
      var maskedRows = 0;
      var strongRows = 0;
      var sumAbs = 0.0;
      var signSum = 0.0;
      for (var y = yStart; y < yEnd; y++) {
        final idx = y * g + x;
        if (m[idx] == 0 || m[idx - 1] == 0) continue;
        maskedRows++;
        final diff = luma[idx] - luma[idx - 1];
        final absDiff = diff.abs();
        sumAbs += absDiff;
        if (absDiff > 9.0) {
          strongRows++;
          signSum += diff;
        }
      }
      if (maskedRows < (yEnd - yStart) * 0.35 || strongRows < 8) continue;
      final persistence = strongRows / maskedRows;
      final meanAbs = sumAbs / maskedRows;
      final signConsistency = signSum.abs() / (strongRows * 1.0);
      if (persistence < 0.42 || meanAbs < 4.0 || signConsistency < 0.55) {
        continue;
      }
      final score = meanAbs * persistence * signConsistency;
      edgeScore[x] = score;
      edgeSign[x] = signSum > 0 ? 1 : -1;
      if (score > maxEdgeScore) maxEdgeScore = score;
    }
    final edgePeaks = <int>[];
    final edgeThreshold = math.max(1.0, maxEdgeScore * 0.16);
    for (var x = minX + 2; x <= maxX - 1; x++) {
      final value = edgeScore[x];
      if (value < edgeThreshold) continue;
      if (value >= edgeScore[x - 1] && value >= edgeScore[x + 1]) {
        if (edgePeaks.isNotEmpty && x - edgePeaks.last < faceWidth * 0.015) {
          // Keep the stronger of two adjacent peaks.
          if (value > edgeScore[edgePeaks.last]) edgePeaks[edgePeaks.last] = x;
        } else {
          edgePeaks.add(x);
        }
      }
    }
    // Pair adjacent opposite-sign edges into groove centre lines.
    final grooves = <({double x, double score})>[];
    final used = List<bool>.filled(edgePeaks.length, false);
    final groovePairs = <({int i, int j, double score, double center})>[];
    for (var i = 0; i < edgePeaks.length; i++) {
      for (var j = i + 1; j < edgePeaks.length; j++) {
        final sep = (edgePeaks[j] - edgePeaks[i]).toDouble();
        if (sep < faceWidth * 0.012 || sep > faceWidth * 0.09) continue;
        if (edgeSign[edgePeaks[i]] == edgeSign[edgePeaks[j]]) continue;
        final score = edgeScore[edgePeaks[i]] + edgeScore[edgePeaks[j]];
        groovePairs.add((
          i: i,
          j: j,
          score: score,
          center: (edgePeaks[i] + edgePeaks[j]) / 2.0,
        ));
      }
    }
    groovePairs.sort((a, b) => b.score.compareTo(a.score));
    for (final candidate in groovePairs) {
      if (used[candidate.i] || used[candidate.j]) continue;
      if (grooves.any(
        (gr) => (gr.x - candidate.center).abs() < faceWidth * 0.06,
      )) {
        continue;
      }
      used[candidate.i] = true;
      used[candidate.j] = true;
      grooves.add((x: candidate.center, score: candidate.score));
      if (grooves.length >= 6) break;
    }
    double? lineLeft;
    double? lineRight;
    var bestPair = -1.0;
    for (var i = 0; i < grooves.length; i++) {
      for (var j = i + 1; j < grooves.length; j++) {
        final a = math.min(grooves[i].x, grooves[j].x);
        final b = math.max(grooves[i].x, grooves[j].x);
        final sep = b - a;
        if (sep < faceWidth * 0.10 || sep > faceWidth * 0.55) continue;
        final score = grooves[i].score + grooves[j].score;
        if (score > bestPair) {
          bestPair = score;
          lineLeft = a;
          lineRight = b;
        }
      }
    }
    if (lineLeft != null && lineRight != null) {
      return DimpleBand(
        left: lineLeft,
        right: lineRight,
        fromLines: true,
        faceWidthPx: faceWidth,
        minX: minX,
        maxX: maxX,
      );
    }
    // The rectification centres the blade shaft at g/2.
    final center = g / 2.0;
    return DimpleBand(
      left: center - faceWidth * 0.16,
      right: center + faceWidth * 0.16,
      fromLines: false,
      faceWidthPx: faceWidth,
      minX: minX,
      maxX: maxX,
    );
  }

  static DimpleBand _degenerate(int g) {
    final half = g * 0.16;
    return DimpleBand(
      left: g / 2.0 - half,
      right: g / 2.0 + half,
      fromLines: false,
      faceWidthPx: g * 0.32,
      minX: (g / 2.0 - half).round(),
      maxX: (g / 2.0 + half).round(),
    );
  }

  static double _medianRowWidth(Uint8List m, int g, int minX, int maxX) {
    final widths = <double>[];
    for (var y = (g * 0.20).round(); y <= (g * 0.80).round(); y += 2) {
      var lo = g;
      var hi = -1;
      for (var x = minX; x <= maxX; x++) {
        if (m[y * g + x] == 0) continue;
        if (x < lo) lo = x;
        if (x > hi) hi = x;
      }
      if (hi >= lo) widths.add((hi - lo + 1).toDouble());
    }
    if (widths.isEmpty) return (maxX - minX + 1).toDouble();
    widths.sort();
    return math.max(8.0, widths[widths.length ~/ 2]);
  }
}
