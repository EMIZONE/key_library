import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import '../../domain/models/mat_quad.dart';
import 'rgb_source_image.dart';

class MatDetectionResult {
  const MatDetectionResult.found(MatQuad this.quad) : issue = null;

  const MatDetectionResult.failed(CaptureIssue this.issue) : quad = null;

  final MatQuad? quad;
  final CaptureIssue? issue;

  bool get isFound => quad != null;
}

class MatMarkerDetector {
  const MatMarkerDetector({this.analysisMaxDimension = 480});

  final int analysisMaxDimension;

  MatDetectionResult detect(RgbSourceImage source) {
    final scale = math.min(
      1.0,
      analysisMaxDimension / math.max(source.width, source.height),
    );
    final dw = math.max(8, (source.width * scale).round());
    final dh = math.max(8, (source.height * scale).round());
    final luma = Uint8List(dw * dh);
    for (var y = 0; y < dh; y++) {
      final sy = ((y + 0.5) * source.height / dh).floor().clamp(
        0,
        source.height - 1,
      );
      for (var x = 0; x < dw; x++) {
        final sx = ((x + 0.5) * source.width / dw).floor().clamp(
          0,
          source.width - 1,
        );
        final rgb = source.sampleNearest(sx, sy);
        luma[y * dw + x] = (0.299 * rgb.r + 0.587 * rgb.g + 0.114 * rgb.b)
            .round()
            .clamp(0, 255);
      }
    }

    final threshold = _otsuThreshold(luma).clamp(25, 125);
    final candidates = _findCandidates(luma, dw, dh, threshold);
    if (candidates.length < 4) {
      return const MatDetectionResult.failed(CaptureIssue.matNotFound);
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));
    final shortlist = candidates.take(12).toList(growable: false);

    _QuadChoice? best;
    for (var a = 0; a < shortlist.length - 3; a++) {
      for (var b = a + 1; b < shortlist.length - 2; b++) {
        for (var c = b + 1; c < shortlist.length - 1; c++) {
          for (var d = c + 1; d < shortlist.length; d++) {
            final choice = _evaluateQuad(
              <_MarkerCandidate>[
                shortlist[a],
                shortlist[b],
                shortlist[c],
                shortlist[d],
              ],
              dw,
              dh,
            );
            if (choice != null && (best == null || choice.score > best.score)) {
              best = choice;
            }
          }
        }
      }
    }

    if (best == null) {
      return const MatDetectionResult.failed(CaptureIssue.matDegenerate);
    }
    if (best.order.any((candidate) => candidate.touchesBorder)) {
      return const MatDetectionResult.failed(CaptureIssue.matClipped);
    }
    final quad = MatQuad(
      topLeft: _toSourcePoint(best.order[0], dw, dh, source),
      topRight: _toSourcePoint(best.order[1], dw, dh, source),
      bottomRight: _toSourcePoint(best.order[2], dw, dh, source),
      bottomLeft: _toSourcePoint(best.order[3], dw, dh, source),
    );
    if (quad.isDegenerate(
      minArea: source.width * source.height * 0.02,
      minSide: 16,
    )) {
      return const MatDetectionResult.failed(CaptureIssue.matDegenerate);
    }
    return MatDetectionResult.found(quad);
  }

  int _otsuThreshold(Uint8List luma) {
    final histogram = List<int>.filled(256, 0);
    for (final value in luma) {
      histogram[value]++;
    }
    final total = luma.length;
    var sumAll = 0.0;
    for (var i = 0; i < 256; i++) {
      sumAll += i * histogram[i];
    }
    var backgroundWeight = 0;
    var backgroundSum = 0.0;
    var bestVariance = -1.0;
    var bestThreshold = 100;
    for (var threshold = 0; threshold < 256; threshold++) {
      backgroundWeight += histogram[threshold];
      if (backgroundWeight == 0) continue;
      final foregroundWeight = total - backgroundWeight;
      if (foregroundWeight == 0) break;
      backgroundSum += threshold * histogram[threshold];
      final backgroundMean = backgroundSum / backgroundWeight;
      final foregroundMean = (sumAll - backgroundSum) / foregroundWeight;
      final diff = backgroundMean - foregroundMean;
      final variance = backgroundWeight * foregroundWeight * diff * diff;
      if (variance > bestVariance) {
        bestVariance = variance;
        bestThreshold = threshold;
      }
    }
    return bestThreshold;
  }

  List<_MarkerCandidate> _findCandidates(
    Uint8List luma,
    int width,
    int height,
    int threshold,
  ) {
    final total = width * height;
    final visited = Uint8List(total);
    final queue = Int32List(total);
    final candidates = <_MarkerCandidate>[];

    for (var start = 0; start < total; start++) {
      if (visited[start] != 0 || luma[start] >= threshold) continue;
      var head = 0;
      var tail = 0;
      queue[tail++] = start;
      visited[start] = 1;
      var count = 0;
      var sumX = 0;
      var sumY = 0;
      var minX = width;
      var maxX = 0;
      var minY = height;
      var maxY = 0;
      var touchesBorder = false;

      while (head < tail) {
        final index = queue[head++];
        final x = index % width;
        final y = index ~/ width;
        count++;
        sumX += x;
        sumY += y;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (x == 0 || y == 0 || x == width - 1 || y == height - 1) {
          touchesBorder = true;
        }
        void visit(int nx, int ny) {
          final neighbor = ny * width + nx;
          if (visited[neighbor] == 0 && luma[neighbor] < threshold) {
            visited[neighbor] = 1;
            queue[tail++] = neighbor;
          }
        }

        if (x > 0) visit(x - 1, y);
        if (x < width - 1) visit(x + 1, y);
        if (y > 0) visit(x, y - 1);
        if (y < height - 1) visit(x, y + 1);
      }

      final boxWidth = maxX - minX + 1;
      final boxHeight = maxY - minY + 1;
      final boxArea = boxWidth * boxHeight;
      final fill = count / boxArea;
      final aspect =
          math.min(boxWidth, boxHeight) / math.max(boxWidth, boxHeight);
      final tooSmall = boxWidth < 4 || boxHeight < 4;
      final areaFraction = count / total;
      if (tooSmall ||
          count < 20 ||
          areaFraction > 0.08 ||
          fill < 0.42 ||
          aspect < 0.50) {
        continue;
      }
      candidates.add(
        _MarkerCandidate(
          centerX: sumX / count,
          centerY: sumY / count,
          count: count,
          fill: fill,
          aspect: aspect,
          touchesBorder: touchesBorder,
          minX: minX,
          minY: minY,
          maxX: maxX,
          maxY: maxY,
        ),
      );
    }
    return candidates;
  }

  _QuadChoice? _evaluateQuad(
    List<_MarkerCandidate> chosen,
    int width,
    int height,
  ) {
    final centerX = chosen.fold<double>(0, (sum, c) => sum + c.centerX) / 4;
    final centerY = chosen.fold<double>(0, (sum, c) => sum + c.centerY) / 4;
    final ordered = List<_MarkerCandidate>.from(chosen)
      ..sort((a, b) {
        final angleA = math.atan2(a.centerY - centerY, a.centerX - centerX);
        final angleB = math.atan2(b.centerY - centerY, b.centerX - centerX);
        return angleA.compareTo(angleB);
      });

    var largestIndex = 0;
    for (var i = 1; i < ordered.length; i++) {
      if (ordered[i].count > ordered[largestIndex].count) largestIndex = i;
    }
    final rotated = <_MarkerCandidate>[
      for (var i = 0; i < 4; i++) ordered[(largestIndex + i) % 4],
    ];

    List<Point2D> pointsOf(List<_MarkerCandidate> markers) => markers
        .map((c) => Point2D(c.centerX, c.centerY))
        .toList(growable: false);

    var points = pointsOf(rotated);
    var quad = MatQuad(
      topLeft: points[0],
      topRight: points[1],
      bottomRight: points[2],
      bottomLeft: points[3],
    );
    if (quad.signedArea < 0) {
      final reversed = <_MarkerCandidate>[
        rotated[0],
        rotated[3],
        rotated[2],
        rotated[1],
      ];
      rotated
        ..clear()
        ..addAll(reversed);
      points = pointsOf(rotated);
      quad = MatQuad(
        topLeft: points[0],
        topRight: points[1],
        bottomRight: points[2],
        bottomLeft: points[3],
      );
    }

    final minArea = width * height * 0.03;
    if (quad.signedArea <= 0 ||
        quad.area < minArea ||
        quad.area > width * height * 0.98 ||
        !quad.isConvex) {
      return null;
    }

    final sides = <double>[
      quad.topLeft.distanceTo(quad.topRight),
      quad.topRight.distanceTo(quad.bottomRight),
      quad.bottomRight.distanceTo(quad.bottomLeft),
      quad.bottomLeft.distanceTo(quad.topLeft),
    ];
    final opposite1 =
        math.min(sides[0], sides[2]) / math.max(sides[0], sides[2]);
    final opposite2 =
        math.min(sides[1], sides[3]) / math.max(sides[1], sides[3]);
    if (opposite1 < 0.40 || opposite2 < 0.40) return null;
    final maxSide = sides.reduce(math.max);
    final minSide = sides.reduce(math.min);
    if (minSide <= 0 || maxSide / minSide > 2.4) return null;

    for (var i = 0; i < 4; i++) {
      final previous = points[(i + 3) % 4];
      final current = points[i];
      final next = points[(i + 1) % 4];
      final v1x = previous.x - current.x;
      final v1y = previous.y - current.y;
      final v2x = next.x - current.x;
      final v2y = next.y - current.y;
      final length = math.sqrt(
        (v1x * v1x + v1y * v1y) * (v2x * v2x + v2y * v2y),
      );
      if (length <= 0) return null;
      final cosine = (v1x * v2x + v1y * v2y) / length;
      if (cosine.abs() > 0.82) return null;
    }

    final candidateQuality =
        rotated.fold<double>(0, (sum, c) => sum + c.fill * c.aspect) / 4;
    final areaFactor = math.min(1.0, quad.area / (width * height * 0.35));
    final score =
        candidateQuality * opposite1 * opposite2 * (0.6 + 0.4 * areaFactor);
    return _QuadChoice(rotated, quad, score);
  }

  Point2D _toSourcePoint(
    _MarkerCandidate candidate,
    int dw,
    int dh,
    RgbSourceImage source,
  ) {
    final sx = dw > 1 ? candidate.centerX * (source.width - 1) / (dw - 1) : 0.0;
    final sy = dh > 1
        ? candidate.centerY * (source.height - 1) / (dh - 1)
        : 0.0;
    return Point2D(sx, sy);
  }
}

class _MarkerCandidate {
  const _MarkerCandidate({
    required this.centerX,
    required this.centerY,
    required this.count,
    required this.fill,
    required this.aspect,
    required this.touchesBorder,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final double centerX;
  final double centerY;
  final int count;
  final double fill;
  final double aspect;
  final bool touchesBorder;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;

  double get score => count * fill * aspect;
}

class _QuadChoice {
  const _QuadChoice(this.order, this.quad, this.score);

  final List<_MarkerCandidate> order;
  final MatQuad quad;
  final double score;
}
