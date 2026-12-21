import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import 'rgb_image_data.dart';

class PixelBounds {
  const PixelBounds({
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
  });

  final int minX;
  final int minY;
  final int maxX;
  final int maxY;

  double get centerX => (minX + maxX) / 2.0;

  double get centerY => (minY + maxY) / 2.0;
}

class KeyColorCluster {
  const KeyColorCluster({
    required this.luma,
    required this.red,
    required this.green,
    required this.blue,
  });

  final int luma;
  final int red;
  final int green;
  final int blue;
}

/// Background colour clusters and shadow rules used to separate the key.
///
/// Busy surfaces contribute several colour clusters sampled from the guide
/// ring. Pixels explained by any cluster are background. Soft, darker regions
/// with the same chromaticity as a background cluster are treated as cast
/// shadows instead of extra key material.
class KeyBackground {
  const KeyBackground({
    required this.clusters,
    this.shadowMaxLumaDrop = defaultShadowMaxLumaDrop,
  });

  static const int lumaTolerance = 24;
  static const int colorTolerance = 40;
  static const double defaultShadowMaxLumaDrop = 76;
  static const double shadowChromaTolerance = 0.045;

  final List<KeyColorCluster> clusters;

  /// Scaled with global tone gain so contrast stretching does not turn a
  /// normal soft shadow into foreground.
  final double shadowMaxLumaDrop;

  bool _explained(KeyColorCluster cluster, int r, int g, int b) {
    final sampleLuma = 0.299 * r + 0.587 * g + 0.114 * b;
    if ((sampleLuma - cluster.luma).abs() <= lumaTolerance) return true;
    final redDelta = (r - cluster.red).abs();
    final greenDelta = (g - cluster.green).abs();
    final blueDelta = (b - cluster.blue).abs();
    final maxColorDelta = math.max(redDelta, math.max(greenDelta, blueDelta));
    return maxColorDelta <= colorTolerance;
  }

  bool isShadowLike(int r, int g, int b) {
    final sampleLuma = 0.299 * r + 0.587 * g + 0.114 * b;
    final sampleSum = math.max(1, r + g + b);
    for (final cluster in clusters) {
      final drop = cluster.luma - sampleLuma;
      if (drop <= lumaTolerance || drop > shadowMaxLumaDrop) continue;
      final clusterSum = math.max(
        1,
        cluster.red + cluster.green + cluster.blue,
      );
      final redDiff = (r / sampleSum - cluster.red / clusterSum).abs();
      final greenDiff = (g / sampleSum - cluster.green / clusterSum).abs();
      final blueDiff = (b / sampleSum - cluster.blue / clusterSum).abs();
      if (redDiff <= shadowChromaTolerance &&
          greenDiff <= shadowChromaTolerance &&
          blueDiff <= shadowChromaTolerance) {
        return true;
      }
    }
    return false;
  }

  bool isForeground(int r, int g, int b) {
    for (final cluster in clusters) {
      if (_explained(cluster, r, g, b)) return false;
    }
    return !isShadowLike(r, g, b);
  }
}

class SegmentationComponent {
  const SegmentationComponent({
    required this.label,
    required this.area,
    required this.bounds,
    required this.elongation,
    required this.touchesBoundary,
    required this.selected,
  });

  final int label;
  final int area;
  final PixelBounds bounds;
  final double elongation;
  final bool touchesBoundary;
  final bool selected;
}

sealed class SegmentationOutcome {
  const SegmentationOutcome();
}

class SegmentationSuccess extends SegmentationOutcome {
  const SegmentationSuccess({
    required this.mask,
    required this.bounds,
    required this.background,
    this.components = const <SegmentationComponent>[],
    this.shadowRatio = 0.0,
    this.keyColor,
    this.selectedArea = 0,
    this.selectedElongation = 0,
    this.selectedTouchesBoundary = false,
  });

  final Uint8List mask;
  final PixelBounds bounds;
  final KeyBackground background;
  final List<SegmentationComponent> components;

  /// Fraction of guide-region pixels excluded as likely cast shadow.
  final double shadowRatio;

  /// Mean colour of the selected component, used to reject a touching
  /// background pattern during high-resolution edge refinement.
  final KeyColorCluster? keyColor;

  /// Combined statistics of the selected component group (including merged
  /// highlight fragments), used for capture-quality validation and logs.
  final int selectedArea;
  final double selectedElongation;
  final bool selectedTouchesBoundary;
}

class SegmentationFailure extends SegmentationOutcome {
  const SegmentationFailure(this.issue);

  final CaptureIssue issue;
}

class KeySegmenter {
  const KeySegmenter({
    this.insetFraction = 0.10,
    this.minComponentAreaFraction = 0.0012,
    this.maxKeyAreaFraction = 0.42,
    this.multipleComponentRatio = 0.22,
    this.maxFragmentRatio = 0.70,
    this.rejectBoundaryContact = true,
  });

  final double insetFraction;
  final double minComponentAreaFraction;
  final double maxKeyAreaFraction;
  final double multipleComponentRatio;

  /// Kept for API compatibility. Fragments smaller than the key are now
  /// treated as background texture instead of rejecting the whole image.
  final double maxFragmentRatio;

  /// When false, clipping is judged later by the blade detector so a hand or
  /// keychain that only touches the guide near the head is tolerated while a
  /// clipped blade tip is still rejected.
  final bool rejectBoundaryContact;

  SegmentationOutcome segment(
    RgbImageData mat, {
    double shadowDropScale = 1.0,
  }) {
    final width = mat.width;
    final height = mat.height;
    final x0 = (width * insetFraction).round().clamp(0, width - 1);
    final y0 = (height * insetFraction).round().clamp(0, height - 1);
    final x1 = (width * (1 - insetFraction)).round().clamp(x0 + 1, width - 1);
    final y1 = (height * (1 - insetFraction)).round().clamp(y0 + 1, height - 1);
    final regionPixels = (x1 - x0 + 1) * (y1 - y0 + 1);
    if (regionPixels <= 0) {
      return const SegmentationFailure(CaptureIssue.keyNotFound);
    }

    final background = _buildBackgroundPalette(
      mat,
      x0,
      y0,
      x1,
      y1,
      shadowDropScale,
    );
    final total = width * height;
    final labels = Int32List(total);
    final queue = Int32List(total);
    final foreground = Uint8List(total);
    var shadowPixels = 0;
    // Classify each guide pixel once. The flood fill below reads this mask
    // instead of re-evaluating the colour clusters for every neighbour.
    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      for (var x = x0; x <= x1; x++) {
        final index = row + x;
        final rgbIndex = index * 3;
        final r = mat.rgb[rgbIndex];
        final g = mat.rgb[rgbIndex + 1];
        final b = mat.rgb[rgbIndex + 2];
        if (background.isForeground(r, g, b)) {
          foreground[index] = 1;
        } else if (background.isShadowLike(r, g, b)) {
          shadowPixels++;
        }
      }
    }
    var nextLabel = 0;
    final components = <_Component>[];

    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      for (var x = x0; x <= x1; x++) {
        final start = row + x;
        if (labels[start] != 0 || foreground[start] == 0) continue;

        nextLabel++;
        var head = 0;
        var tail = 0;
        queue[tail++] = start;
        labels[start] = nextLabel;
        var area = 0;
        var minX = width;
        var maxX = 0;
        var minY = height;
        var maxY = 0;
        var touchesBoundary = false;
        var sumX = 0.0;
        var sumY = 0.0;
        var sumXX = 0.0;
        var sumYY = 0.0;
        var sumXY = 0.0;
        var sumRed = 0.0;
        var sumGreen = 0.0;
        var sumBlue = 0.0;

        while (head < tail) {
          final current = queue[head++];
          final cx = current % width;
          final cy = current ~/ width;
          final currentIndex = current * 3;
          final currentRed = mat.rgb[currentIndex];
          final currentGreen = mat.rgb[currentIndex + 1];
          final currentBlue = mat.rgb[currentIndex + 2];
          area++;
          sumRed += currentRed;
          sumGreen += currentGreen;
          sumBlue += currentBlue;
          sumX += cx;
          sumY += cy;
          sumXX += cx * cx;
          sumYY += cy * cy;
          sumXY += cx * cy;
          if (cx < minX) minX = cx;
          if (cx > maxX) maxX = cx;
          if (cy < minY) minY = cy;
          if (cy > maxY) maxY = cy;
          if (cx == x0 || cx == x1 || cy == y0 || cy == y1) {
            touchesBoundary = true;
          }
          void visit(int nx, int ny) {
            if (nx < x0 || nx > x1 || ny < y0 || ny > y1) return;
            final neighbor = ny * width + nx;
            if (labels[neighbor] != 0 || foreground[neighbor] == 0) return;
            final ni = neighbor * 3;
            final nr = mat.rgb[ni];
            final ng = mat.rgb[ni + 1];
            final nb = mat.rgb[ni + 2];
            // Do not merge touching background patterns or a finger of a very
            // different colour into the key. Gradual shading on one object
            // stays connected.
            final maxDelta = math.max(
              (nr - currentRed).abs(),
              math.max((ng - currentGreen).abs(), (nb - currentBlue).abs()),
            );
            if (maxDelta > 56) return;
            labels[neighbor] = nextLabel;
            queue[tail++] = neighbor;
          }

          if (cx > x0) visit(cx - 1, cy);
          if (cx < x1) visit(cx + 1, cy);
          if (cy > y0) visit(cx, cy - 1);
          if (cy < y1) visit(cx, cy + 1);
        }

        components.add(
          _Component(
            label: nextLabel,
            area: area,
            minX: minX,
            minY: minY,
            maxX: maxX,
            maxY: maxY,
            touchesBoundary: touchesBoundary,
            elongation: _elongation(area, sumX, sumY, sumXX, sumYY, sumXY),
            red: sumRed / area,
            green: sumGreen / area,
            blue: sumBlue / area,
            sumX: sumX,
            sumY: sumY,
            sumXX: sumXX,
            sumYY: sumYY,
            sumXY: sumXY,
          ),
        );
      }
    }

    final minArea = (regionPixels * minComponentAreaFraction).round().clamp(
      60,
      regionPixels,
    );
    final significant = components.where((c) => c.area >= minArea).toList()
      ..sort((a, b) => b.area.compareTo(a.area));
    if (significant.isEmpty) {
      return const SegmentationFailure(CaptureIssue.keyNotFound);
    }

    final maxArea = regionPixels * maxKeyAreaFraction;
    // Do not grow a merged group beyond a plausible single-key area; this
    // prevents textured backgrounds from being glued onto a fragmented key.
    final maxMergeArea = math.min(maxArea, regionPixels * 0.28);
    final groups = _groupComponents(
      significant,
      x1 - x0 + 1,
      y1 - y0 + 1,
      maxMergeArea,
    );
    final candidates = groups.where((g) => g.area <= maxArea).toList();
    if (candidates.isEmpty) {
      return const SegmentationFailure(CaptureIssue.ambiguousMask);
    }

    final regionCenterX = (x0 + x1) / 2.0;
    final regionCenterY = (y0 + y1) / 2.0;
    final regionHalfW = math.max(1.0, (x1 - x0) / 2.0);
    final regionHalfH = math.max(1.0, (y1 - y0) / 2.0);
    double selectionScore(_ComponentGroup c) {
      final dx = ((c.minX + c.maxX) / 2.0 - regionCenterX) / regionHalfW;
      final dy = ((c.minY + c.maxY) / 2.0 - regionCenterY) / regionHalfH;
      final distance = math.min(1.0, math.sqrt(dx * dx + dy * dy));
      final centerWeight = 1.0 - 0.35 * distance;
      final shapeWeight = c.elongation >= 1.8 ? 1.25 : 0.70;
      final boundaryWeight = c.touchesBoundary ? 0.60 : 1.0;
      return c.area * centerWeight * shapeWeight * boundaryWeight;
    }

    candidates.sort((a, b) => selectionScore(b).compareTo(selectionScore(a)));
    final main = candidates.first;
    final mainLabels = main.labels;

    if (rejectBoundaryContact && main.touchesBoundary) {
      return const SegmentationFailure(CaptureIssue.keyClipped);
    }

    // Only another key-shaped, fully visible group counts as multiple keys.
    // Fragments of busy background texture are ignored.
    for (final group in groups) {
      if (identical(group, main)) continue;
      if (group.area < main.area * multipleComponentRatio) continue;
      if (group.area > maxArea) continue;
      if (group.touchesBoundary) continue;
      if (group.elongation < 1.8) continue;
      return const SegmentationFailure(CaptureIssue.multipleKeys);
    }

    final selectedLabels = Uint8List(nextLabel + 1);
    for (final label in mainLabels) {
      selectedLabels[label] = 1;
    }
    final mask = Uint8List(total);
    for (var i = 0; i < total; i++) {
      if (selectedLabels[labels[i]] != 0) mask[i] = 255;
    }
    _fillEnclosedHoles(mask, width, x0, y0, x1, y1);
    final diagnostics = <SegmentationComponent>[
      for (final component in significant.take(24))
        SegmentationComponent(
          label: component.label,
          area: component.area,
          bounds: PixelBounds(
            minX: component.minX,
            minY: component.minY,
            maxX: component.maxX,
            maxY: component.maxY,
          ),
          elongation: component.elongation,
          touchesBoundary: component.touchesBoundary,
          selected: mainLabels.contains(component.label),
        ),
    ];
    return SegmentationSuccess(
      mask: mask,
      bounds: PixelBounds(
        minX: main.minX,
        minY: main.minY,
        maxX: main.maxX,
        maxY: main.maxY,
      ),
      background: background,
      components: diagnostics,
      shadowRatio: shadowPixels / regionPixels,
      selectedArea: main.area,
      selectedElongation: main.elongation,
      selectedTouchesBoundary: main.touchesBoundary,
      keyColor: KeyColorCluster(
        luma: (0.299 * main.red + 0.587 * main.green + 0.114 * main.blue)
            .round(),
        red: main.red.round(),
        green: main.green.round(),
        blue: main.blue.round(),
      ),
    );
  }

  /// Joins nearby, colour-compatible key fragments caused by specular
  /// highlights or low-contrast metal. Busy background fragments and hands
  /// usually fail the colour/proximity/elongation checks and stay separate.
  static List<_ComponentGroup> _groupComponents(
    List<_Component> components,
    int regionWidth,
    int regionHeight,
    double maxArea,
  ) {
    final count = components.length;
    final parent = List<int>.generate(count, (i) => i);
    int find(int value) {
      var current = value;
      while (parent[current] != current) {
        parent[current] = parent[parent[current]];
        current = parent[current];
      }
      return current;
    }

    void union(int a, int b) {
      final rootA = find(a);
      final rootB = find(b);
      if (rootA != rootB) parent[rootB] = rootA;
    }

    bool compatible(_Component a, _Component b) {
      final maxChannelDelta = math.max(
        (a.red - b.red).abs(),
        math.max((a.green - b.green).abs(), (a.blue - b.blue).abs()),
      );
      final lumaA = 0.299 * a.red + 0.587 * a.green + 0.114 * a.blue;
      final lumaB = 0.299 * b.red + 0.587 * b.green + 0.114 * b.blue;
      return maxChannelDelta <= 70 && (lumaA - lumaB).abs() <= 50;
    }

    final gapLimit = math.max(4.0, math.min(regionWidth, regionHeight) * 0.035);
    for (var i = 0; i < count; i++) {
      final a = components[i];
      for (var j = i + 1; j < count; j++) {
        final b = components[j];
        if (!compatible(a, b)) continue;
        final gapX = math.max(
          0,
          math.max(a.minX, b.minX) - math.min(a.maxX, b.maxX),
        );
        final gapY = math.max(
          0,
          math.max(a.minY, b.minY) - math.min(a.maxY, b.maxY),
        );
        if (gapX > gapLimit || gapY > gapLimit) continue;
        if (gapX > 0 &&
            gapY > 0 &&
            math.sqrt(gapX * gapX + gapY * gapY) > gapLimit * 1.2) {
          continue;
        }
        final area = a.area + b.area;
        if (area > maxArea) continue;
        final elongation = _elongation(
          area,
          a.sumX + b.sumX,
          a.sumY + b.sumY,
          a.sumXX + b.sumXX,
          a.sumYY + b.sumYY,
          a.sumXY + b.sumXY,
        );
        if (elongation < 1.45) continue;
        union(i, j);
      }
    }

    final byRoot = <int, List<int>>{};
    for (var i = 0; i < count; i++) {
      byRoot.putIfAbsent(find(i), () => <int>[]).add(i);
    }
    final groups = <_ComponentGroup>[];
    for (final indices in byRoot.values) {
      var area = 0;
      var minX = regionWidth;
      var minY = regionHeight;
      var maxX = 0;
      var maxY = 0;
      var touchesBoundary = false;
      var sumX = 0.0;
      var sumY = 0.0;
      var sumXX = 0.0;
      var sumYY = 0.0;
      var sumXY = 0.0;
      var red = 0.0;
      var green = 0.0;
      var blue = 0.0;
      final labels = <int>{};
      for (final index in indices) {
        final c = components[index];
        labels.add(c.label);
        area += c.area;
        minX = math.min(minX, c.minX);
        minY = math.min(minY, c.minY);
        maxX = math.max(maxX, c.maxX);
        maxY = math.max(maxY, c.maxY);
        touchesBoundary = touchesBoundary || c.touchesBoundary;
        sumX += c.sumX;
        sumY += c.sumY;
        sumXX += c.sumXX;
        sumYY += c.sumYY;
        sumXY += c.sumXY;
        red += c.red * c.area;
        green += c.green * c.area;
        blue += c.blue * c.area;
      }
      groups.add(
        _ComponentGroup(
          labels: labels,
          area: area,
          minX: minX,
          minY: minY,
          maxX: maxX,
          maxY: maxY,
          touchesBoundary: touchesBoundary,
          elongation: _elongation(area, sumX, sumY, sumXX, sumYY, sumXY),
          red: red / area,
          green: green / area,
          blue: blue / area,
        ),
      );
    }
    return groups;
  }

  /// Fills holes fully enclosed by the selected key silhouette (for example
  /// specular highlights in the blade) without touching open tooth gaps.
  static void _fillEnclosedHoles(
    Uint8List mask,
    int width,
    int x0,
    int y0,
    int x1,
    int y1,
  ) {
    final regionPixels = (x1 - x0 + 1) * (y1 - y0 + 1);
    final visited = Uint8List((y1 + 1) * width);
    final queue = Int32List(regionPixels);
    var head = 0;
    var tail = 0;
    void enqueue(int x, int y) {
      final index = y * width + x;
      if (visited[index] != 0 || mask[index] != 0) return;
      visited[index] = 1;
      queue[tail++] = index;
    }

    for (var x = x0; x <= x1; x++) {
      enqueue(x, y0);
      enqueue(x, y1);
    }
    for (var y = y0; y <= y1; y++) {
      enqueue(x0, y);
      enqueue(x1, y);
    }
    while (head < tail) {
      final current = queue[head++];
      final cx = current % width;
      final cy = current ~/ width;
      if (cx > x0) enqueue(cx - 1, cy);
      if (cx < x1) enqueue(cx + 1, cy);
      if (cy > y0) enqueue(cx, cy - 1);
      if (cy < y1) enqueue(cx, cy + 1);
    }
    for (var y = y0; y <= y1; y++) {
      for (var x = x0; x <= x1; x++) {
        final index = y * width + x;
        if (mask[index] == 0 && visited[index] == 0) {
          mask[index] = 255;
        }
      }
    }
  }

  /// Builds a small background palette from the outer ring of the guide.
  ///
  /// Dominant ring colours become clusters. A colour occupying a substantial
  /// share of the ring is kept; a key touching the edge usually occupies much
  /// less than the surface around it and does not become part of the palette.
  static KeyBackground _buildBackgroundPalette(
    RgbImageData mat,
    int x0,
    int y0,
    int x1,
    int y1,
    double shadowDropScale,
  ) {
    final shadowDropLimit =
        KeyBackground.defaultShadowMaxLumaDrop * shadowDropScale;
    final regionWidth = x1 - x0 + 1;
    final regionHeight = y1 - y0 + 1;
    final ring = math.max(
      3,
      (math.min(regionWidth, regionHeight) * 0.06).round(),
    );
    final bins = <int, _ColorAccumulator>{};
    var samples = 0;
    void addPixel(int x, int y) {
      final index = (y * mat.width + x) * 3;
      final r = mat.rgb[index];
      final g = mat.rgb[index + 1];
      final b = mat.rgb[index + 2];
      final key = ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5);
      bins.putIfAbsent(key, _ColorAccumulator.new).add(r, g, b);
      samples++;
    }

    for (var x = x0; x <= x1; x += 2) {
      for (var d = 0; d < ring; d++) {
        addPixel(x, y0 + d);
        addPixel(x, y1 - d);
      }
    }
    for (var y = y0 + ring; y <= y1 - ring; y += 2) {
      for (var d = 0; d < ring; d++) {
        addPixel(x0 + d, y);
        addPixel(x1 - d, y);
      }
    }
    if (samples == 0) {
      final index = ((y0 + y1) ~/ 2 * mat.width + (x0 + x1) ~/ 2) * 3;
      return KeyBackground(
        shadowMaxLumaDrop: shadowDropLimit,
        clusters: <KeyColorCluster>[
          KeyColorCluster(
            luma:
                (0.299 * mat.rgb[index] +
                        0.587 * mat.rgb[index + 1] +
                        0.114 * mat.rgb[index + 2])
                    .round(),
            red: mat.rgb[index],
            green: mat.rgb[index + 1],
            blue: mat.rgb[index + 2],
          ),
        ],
      );
    }
    final ordered = bins.values.toList()
      ..sort((a, b) => b.count.compareTo(a.count));
    final topCount = ordered.first.count;
    final clusters = <KeyColorCluster>[];
    for (final bin in ordered) {
      if (clusters.length >= 6) break;
      if (clusters.isNotEmpty && bin.count < topCount * 0.22) break;
      if (bin.count < math.max(4, samples * 0.015)) continue;
      clusters.add(bin.toCluster());
    }
    if (clusters.isEmpty) clusters.add(ordered.first.toCluster());
    return KeyBackground(
      clusters: List<KeyColorCluster>.unmodifiable(clusters),
      shadowMaxLumaDrop: shadowDropLimit,
    );
  }

  static double _elongation(
    int area,
    double sumX,
    double sumY,
    double sumXX,
    double sumYY,
    double sumXY,
  ) {
    if (area < 2) return 1.0;
    final meanX = sumX / area;
    final meanY = sumY / area;
    final varXX = math.max(0.0, sumXX / area - meanX * meanX);
    final varYY = math.max(0.0, sumYY / area - meanY * meanY);
    final varXY = sumXY / area - meanX * meanY;
    final trace = varXX + varYY;
    final determinant = varXX * varYY - varXY * varXY;
    final discriminant = math.sqrt(
      math.max(0.0, trace * trace / 4.0 - determinant),
    );
    final major = trace / 2.0 + discriminant;
    final minor = trace / 2.0 - discriminant;
    if (major <= 1e-9) return 1.0;
    final ratio = math.sqrt(major / math.max(0.5, minor));
    return ratio.isFinite ? ratio : 1.0;
  }
}

class _ColorAccumulator {
  int count = 0;
  double red = 0;
  double green = 0;
  double blue = 0;

  void add(int r, int g, int b) {
    count++;
    red += r;
    green += g;
    blue += b;
  }

  KeyColorCluster toCluster() {
    final r = (red / count).round();
    final g = (green / count).round();
    final b = (blue / count).round();
    return KeyColorCluster(
      luma: (0.299 * r + 0.587 * g + 0.114 * b).round(),
      red: r,
      green: g,
      blue: b,
    );
  }
}

class _Component {
  const _Component({
    required this.label,
    required this.area,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
    required this.touchesBoundary,
    required this.elongation,
    required this.red,
    required this.green,
    required this.blue,
    required this.sumX,
    required this.sumY,
    required this.sumXX,
    required this.sumYY,
    required this.sumXY,
  });

  final int label;
  final int area;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;
  final bool touchesBoundary;
  final double elongation;
  final double red;
  final double green;
  final double blue;
  final double sumX;
  final double sumY;
  final double sumXX;
  final double sumYY;
  final double sumXY;
}

class _ComponentGroup {
  const _ComponentGroup({
    required this.labels,
    required this.area,
    required this.minX,
    required this.minY,
    required this.maxX,
    required this.maxY,
    required this.touchesBoundary,
    required this.elongation,
    required this.red,
    required this.green,
    required this.blue,
  });

  final Set<int> labels;
  final int area;
  final int minX;
  final int minY;
  final int maxX;
  final int maxY;
  final bool touchesBoundary;
  final double elongation;
  final double red;
  final double green;
  final double blue;
}
