import 'dart:math' as math;
import 'dart:typed_data';

/// How the channel band used by the descriptor was located.
enum DimpleBandSource {
  /// Two persistent longitudinal guide grooves were paired and the channel
  /// between them carries most of the relief.
  lines,

  /// The band is the fixed-width window with the strongest longitudinal relief
  /// (the dimple channel), used when the guide lines could not be paired.
  relief,

  /// No reliable channel evidence was found; a centred band is used.
  fallback,
}

/// Longitudinal channel between the two guide lines of a dimple key,
/// expressed in rectified-face pixel coordinates.
class DimpleBand {
  const DimpleBand({
    required this.left,
    required this.right,
    required this.source,
    required this.faceWidthPx,
    required this.minX,
    required this.maxX,
  });

  final double left;
  final double right;
  final DimpleBandSource source;
  final double faceWidthPx;
  final int minX;
  final int maxX;

  bool get fromLines => source == DimpleBandSource.lines;

  double get width => math.max(1.0, right - left);
  double get center => (left + right) / 2.0;

  double get leftFraction =>
      ((left - minX) / math.max(1e-6, faceWidthPx)).clamp(0.0, 1.0).toDouble();
  double get rightFraction =>
      ((right - minX) / math.max(1e-6, faceWidthPx)).clamp(0.0, 1.0).toDouble();
}

/// Locates the dimple channel on a rectified dimple face.
///
/// On dimple keys the cut pattern sits in a longitudinal channel whose walls
/// and dimple rims produce strong, persistent horizontal high-frequency relief
/// along the blade, while the flat lands next to it stay smooth. The detector:
///
/// 1. builds a lateral relief profile of the face (mean horizontal high-pass
///    response per column),
/// 2. looks for two guide grooves whose interior carries most of that relief
///    and, when found, uses the band between them ([DimpleBandSource.lines]),
/// 3. otherwise picks the fixed-width window with the highest mean relief,
///    which follows the dimple channel wherever it sits on the face, even if
///    the face is rectified upside down ([DimpleBandSource.relief]),
/// 4. falls back to a centred band when the profile has no clear structure.
class DimpleBandDetector {
  const DimpleBandDetector._();

  /// Band width as a fraction of the shaft width when anchored on relief.
  static const double reliefBandWidthFraction = 0.42;

  /// Horizontal reach (in pixels) of the high-pass used for the relief profile.
  static const int _reliefReach = 4;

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

    // Lateral relief profile: mean |luma(x) - mean(luma(x +- reach))| over the
    // central rows of the blade, only where the neighbourhood is inside the
    // mask. Smooth it with a small box to suppress single-pixel noise.
    const reach = _reliefReach;
    final yStart = (g * 0.10).round();
    final yEnd = (g * 0.90).round();
    final rows = yEnd - yStart;
    final relief = Float64List(g);
    final coverage = Float64List(g);
    for (
      var x = math.max(minX + reach, reach);
      x <= math.min(maxX - reach, g - reach - 1);
      x++
    ) {
      var sum = 0.0;
      var count = 0;
      for (var y = yStart; y < yEnd; y++) {
        final idx = y * g + x;
        if (m[idx] == 0 || m[idx - reach] == 0 || m[idx + reach] == 0) {
          continue;
        }
        sum += (luma[idx] - (luma[idx - reach] + luma[idx + reach]) * 0.5)
            .abs();
        count++;
      }
      coverage[x] = count / rows;
      if (count >= rows * 0.30) relief[x] = sum / count;
    }
    final smooth = Float64List(g);
    for (var x = minX + 1; x < maxX; x++) {
      var sum = 0.0;
      var n = 0;
      for (var d = -2; d <= 2; d++) {
        final xi = x + d;
        if (xi < 0 || xi >= g) continue;
        sum += relief[xi];
        n++;
      }
      smooth[x] = sum / n;
    }

    double meanRelief(int from, int to) {
      var sum = 0.0;
      var n = 0;
      for (var x = from; x < to; x++) {
        if (coverage[x] <= 0) continue;
        sum += smooth[x];
        n++;
      }
      return n == 0 ? 0.0 : sum / n;
    }

    double meanCoverage(int from, int to) {
      var sum = 0.0;
      var n = 0;
      for (var x = from; x < to; x++) {
        sum += coverage[x];
        n++;
      }
      return n == 0 ? 0.0 : sum / n;
    }

    // Fixed-width relief window.
    final bandWidth = math.max(
      8,
      (faceWidth * reliefBandWidthFraction).round(),
    );
    final startMin = minX + 2;
    final startMax = math.min(maxX - bandWidth - 1, g - bandWidth - 2);
    var bestStart = -1;
    var bestRelief = 0.0;
    if (startMax >= startMin) {
      for (var start = startMin; start <= startMax; start++) {
        if (meanCoverage(start, start + bandWidth) < 0.50) continue;
        final value = meanRelief(start, start + bandWidth);
        if (value > bestRelief) {
          bestRelief = value;
          bestStart = start;
        }
      }
    }
    // Baseline relief of the whole shaft (median of covered columns) to tell
    // a real channel apart from an almost flat blade.
    final samples = <double>[];
    for (var x = minX + 1; x < maxX; x++) {
      if (coverage[x] > 0) samples.add(smooth[x]);
    }
    samples.sort();
    final baseline = samples.isEmpty ? 0.0 : samples[samples.length ~/ 2];
    final hasRelief =
        bestStart >= 0 && bestRelief >= 1.0 && bestRelief >= baseline * 1.35;

    // Pair persistent opposite-sign horizontal edge columns whose separation
    // matches the guide grooves that bound the channel.
    final edgeScore = List<double>.filled(g, 0);
    final edgeSign = List<double>.filled(g, 0);
    final edgeYStart = (g * 0.12).round();
    final edgeYEnd = (g * 0.88).round();
    var maxEdgeScore = 0.0;
    for (var x = math.max(minX + 1, 2); x <= math.min(maxX, g - 2); x++) {
      var maskedRows = 0;
      var strongRows = 0;
      var sumAbs = 0.0;
      var signSum = 0.0;
      for (var y = edgeYStart; y < edgeYEnd; y++) {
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
      if (maskedRows < (edgeYEnd - edgeYStart) * 0.35 || strongRows < 8)
        continue;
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
    // Among pairs of grooves wide enough to be the channel walls, prefer the
    // one whose interior carries the most relief (not merely the thinnest,
    // highest-contrast lines).
    double? lineLeft;
    double? lineRight;
    var bestPairScore = -1.0;
    for (var i = 0; i < grooves.length; i++) {
      for (var j = i + 1; j < grooves.length; j++) {
        final a = math.min(grooves[i].x, grooves[j].x);
        final b = math.max(grooves[i].x, grooves[j].x);
        final sep = b - a;
        if (sep < faceWidth * 0.24 || sep > faceWidth * 0.55) continue;
        final from = a.round().clamp(0, g - 1);
        final to = b.round().clamp(0, g);
        final interior = meanRelief(from, to);
        if (hasRelief && interior < bestRelief * 0.60) continue;
        final score = grooves[i].score + grooves[j].score + interior * 20.0;
        if (score > bestPairScore) {
          bestPairScore = score;
          lineLeft = a;
          lineRight = b;
        }
      }
    }
    if (lineLeft != null && lineRight != null) {
      return DimpleBand(
        left: lineLeft,
        right: lineRight,
        source: DimpleBandSource.lines,
        faceWidthPx: faceWidth,
        minX: minX,
        maxX: maxX,
      );
    }
    if (hasRelief) {
      // The best-scoring window has a plateau when the relief region is wider
      // than the band, so its argmax jumps between captures. Re-centre the
      // band on the relief-weighted centroid of the nearby columns instead.
      final margin = (faceWidth * 0.12).round();
      final from = math.max(startMin, bestStart - margin);
      final to = math.min(startMax + bandWidth, bestStart + bandWidth + margin);
      final floor = baseline * 1.15;
      var weightSum = 0.0;
      var weightedX = 0.0;
      for (var x = from; x < to; x++) {
        if (coverage[x] <= 0) continue;
        final w = smooth[x] - floor;
        if (w <= 0) continue;
        weightSum += w;
        weightedX += w * x;
      }
      var left = bestStart.toDouble();
      if (weightSum > 1e-6) {
        final center = weightedX / weightSum;
        left = (center - bandWidth / 2.0).clamp(
          startMin.toDouble(),
          startMax.toDouble(),
        );
      }
      return DimpleBand(
        left: left,
        right: left + bandWidth,
        source: DimpleBandSource.relief,
        faceWidthPx: faceWidth,
        minX: minX,
        maxX: maxX,
      );
    }
    // No reliable channel evidence: use a centred band relative to the shaft.
    final center = g / 2.0;
    return DimpleBand(
      left: center - faceWidth * 0.20,
      right: center + faceWidth * 0.20,
      source: DimpleBandSource.fallback,
      faceWidthPx: faceWidth,
      minX: minX,
      maxX: maxX,
    );
  }

  static DimpleBand _degenerate(int g) {
    final half = g * 0.20;
    return DimpleBand(
      left: g / 2.0 - half,
      right: g / 2.0 + half,
      source: DimpleBandSource.fallback,
      faceWidthPx: g * 0.40,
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
