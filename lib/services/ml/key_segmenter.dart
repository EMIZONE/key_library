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
    this.focus = 0,
  });

  final int label;
  final int area;
  final PixelBounds bounds;
  final double elongation;
  final bool touchesBoundary;
  final bool selected;

  /// Mean local sharpness (focus) of the component.
  final double focus;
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
    this.lumaTolerance = KeyBackground.defaultLumaTolerance,
    this.chromaTolerance = KeyBackground.defaultChromaTolerance,
    this.centreSeedUsed = false,
    this.seedColor,
    this.selectedFocus = 0,
    this.ringSharpness = 0,
    this.colourCoverage = 0,
    this.focusCoverage = 0,
    this.focusSegmented = false,
    Uint8List? geometryMask,
  }) : geometryMask = geometryMask ?? mask;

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

  /// Adaptive tolerances used for the local background model.
  final double lumaTolerance;
  final double chromaTolerance;

  /// True when the object containing the centre crosshair was selected.
  final bool centreSeedUsed;

  /// Median colour sampled under the centre crosshair, when it was distinct
  /// from the background and used to guide selection.
  final KeyColorCluster? seedColor;

  /// Mean local sharpness of the selected component group.
  final double selectedFocus;

  /// Mean sharpness of the border ring background.
  final double ringSharpness;

  /// Fraction of guide-region pixels that the colour-only model classified as
  /// foreground (after seed recovery), before any defocused-background
  /// handling.
  final double colourCoverage;

  /// Fraction of guide-region pixels reaching the in-focus detail gate.
  final double focusCoverage;

  /// True when the mask was built from the in-focus detail response because
  /// the background is defocused. The mask then already describes the real
  /// silhouette (including metal that matches a background colour), so the
  /// high-resolution rectification trusts it instead of re-testing colours.
  final bool focusSegmented;

  /// Silhouette before span-wise/hole reconstruction. On defocused
  /// backgrounds it holds the crisp edge/groove response whose pixel
  /// distribution is not distorted by filled hand or keyring blobs, so the
  /// blade axis is fitted on it.
  final Uint8List geometryMask;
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

    // The centre crosshair lets the user point at the key to crop. Its median
    // colour seeds foreground recovery and, above all, picks the component
    // that contains the crosshair instead of relying only on shape scoring.
    final centreX = (x0 + x1) ~/ 2;
    final centreY = (y0 + y1) ~/ 2;
    final sharpness = separation.sharpness;
    final ringSharpness = separation.ringSharpness;
    final seed = separation.centreSeed;
    final seedUsed = separation.centreSeedProtected && seed != null;
    if (seedUsed) {
      // The protected seed represents the key material. Near the normal
      // background tolerance every seed-coloured pixel is recovered; a wider
      // tolerance is only allowed for sharply focused pixels when the
      // background is defocused, so brushed metal bands that resemble a
      // neutral background cluster return to the key without dragging the
      // blurry background along.
      _applySeedOverride(
        mat,
        foreground,
        x0,
        y0,
        x1,
        y1,
        seed,
        lumaTolerance: math.min(background.lumaTolerance, 30.0),
        chromaTolerance: math.min(background.chromaTolerance, 0.055),
        wideLumaTolerance: math.min(
          46.0,
          math.max(background.lumaTolerance, 40.0),
        ),
        wideChromaTolerance: math.min(
          0.065,
          math.max(background.chromaTolerance, 0.055),
        ),
        sharpness: sharpness,
        ringSharpness: ringSharpness,
      );
    }

    var colourCount = 0;
    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      for (var x = x0; x <= x1; x++) {
        if (foreground[row + x] != 0) colourCount++;
      }
    }

    // Defocused backgrounds: the colour model alone misclassifies dark or
    // reflective metal that happens to match a background colour cluster
    // (a grey patch behind the key, warm reflections on the blade...). Crisp
    // in-focus detail is the stronger cue there: add every pixel whose
    // neighbourhood sharpness stands well above the blurred border ring, so
    // the key outline and its machining grooves form the silhouette while
    // the smooth background stays out.
    final focusDetail = separation.focusDetail;
    final colourCoverage = regionPixels == 0 ? 0.0 : colourCount / regionPixels;
    // Decide between the two silhouettes on an out-of-focus background: the
    // focus response is preferred unless the colour model already captures a
    // clearly fuller body (a flat/solid object with no internal texture, as
    // in crisp patterned backgrounds where the colour mask is complete).
    var focusCount = 0;
    final focusGate = sharpness == null || focusDetail == null
        ? double.infinity
        : math.max(3.2, separation.ringFocus * 3.0);
    if (sharpness != null && focusDetail != null) {
      for (var y = y0; y <= y1; y++) {
        final row = y * width;
        for (var x = x0; x <= x1; x++) {
          if (focusDetail[row + x] >= focusGate) focusCount++;
        }
      }
    }
    final focusCoverage = regionPixels == 0 ? 0.0 : focusCount / regionPixels;
    final focusSegmented =
        sharpness != null &&
        focusDetail != null &&
        ringSharpness > 0.6 &&
        ringSharpness < 5.0 &&
        focusCount > 0 &&
        // A real in-focus metal key has internal machining detail covering a
        // meaningful part of the guide. A flat synthetic/plain object only
        // shows a thin outline response, so the colour silhouette is fuller
        // and stays the primary mask there.
        (focusCoverage >= 0.05 || colourCoverage < 0.06);
    final focusPixels = Uint8List(total);
    if (focusSegmented) {
      // Focus-only mask: the colour mask also accepts smooth interior blobs
      // whose colour differs from the border ring (a grey floor patch, the
      // back of a hand) and those would merge the key into a giant blob. On a
      // defocused background the crisp detail itself describes the key.
      for (var y = y0; y <= y1; y++) {
        final row = y * width;
        for (var x = x0; x <= x1; x++) {
          final idx = row + x;
          if (focusDetail[idx] >= focusGate) {
            focusPixels[idx] = 1;
            foreground[idx] = 255;
          } else {
            foreground[idx] = 0;
          }
        }
      }
    }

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
        var sumSharpness = 0.0;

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
          if (sharpness != null) sumSharpness += sharpness[current];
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
            // In-focus metal mixes bright specular bands with dark grooves,
            // so allow a wider step between sharp neighbours; colour-only
            // foreground keeps the tighter cap to avoid gluing patterns.
            final deltaLimit = focusSegmented && focusPixels[current] != 0
                ? 120
                : 56;
            if (maxDelta > deltaLimit) return;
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
            focus: sumSharpness / area,
            sumX: sumX,
            sumY: sumY,
            sumXX: sumXX,
            sumYY: sumYY,
            sumXY: sumXY,
          ),
        );
      }
    }

    var seedLabel = 0;
    if (seedUsed || (focusSegmented && seed != null)) {
      final maxSeedRadius = focusSegmented ? 24 : 3;
      for (
        var radius = 0;
        radius <= maxSeedRadius && seedLabel == 0;
        radius++
      ) {
        for (var dy = -radius; dy <= radius && seedLabel == 0; dy++) {
          for (var dx = -radius; dx <= radius && seedLabel == 0; dx++) {
            if (dx.abs() != radius && dy.abs() != radius) continue;
            final nx = centreX + dx;
            final ny = centreY + dy;
            if (nx < x0 || nx > x1 || ny < y0 || ny > y1) continue;
            final label = labels[ny * width + nx];
            if (label != 0) seedLabel = label;
          }
        }
      }
    }

    final minArea =
        (regionPixels * (focusSegmented ? 0.0004 : minComponentAreaFraction))
            .round()
            .clamp(60, regionPixels);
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
      ringSharpness,
      // On a focus-built mask the smooth interior bands of the blade leave
      // separate edge/groove components up to about half a shaft apart;
      // join them so the intact outline is reconstructed.
      gapFraction: focusSegmented ? 0.075 : 0.035,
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
      var score = c.area * centerWeight * shapeWeight * boundaryWeight;
      if (ringSharpness > 0 && ringSharpness < 5.0) {
        // Defocused background: favour the crisp in-focus object.
        final focusGate = math.max(2.2, ringSharpness * 2.0);
        score *= (c.focus / focusGate).clamp(0.35, 1.35);
      }
      return score;
    }

    candidates.sort((a, b) => selectionScore(b).compareTo(selectionScore(a)));
    _ComponentGroup? seededGroup;
    if (seedLabel != 0) {
      for (final group in candidates) {
        if (!group.labels.contains(seedLabel)) continue;
        // On defocused backgrounds the component under the crosshair is the
        // object the user is aiming at; accept it unless it is a tiny stray
        // fragment next to a much larger key-like group.
        final credible =
            !focusSegmented ||
            group.area >= candidates.first.area * 0.20 ||
            group.elongation >= 1.8;
        if (credible) seededGroup = group;
        break;
      }
    }
    final main = seededGroup ?? candidates.first;
    final mainLabels = <int>{...main.labels};
    final centreSeedUsed = seededGroup != null;
    if (mainLabels.length > 1) {
      // Drop tiny stray fragments that touch the guide border and were only
      // glued to the key group by bounding-box proximity; a stray corner blob
      // must not hijack the blade tip or fake a clipped key.
      for (final component in significant) {
        if (!mainLabels.contains(component.label)) continue;
        if (component.area >= main.area * 0.04) continue;
        if (!component.touchesBoundary) continue;
        mainLabels.remove(component.label);
      }
    }

    if (rejectBoundaryContact && main.touchesBoundary) {
      return const SegmentationFailure(CaptureIssue.keyClipped);
    }

    // Only another key-shaped, fully visible group counts as multiple keys.
    // Fragments of busy background texture are ignored. When the user placed
    // the crosshair on a specific object, that object is the target and other
    // objects in the guide are ignored.
    if (!centreSeedUsed) {
      for (final group in groups) {
        if (identical(group, main)) continue;
        if (group.area < main.area * multipleComponentRatio) continue;
        if (group.area > maxArea) continue;
        if (group.touchesBoundary) continue;
        if (group.elongation < 1.8) continue;
        return const SegmentationFailure(CaptureIssue.multipleKeys);
      }
    }

    final selectedLabels = Uint8List(nextLabel + 1);
    for (final label in mainLabels) {
      selectedLabels[label] = 1;
    }
    final mask = Uint8List(total);
    for (var i = 0; i < total; i++) {
      if (selectedLabels[labels[i]] != 0) mask[i] = 255;
    }
    final geometryMask = focusSegmented ? Uint8List.fromList(mask) : null;
    // On defocused backgrounds the focus filter can leave a hollow but
    // correctly outlined blade (smooth metal bands removed, sharp edges and
    // machining ridges kept). Fill each cross-section between the extreme
    // silhouette pixels along the blade's minor axis.
    if (focusSegmented) {
      // The focus response outlines the key edges and machining grooves but
      // leaves smooth metal bands hollow. Reconstruct each cross-section
      // between its silhouette extremes, but only for slices of blade-like
      // width: a hollow hand or keyring outline beside the head must not turn
      // into a solid blob that hijacks the blade axis.
      _fillSpanwiseConstrained(mask, width, x0, y0, x1, y1);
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
          focus: component.focus,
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
      lumaTolerance: background.lumaTolerance,
      chromaTolerance: background.chromaTolerance,
      centreSeedUsed: centreSeedUsed,
      seedColor: seedUsed ? seed : null,
      selectedFocus: main.focus,
      ringSharpness: ringSharpness,
      colourCoverage: colourCoverage,
      focusCoverage: focusCoverage,
      focusSegmented: focusSegmented,
      geometryMask: geometryMask,
      keyColor: KeyColorCluster(
        luma: (0.299 * main.red + 0.587 * main.green + 0.114 * main.blue)
            .round(),
        red: main.red.round(),
        green: main.green.round(),
        blue: main.blue.round(),
      ),
    );
  }

  /// Recovers foreground pixels whose colour is close to the key sample under
  /// the centre crosshair, even if the background model classified them as
  /// background (for example metal whose luminance matches a noisy surface).
  static void _applySeedOverride(
    RgbImageData mat,
    Uint8List foreground,
    int x0,
    int y0,
    int x1,
    int y1,
    KeyColorCluster seed, {
    required double lumaTolerance,
    required double chromaTolerance,
    required double wideLumaTolerance,
    required double wideChromaTolerance,
    required Float32List? sharpness,
    required double ringSharpness,
  }) {
    final rgb = mat.rgb;
    final width = mat.width;
    final seedSum = math.max(1.0, seed.red + seed.green + seed.blue + 0.0);
    final seedRedChroma = seed.red / seedSum;
    final seedGreenChroma = seed.green / seedSum;
    final seedBlueChroma = seed.blue / seedSum;
    final blurryBackground = ringSharpness > 0 && ringSharpness < 5.0;
    final focusGate = math.max(3.2, ringSharpness * 3.0);
    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      for (var x = x0; x <= x1; x++) {
        final idx = row + x;
        if (foreground[idx] != 0) continue;
        final i3 = idx * 3;
        final r = rgb[i3];
        final g = rgb[i3 + 1];
        final b = rgb[i3 + 2];
        var lumaDiff = (0.299 * r + 0.587 * g + 0.114 * b) - seed.luma;
        if (lumaDiff < 0) lumaDiff = -lumaDiff;
        if (lumaDiff > wideLumaTolerance) continue;
        final sum = math.max(1.0, r + g + b + 0.0);
        var delta = (r / sum - seedRedChroma).abs();
        var off = (g / sum - seedGreenChroma).abs();
        if (off > delta) delta = off;
        off = (b / sum - seedBlueChroma).abs();
        if (off > delta) delta = off;
        if (delta > wideChromaTolerance) continue;
        final withinNarrow =
            lumaDiff <= lumaTolerance && delta <= chromaTolerance;
        if (withinNarrow) {
          foreground[idx] = 255;
          continue;
        }
        if (!blurryBackground) continue;
        if (sharpness == null || sharpness[idx] < focusGate) continue;
        foreground[idx] = 255;
      }
    }
  }

  /// Joins nearby, colour-compatible key fragments caused by specular
  /// highlights or low-contrast metal. Busy background fragments and hands
  /// usually fail the colour/proximity/elongation checks and stay separate.
  static List<_ComponentGroup> _groupComponents(
    List<_Component> components,
    int regionWidth,
    int regionHeight,
    double maxArea,
    double ringSharpness, {
    double gapFraction = 0.035,
  }) {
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
      final lumaA = 0.299 * a.red + 0.587 * a.green + 0.114 * a.blue;
      final lumaB = 0.299 * b.red + 0.587 * b.green + 0.114 * b.blue;
      final sumA = math.max(1.0, a.red + a.green + a.blue);
      final sumB = math.max(1.0, b.red + b.green + b.blue);
      final chromaDelta = math.max(
        (a.red / sumA - b.red / sumB).abs(),
        math.max(
          (a.green / sumA - b.green / sumB).abs(),
          (a.blue / sumA - b.blue / sumB).abs(),
        ),
      );
      // Join bright/dark shading fragments of the same metal hue (chromaticity
      // stays close even when luminance changes), but never glue a warm
      // background blob or skin region of a different hue to the blade.
      if (chromaDelta > 0.045 || (lumaA - lumaB).abs() > 55) return false;
      if (ringSharpness > 0 && ringSharpness < 5.0) {
        // Defocused background: only merge fragments that are both in focus
        // and have a comparable sharpness, so blurred background patches that
        // happen to share the key hue are not glued onto the silhouette.
        final focusGate = math.max(2.2, ringSharpness * 2.0);
        if (a.focus < focusGate || b.focus < focusGate) return false;
        final maxFocus = math.max(a.focus, b.focus);
        final minFocus = math.min(a.focus, b.focus);
        if (minFocus < maxFocus * 0.40) return false;
      }
      return true;
    }

    final gapLimit = math.max(
      4.0,
      math.min(regionWidth, regionHeight) * gapFraction,
    );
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
      var focus = 0.0;
      final labels = <int>{};
      for (final index in indices) {
        final c = components[index];
        labels.add(c.label);
        area += c.area;
        focus += c.focus * c.area;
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
          focus: focus / area,
        ),
      );
    }
    return groups;
  }

  /// Fills gaps between the silhouette extremes of each slice across the
  /// key's minor axis. Only slices whose total span is at most ~2.1x the
  /// median slice span are reconstructed, so hollow blade bands fill in while
  /// wide hand/keyring outlines next to the head stay as they are.
  static void _fillSpanwiseConstrained(
    Uint8List mask,
    int width,
    int x0,
    int y0,
    int x1,
    int y1,
  ) {
    var count = 0;
    var sumX = 0.0;
    var sumY = 0.0;
    var minX = width;
    var maxX = 0;
    var minY = y1;
    var maxY = y0;
    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      for (var x = x0; x <= x1; x++) {
        if (mask[row + x] == 0) continue;
        count++;
        sumX += x;
        sumY += y;
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
      }
    }
    if (count < 2) return;
    final meanX = sumX / count;
    final meanY = sumY / count;
    var covXX = 0.0;
    var covYY = 0.0;
    var covXY = 0.0;
    for (var y = minY; y <= maxY; y++) {
      final row = y * width;
      for (var x = minX; x <= maxX; x++) {
        if (mask[row + x] == 0) continue;
        final dx = x - meanX;
        final dy = y - meanY;
        covXX += dx * dx;
        covYY += dy * dy;
        covXY += dx * dy;
      }
    }
    final angle = 0.5 * math.atan2(2 * covXY, covXX - covYY);
    final horizontalSpans = math.sin(angle).abs() >= math.cos(angle).abs();
    final gapLimit = math.max(
      8,
      (math.min(x1 - x0 + 1, y1 - y0 + 1) * 0.09).round(),
    );

    // Pass 1: measure the occupancy span of every slice.
    final sliceStart = horizontalSpans ? y0 : x0;
    final sliceEnd = horizontalSpans ? y1 : x1;
    final spans = Int32List(sliceEnd - sliceStart + 1);
    final firstPos = Int32List(spans.length);
    final lastPos = Int32List(spans.length);
    var positiveSlices = 0;
    for (var s = sliceStart; s <= sliceEnd; s++) {
      var first = -1;
      var last = -1;
      if (horizontalSpans) {
        final row = s * width;
        for (var x = x0; x <= x1; x++) {
          if (mask[row + x] == 0) continue;
          if (first < 0) first = x;
          last = x;
        }
      } else {
        for (var y = y0; y <= y1; y++) {
          if (mask[y * width + s] == 0) continue;
          if (first < 0) first = y;
          last = y;
        }
      }
      final idx = s - sliceStart;
      firstPos[idx] = first;
      lastPos[idx] = last;
      if (first >= 0) {
        positiveSlices++;
        spans[idx] = last - first + 1;
      }
    }
    if (positiveSlices == 0) return;
    final sortedSpans = <int>[
      for (final span in spans)
        if (span > 0) span,
    ]..sort();
    final medianSpan = sortedSpans[sortedSpans.length ~/ 2];
    final maxSpan = (medianSpan * 2.1).round();

    // Pass 2: bridge internal gaps of blade-width slices.
    for (var s = sliceStart; s <= sliceEnd; s++) {
      final idx = s - sliceStart;
      final first = firstPos[idx];
      if (first < 0) continue;
      final last = lastPos[idx];
      if (last - first + 1 > maxSpan) continue;
      var previousEnd = -1;
      var inRun = false;
      if (horizontalSpans) {
        final row = s * width;
        for (var x = first; x <= last; x++) {
          final on = mask[row + x] != 0;
          if (on) {
            if (!inRun && previousEnd >= 0) {
              final gap = x - previousEnd - 1;
              if (gap > 0 && gap <= gapLimit) {
                for (var gx = previousEnd + 1; gx < x; gx++) {
                  mask[row + gx] = 255;
                }
              }
            }
            inRun = true;
            previousEnd = x;
          } else {
            inRun = false;
          }
        }
      } else {
        for (var y = first; y <= last; y++) {
          final on = mask[y * width + s] != 0;
          if (on) {
            if (!inRun && previousEnd >= 0) {
              final gap = y - previousEnd - 1;
              if (gap > 0 && gap <= gapLimit) {
                for (var gy = previousEnd + 1; gy < y; gy++) {
                  mask[gy * width + s] = 255;
                }
              }
            }
            inRun = true;
            previousEnd = y;
          } else {
            inRun = false;
          }
        }
      }
    }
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
    required this.focus,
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
  final double focus;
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
    required this.focus,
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
  final double focus;
}
