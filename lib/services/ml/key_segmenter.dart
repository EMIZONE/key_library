import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import 'background_separator.dart';
import 'rgb_image_data.dart';

export 'background_separator.dart'
    show BackgroundPlane, BackgroundSeparator, KeyBackground, KeyColorCluster;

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
    this.backgroundResidual = 0,
    this.backgroundTexture = 0,
    this.backgroundCoverage = 1,
    this.backgroundInliers = 1,
    this.grownFraction = 0,
    this.lumaTolerance = KeyBackground.defaultLumaTolerance,
    this.colorTolerance = KeyBackground.defaultColorTolerance,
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

  /// RMS luminance residual of the border ring around the fitted background
  /// plane, used to tune the adaptive tolerances.
  final double backgroundResidual;

  /// Mean luminance gradient energy of inlier border ring pixels.
  final double backgroundTexture;

  /// Fraction of border ring pixels classified as background.
  final double backgroundCoverage;

  /// Fraction of border ring pixels that fit the background plane.
  final double backgroundInliers;

  /// Fraction of guide pixels absorbed as background by border growth.
  final double grownFraction;

  /// Adaptive tolerances used for the local background model.
  final double lumaTolerance;
  final double colorTolerance;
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
    this.separator = const BackgroundSeparator(),
  });

  final BackgroundSeparator separator;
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

    final separation = separator.separate(
      mat,
      x0: x0,
      y0: y0,
      x1: x1,
      y1: y1,
      shadowDropScale: shadowDropScale,
    );
    final background = separation.background;
    final foreground = separation.foreground;
    final total = width * height;
    final labels = Int32List(total);
    final queue = Int32List(total);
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
      shadowRatio: separation.shadowRatio,
      selectedArea: main.area,
      selectedElongation: main.elongation,
      selectedTouchesBoundary: main.touchesBoundary,
      backgroundResidual: separation.planeRms,
      backgroundTexture: separation.textureEnergy,
      backgroundCoverage: separation.ringCoverage,
      backgroundInliers: separation.ringInlierFraction,
      grownFraction: separation.grownFraction,
      lumaTolerance: background.lumaTolerance,
      colorTolerance: background.colorTolerance,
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
