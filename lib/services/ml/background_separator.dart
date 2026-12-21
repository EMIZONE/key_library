import 'dart:math' as math;
import 'dart:typed_data';

import 'rgb_image_data.dart';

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

/// Robust linear colour model of the background surface estimated from the
/// guide border ring.
///
/// Each channel is modelled as `origin + slopeX * u + slopeY * v` where `u`
/// and `v` are normalised guide coordinates in `[-1, 1]`. This follows smooth
/// illumination gradients, vignetting and colour casts that a single colour
/// cluster cannot represent.
class BackgroundPlane {
  const BackgroundPlane({
    required this.centerX,
    required this.centerY,
    required this.halfWidth,
    required this.halfHeight,
    required this.redOrigin,
    required this.redSlopeX,
    required this.redSlopeY,
    required this.greenOrigin,
    required this.greenSlopeX,
    required this.greenSlopeY,
    required this.blueOrigin,
    required this.blueSlopeX,
    required this.blueSlopeY,
  });

  final double centerX;
  final double centerY;
  final double halfWidth;
  final double halfHeight;
  final double redOrigin;
  final double redSlopeX;
  final double redSlopeY;
  final double greenOrigin;
  final double greenSlopeX;
  final double greenSlopeY;
  final double blueOrigin;
  final double blueSlopeX;
  final double blueSlopeY;

  ({double r, double g, double b}) colorAt(double x, double y) {
    final u = (x - centerX) / halfWidth;
    final v = (y - centerY) / halfHeight;
    return (
      r: (redOrigin + redSlopeX * u + redSlopeY * v)
          .clamp(0.0, 255.0)
          .toDouble(),
      g: (greenOrigin + greenSlopeX * u + greenSlopeY * v)
          .clamp(0.0, 255.0)
          .toDouble(),
      b: (blueOrigin + blueSlopeX * u + blueSlopeY * v)
          .clamp(0.0, 255.0)
          .toDouble(),
    );
  }
}

/// Background colour clusters and shadow rules used to separate the key.
///
/// The border ring contributes several colour clusters for busy surfaces, and
/// the fitted [plane] follows the dominant border colour across the guide.
/// Pixels explained by either model (or by the shadow rules) are background.
class KeyBackground {
  const KeyBackground({
    required this.clusters,
    this.shadowMaxLumaDrop = defaultShadowMaxLumaDrop,
    this.plane,
    this.lumaTolerance = defaultLumaTolerance,
    this.colorTolerance = defaultColorTolerance,
  });

  static const double defaultLumaTolerance = 24.0;
  static const double defaultColorTolerance = 40.0;
  static const double defaultShadowMaxLumaDrop = 76.0;
  static const double shadowChromaTolerance = 0.045;

  final List<KeyColorCluster> clusters;

  /// Scaled with global tone gain so contrast stretching does not turn a
  /// normal soft shadow into foreground.
  final double shadowMaxLumaDrop;

  /// Local background model fitted to the guide border ring.
  final BackgroundPlane? plane;

  /// Adaptive tolerances computed from the border ring residual noise and
  /// texture energy by [BackgroundSeparator].
  final double lumaTolerance;
  final double colorTolerance;

  static double _luma(num r, num g, num b) => 0.299 * r + 0.587 * g + 0.114 * b;

  bool _clusterExplained(KeyColorCluster cluster, int r, int g, int b) {
    final sampleLuma = _luma(r, g, b);
    if ((sampleLuma - cluster.luma).abs() <= lumaTolerance) return true;
    final maxColorDelta = math.max(
      (r - cluster.red).abs(),
      math.max((g - cluster.green).abs(), (b - cluster.blue).abs()),
    );
    return maxColorDelta <= colorTolerance;
  }

  bool _shadowLikeAgainst(
    double referenceLuma,
    double referenceRed,
    double referenceGreen,
    double referenceBlue,
    int r,
    int g,
    int b,
  ) {
    final sampleLuma = _luma(r, g, b);
    final drop = referenceLuma - sampleLuma;
    if (drop <= lumaTolerance || drop > shadowMaxLumaDrop) return false;
    final sampleSum = math.max(1, r + g + b);
    final referenceSum = math.max(
      1.0,
      referenceRed + referenceGreen + referenceBlue,
    );
    final redDiff = (r / sampleSum - referenceRed / referenceSum).abs();
    final greenDiff = (g / sampleSum - referenceGreen / referenceSum).abs();
    final blueDiff = (b / sampleSum - referenceBlue / referenceSum).abs();
    return redDiff <= shadowChromaTolerance &&
        greenDiff <= shadowChromaTolerance &&
        blueDiff <= shadowChromaTolerance;
  }

  bool isShadowLike(int r, int g, int b) {
    for (final cluster in clusters) {
      if (_shadowLikeAgainst(
        cluster.luma.toDouble(),
        cluster.red.toDouble(),
        cluster.green.toDouble(),
        cluster.blue.toDouble(),
        r,
        g,
        b,
      )) {
        return true;
      }
    }
    return false;
  }

  /// True when the colour is explained by any border colour cluster or by a
  /// cast shadow of one of those clusters.
  bool isBackgroundByClusters(int r, int g, int b) {
    for (final cluster in clusters) {
      if (_clusterExplained(cluster, r, g, b)) return true;
    }
    return isShadowLike(r, g, b);
  }

  /// Legacy colour-only check used when no guide coordinate is available.
  bool isForeground(int r, int g, int b) => !isBackgroundByClusters(r, g, b);

  /// Foreground check at guide-space coordinate `(x, y)`.
  ///
  /// Uses the local background plane when present (so lighting gradients and
  /// textured surfaces are handled consistently with the guide mask), then
  /// falls back to the border colour clusters and shadow rules.
  bool isForegroundAt(double x, double y, int r, int g, int b) {
    final model = plane;
    if (model != null) {
      final u = (x - model.centerX) / model.halfWidth;
      final v = (y - model.centerY) / model.halfHeight;
      final pr = model.redOrigin + model.redSlopeX * u + model.redSlopeY * v;
      final pg =
          model.greenOrigin + model.greenSlopeX * u + model.greenSlopeY * v;
      final pb = model.blueOrigin + model.blueSlopeX * u + model.blueSlopeY * v;
      final clampedR = pr.clamp(0.0, 255.0);
      final clampedG = pg.clamp(0.0, 255.0);
      final clampedB = pb.clamp(0.0, 255.0);
      final sampleLuma = _luma(r, g, b);
      final modelLuma = _luma(clampedR, clampedG, clampedB);
      if ((sampleLuma - modelLuma).abs() <= lumaTolerance) return false;
      final maxColorDelta = math.max(
        (r - clampedR).abs(),
        math.max((g - clampedG).abs(), (b - clampedB).abs()),
      );
      if (maxColorDelta <= colorTolerance) return false;
      if (_shadowLikeAgainst(
        modelLuma,
        clampedR,
        clampedG,
        clampedB,
        r,
        g,
        b,
      )) {
        return false;
      }
    }
    return !isBackgroundByClusters(r, g, b);
  }
}

/// Result of separating the guide image into background and candidate
/// foreground pixels.
class BackgroundSeparation {
  const BackgroundSeparation({
    required this.foreground,
    required this.background,
    required this.shadowPixels,
    required this.shadowRatio,
    required this.grownFraction,
    required this.ringInlierFraction,
    required this.ringCoverage,
    required this.planeRms,
    required this.textureEnergy,
    required this.regionPixels,
  });

  /// `255` for candidate foreground pixels, `0` for background.
  final Uint8List foreground;
  final KeyBackground background;
  final int shadowPixels;
  final double shadowRatio;

  /// Fraction of region pixels absorbed from the foreground into the
  /// background by the edge-gated border growth.
  final double grownFraction;

  /// Fraction of border ring pixels that fit the local background plane.
  final double ringInlierFraction;

  /// Fraction of border ring pixels classified as background (plane, colour
  /// clusters or shadow rules).
  final double ringCoverage;

  /// RMS luminance residual of the border ring around the fitted plane.
  final double planeRms;

  /// Mean luminance gradient energy of inlier border ring pixels.
  final double textureEnergy;

  final int regionPixels;
}

/// Adaptive background separator for the key guide image.
///
/// 1. Fits a robust local colour plane to the border ring (handles lighting
///    gradients and vignetting) and measures residual noise and texture.
/// 2. Builds border colour clusters for patterned / multi-colour backgrounds.
/// 3. Classifies pixels with the local plane and clusters using adaptive
///    tolerances, keeping cast shadows as background.
/// 4. Grows the background from the border into weak-gradient, colour-continuous
///    foreground pixels so textured surfaces that drift from the plane model
///    do not become false key material. Edges of the key act as barriers.
class BackgroundSeparator {
  const BackgroundSeparator({
    this.lumaToleranceFloor = 24.0,
    this.colorToleranceFloor = 40.0,
    this.maxLumaTolerance = 52.0,
    this.maxColorTolerance = 72.0,
    this.ringFraction = 0.06,
    this.driftFloor = 18.0,
    this.edgeGateFloor = 18.0,
    this.maxEdgeGate = 48.0,
    this.maxDrift = 30.0,
  });

  final double lumaToleranceFloor;
  final double colorToleranceFloor;
  final double maxLumaTolerance;
  final double maxColorTolerance;
  final double ringFraction;
  final double driftFloor;
  final double edgeGateFloor;
  final double maxEdgeGate;
  final double maxDrift;

  BackgroundSeparation separate(
    RgbImageData image, {
    required int x0,
    required int y0,
    required int x1,
    required int y1,
    double shadowDropScale = 1.0,
  }) {
    final width = image.width;
    final height = image.height;
    final total = width * height;
    final rgb = image.rgb;
    final regionWidth = x1 - x0 + 1;
    final regionHeight = y1 - y0 + 1;
    final regionPixels = regionWidth * regionHeight;
    final centerX = (x0 + x1) / 2.0;
    final centerY = (y0 + y1) / 2.0;
    final halfW = math.max(1.0, (x1 - x0) / 2.0);
    final halfH = math.max(1.0, (y1 - y0) / 2.0);
    final uStep = 1.0 / halfW;

    final ring = math.max(
      3,
      math.min(
        (math.min(regionWidth, regionHeight) * ringFraction).round(),
        math.min(regionWidth, regionHeight) ~/ 3,
      ),
    );

    // --- Border ring samples (every 2 px) for the robust plane fit. -------
    final sampleIdx = <int>[];
    void addSample(int x, int y) => sampleIdx.add(y * width + x);
    for (var x = x0; x <= x1; x += 3) {
      for (var d = 0; d < ring; d += 2) {
        addSample(x, y0 + d);
        addSample(x, y1 - d);
      }
    }
    for (var y = y0 + ring; y <= y1 - ring; y += 3) {
      for (var d = 0; d < ring; d += 2) {
        addSample(x0 + d, y);
        addSample(x1 - d, y);
      }
    }
    final sampleCount = sampleIdx.length;
    final sampleU = Float64List(sampleCount);
    final sampleV = Float64List(sampleCount);
    final sampleR = Uint8List(sampleCount);
    final sampleG = Uint8List(sampleCount);
    final sampleB = Uint8List(sampleCount);
    final sampleDist = Float32List(sampleCount);
    final histR = Int32List(256);
    final histG = Int32List(256);
    final histB = Int32List(256);
    for (var i = 0; i < sampleCount; i++) {
      final idx = sampleIdx[i];
      final x = idx % width;
      final y = idx ~/ width;
      sampleU[i] = (x - centerX) / halfW;
      sampleV[i] = (y - centerY) / halfH;
      final i3 = idx * 3;
      final r = rgb[i3];
      final g = rgb[i3 + 1];
      final b = rgb[i3 + 2];
      sampleR[i] = r;
      sampleG[i] = g;
      sampleB[i] = b;
      histR[r]++;
      histG[g]++;
      histB[b]++;
    }

    // --- Robust local plane fit (IRLS with median initialisation). -------
    var rO = _histogramMedian(histR, sampleCount);
    var gO = _histogramMedian(histG, sampleCount);
    var bO = _histogramMedian(histB, sampleCount);
    var rX = 0.0;
    var rY = 0.0;
    var gX = 0.0;
    var gY = 0.0;
    var bX = 0.0;
    var bY = 0.0;

    if (sampleCount > 0) {
      const maxIterations = 4;
      final residualHist = Int32List(256);
      for (var iteration = 0; iteration < maxIterations; iteration++) {
        residualHist.fillRange(0, 256, 0);
        for (var i = 0; i < sampleCount; i++) {
          final u = sampleU[i];
          final v = sampleV[i];
          var dr = sampleR[i] - (rO + rX * u + rY * v);
          if (dr < 0) dr = -dr;
          var dg = sampleG[i] - (gO + gX * u + gY * v);
          if (dg < 0) dg = -dg;
          var db = sampleB[i] - (bO + bX * u + bY * v);
          if (db < 0) db = -db;
          var distance = dr > dg ? dr : dg;
          if (db > distance) distance = db;
          sampleDist[i] = distance;
          var bin = distance.round();
          if (bin > 255) bin = 255;
          residualHist[bin]++;
        }
        final robustSigma =
            1.4826 * _histogramMedian(residualHist, sampleCount);
        final limit = math.max(22.0, 2.5 * robustSigma);

        var s0 = 0.0;
        var su = 0.0;
        var sv = 0.0;
        var suu = 0.0;
        var suv = 0.0;
        var svv = 0.0;
        var sr = 0.0;
        var sru = 0.0;
        var srv = 0.0;
        var sg = 0.0;
        var sgu = 0.0;
        var sgv = 0.0;
        var sb = 0.0;
        var sbu = 0.0;
        var sbv = 0.0;
        var inliers = 0;
        for (var i = 0; i < sampleCount; i++) {
          if (sampleDist[i] > limit) continue;
          final u = sampleU[i];
          final v = sampleV[i];
          final r = sampleR[i];
          final g = sampleG[i];
          final b = sampleB[i];
          inliers++;
          s0 += 1;
          su += u;
          sv += v;
          suu += u * u;
          suv += u * v;
          svv += v * v;
          sr += r;
          sru += r * u;
          srv += r * v;
          sg += g;
          sgu += g * u;
          sgv += g * v;
          sb += b;
          sbu += b * u;
          sbv += b * v;
        }
        if (inliers < math.max(24, sampleCount ~/ 5)) break;
        final fitR = _solveSymmetric3(s0, su, sv, suu, suv, svv, sr, sru, srv);
        final fitG = _solveSymmetric3(s0, su, sv, suu, suv, svv, sg, sgu, sgv);
        final fitB = _solveSymmetric3(s0, su, sv, suu, suv, svv, sb, sbu, sbv);
        if (fitR == null || fitG == null || fitB == null) break;
        rO = fitR[0];
        rX = fitR[1];
        rY = fitR[2];
        gO = fitG[0];
        gX = fitG[1];
        gY = fitG[2];
        bO = fitB[0];
        bX = fitB[1];
        bY = fitB[2];
      }
    }
    final plane = BackgroundPlane(
      centerX: centerX,
      centerY: centerY,
      halfWidth: halfW,
      halfHeight: halfH,
      redOrigin: rO,
      redSlopeX: rX,
      redSlopeY: rY,
      greenOrigin: gO,
      greenSlopeX: gX,
      greenSlopeY: gY,
      blueOrigin: bO,
      blueSlopeX: bX,
      blueSlopeY: bY,
    );

    // --- Residual noise and adaptive tolerances around the fitted plane. --
    final residualHist = Int32List(256);
    for (var i = 0; i < sampleCount; i++) {
      final u = sampleU[i];
      final v = sampleV[i];
      var dr = sampleR[i] - (rO + rX * u + rY * v);
      if (dr < 0) dr = -dr;
      var dg = sampleG[i] - (gO + gX * u + gY * v);
      if (dg < 0) dg = -dg;
      var db = sampleB[i] - (bO + bX * u + bY * v);
      if (db < 0) db = -db;
      var distance = dr > dg ? dr : dg;
      if (db > distance) distance = db;
      var bin = distance.round();
      if (bin > 255) bin = 255;
      residualHist[bin]++;
    }
    final finalSigma = sampleCount == 0
        ? 0.0
        : 1.4826 * _histogramMedian(residualHist, sampleCount);
    final inlierLimit = math.max(22.0, 2.5 * finalSigma);

    final lumaMap = Float32List(total);
    final inlierMask = Uint8List(total);
    var ringPixels = 0;
    var ringInliers = 0;
    var lumaSqSum = 0.0;
    var colorSqSum = 0.0;
    final ringRowGroups = _ringRowGroups(x0, y0, x1, y1, ring);

    void collectStatsRow(int y, int startX, int endX) {
      final v = (y - centerY) / halfH;
      final rBase = rO + rY * v;
      final gBase = gO + gY * v;
      final bBase = bO + bY * v;
      final row = y * width;
      var u = (startX - centerX) * uStep;
      for (var x = startX; x <= endX; x++) {
        final idx = row + x;
        final i3 = idx * 3;
        final r = rgb[i3];
        final g = rgb[i3 + 1];
        final b = rgb[i3 + 2];
        final luma = 0.299 * r + 0.587 * g + 0.114 * b;
        lumaMap[idx] = luma;
        ringPixels++;
        final pr = rBase + rX * u;
        final pg = gBase + gX * u;
        final pb = bBase + bX * u;
        u += uStep;
        var dr = r - pr;
        if (dr < 0) dr = -dr;
        var dg = g - pg;
        if (dg < 0) dg = -dg;
        var db = b - pb;
        if (db < 0) db = -db;
        var distance = dr > dg ? dr : dg;
        if (db > distance) distance = db;
        if (distance > inlierLimit) continue;
        inlierMask[idx] = 1;
        ringInliers++;
        final dl = luma - (0.299 * pr + 0.587 * pg + 0.114 * pb);
        lumaSqSum += dl * dl;
        final rOff = r - pr;
        final gOff = g - pg;
        final bOff = b - pb;
        colorSqSum += (rOff * rOff + gOff * gOff + bOff * bOff) / 3.0;
      }
    }

    for (final group in ringRowGroups) {
      for (var y = group.startY; y <= group.endY; y++) {
        collectStatsRow(y, group.startX, group.endX);
      }
    }
    final planeRms = ringInliers == 0
        ? 0.0
        : math.sqrt(lumaSqSum / ringInliers);
    final sigmaColor = ringInliers == 0
        ? 0.0
        : math.sqrt(colorSqSum / ringInliers);

    var textureSum = 0.0;
    var textureCount = 0;
    void accumulateTextureRow(int y, int startX, int endX) {
      final row = y * width;
      for (var x = startX; x <= endX; x++) {
        final idx = row + x;
        if (inlierMask[idx] == 0) continue;
        if (x < x1 && inlierMask[idx + 1] != 0) {
          textureSum += (lumaMap[idx + 1] - lumaMap[idx]).abs();
          textureCount++;
        }
        if (y < y1 && inlierMask[idx + width] != 0) {
          textureSum += (lumaMap[idx + width] - lumaMap[idx]).abs();
          textureCount++;
        }
      }
    }

    for (final group in ringRowGroups) {
      for (var y = group.startY; y <= group.endY; y++) {
        accumulateTextureRow(y, group.startX, group.endX);
      }
    }
    final texture = textureCount == 0 ? 0.0 : textureSum / textureCount;

    final lumaTolerance = (lumaToleranceFloor + 2.0 * planeRms + 1.25 * texture)
        .clamp(lumaToleranceFloor, maxLumaTolerance)
        .toDouble();
    final colorTolerance =
        (colorToleranceFloor + 1.5 * sigmaColor + 1.25 * texture)
            .clamp(colorToleranceFloor, maxColorTolerance)
            .toDouble();
    final edgeGate = (edgeGateFloor + 2.0 * planeRms + 2.0 * texture)
        .clamp(edgeGateFloor, maxEdgeGate)
        .toDouble();
    final driftTolerance = (driftFloor + 0.5 * texture + 1.0 * planeRms)
        .clamp(driftFloor, maxDrift)
        .toDouble();
    // Growth only absorbs background texture drifting moderately from the
    // fitted surface; pixels that deviate far from it belong to the key or an
    // object, even if their colour happens to be continuous with a pixel that
    // was classified as a cast shadow near the silhouette.
    final growthDeviationCap = math.max(lumaTolerance, colorTolerance) * 2.0;

    final ringInlierFraction = ringPixels == 0 ? 0.0 : ringInliers / ringPixels;
    final clusters = _buildClusters(
      sampleR,
      sampleG,
      sampleB,
      plane: plane,
      anchorCount: (sampleCount * ringInlierFraction).round(),
    );
    final background = KeyBackground(
      clusters: clusters,
      shadowMaxLumaDrop:
          KeyBackground.defaultShadowMaxLumaDrop * shadowDropScale,
      plane: plane,
      lumaTolerance: lumaTolerance,
      colorTolerance: colorTolerance,
    );

    // --- Per-pixel classification. ---------------------------------------
    final isBg = Uint8List(total);
    final foregroundFlag = Uint8List(total);
    final shadowDropLimit = background.shadowMaxLumaDrop;
    var shadowPixels = 0;
    const shadowChroma = KeyBackground.shadowChromaTolerance;
    for (var y = y0; y <= y1; y++) {
      final v = (y - centerY) / halfH;
      final rBase = rO + rY * v;
      final gBase = gO + gY * v;
      final bBase = bO + bY * v;
      final row = y * width;
      var u = (x0 - centerX) * uStep;
      for (var x = x0; x <= x1; x++) {
        final idx = row + x;
        final i3 = idx * 3;
        final r = rgb[i3];
        final g = rgb[i3 + 1];
        final b = rgb[i3 + 2];
        final luma = 0.299 * r + 0.587 * g + 0.114 * b;
        lumaMap[idx] = luma;
        final pr = rBase + rX * u;
        final pg = gBase + gX * u;
        final pb = bBase + bX * u;
        u += uStep;
        final planeLuma = 0.299 * pr + 0.587 * pg + 0.114 * pb;
        final dl = luma - planeLuma;
        var dc = r - pr;
        if (dc < 0) dc = -dc;
        var off = g - pg;
        if (off < 0) off = -off;
        if (off > dc) dc = off;
        off = b - pb;
        if (off < 0) off = -off;
        if (off > dc) dc = off;
        final dlAbs = dl < 0 ? -dl : dl;
        var isBackground = dlAbs <= lumaTolerance || dc <= colorTolerance;
        if (!isBackground) {
          // Cast shadow of the local background surface: darker luma but the
          // same chromaticity, within the scaled drop limit.
          final drop = -dl;
          if (drop > lumaTolerance && drop <= shadowDropLimit) {
            final clampedR = pr.clamp(0.0, 255.0);
            final clampedG = pg.clamp(0.0, 255.0);
            final clampedB = pb.clamp(0.0, 255.0);
            final sampleSum = math.max(1, r + g + b);
            final planeSum = math.max(1.0, clampedR + clampedG + clampedB);
            if ((r / sampleSum - clampedR / planeSum).abs() <= shadowChroma &&
                (g / sampleSum - clampedG / planeSum).abs() <= shadowChroma &&
                (b / sampleSum - clampedB / planeSum).abs() <= shadowChroma) {
              isBackground = true;
              shadowPixels++;
            }
          }
        }
        if (!isBackground) {
          var clusterExplained = false;
          for (final cluster in clusters) {
            if ((luma - cluster.luma).abs() <= lumaTolerance) {
              clusterExplained = true;
              break;
            }
            var maxDelta = r - cluster.red;
            if (maxDelta < 0) maxDelta = -maxDelta;
            var clusterOff = g - cluster.green;
            if (clusterOff < 0) clusterOff = -clusterOff;
            if (clusterOff > maxDelta) maxDelta = clusterOff;
            clusterOff = b - cluster.blue;
            if (clusterOff < 0) clusterOff = -clusterOff;
            if (clusterOff > maxDelta) maxDelta = clusterOff;
            if (maxDelta <= colorTolerance) {
              clusterExplained = true;
              break;
            }
          }
          if (!clusterExplained) {
            if (background.isShadowLike(r, g, b)) {
              isBackground = true;
              shadowPixels++;
            }
          } else {
            isBackground = true;
          }
        }
        if (isBackground) {
          isBg[idx] = 1;
        } else {
          foregroundFlag[idx] = 1;
        }
      }
    }

    var ringBackground = 0;
    for (final group in ringRowGroups) {
      for (var y = group.startY; y <= group.endY; y++) {
        final row = y * width;
        for (var x = group.startX; x <= group.endX; x++) {
          if (isBg[row + x] != 0) ringBackground++;
        }
      }
    }

    // --- Edge-gated background growth from the border. --------------------
    final queue = Int32List(regionPixels);
    final queued = Uint8List(total);
    var tail = 0;
    bool hasBackgroundNeighbour(int x, int y) {
      final idx = y * width + x;
      if (x > x0 && isBg[idx - 1] != 0) return true;
      if (x < x1 && isBg[idx + 1] != 0) return true;
      if (y > y0 && isBg[idx - width] != 0) return true;
      if (y < y1 && isBg[idx + width] != 0) return true;
      return false;
    }

    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      for (var x = x0; x <= x1; x++) {
        final idx = row + x;
        if (foregroundFlag[idx] == 0) continue;
        if (hasBackgroundNeighbour(x, y)) {
          queued[idx] = 1;
          queue[tail++] = idx;
        }
      }
    }

    double gradientAt(int x, int y) {
      final xl = x > x0 ? x - 1 : x0;
      final xr = x < x1 ? x + 1 : x1;
      final yu = y > y0 ? y - 1 : y0;
      final yd = y < y1 ? y + 1 : y1;
      double at(int px, int py) => lumaMap[py * width + px];
      final gx =
          (at(xr, yu) +
              at(xr, y) +
              at(xr, yd) -
              at(xl, yu) -
              at(xl, y) -
              at(xl, yd)) /
          3.0;
      final gy =
          (at(xl, yd) +
              at(x, yd) +
              at(xr, yd) -
              at(xl, yu) -
              at(x, yu) -
              at(xr, yu)) /
          3.0;
      return math.sqrt(gx * gx + gy * gy);
    }

    var head = 0;
    var grownPixels = 0;
    while (head < tail) {
      final idx = queue[head++];
      if (isBg[idx] != 0) continue;
      final x = idx % width;
      final y = idx ~/ width;
      final i3 = idx * 3;
      final r = rgb[i3];
      final g = rgb[i3 + 1];
      final b = rgb[i3 + 2];
      final u = (x - centerX) * uStep;
      final v = (y - centerY) / halfH;
      final pr = rO + rX * u + rY * v;
      final pg = gO + gX * u + gY * v;
      final pb = bO + bX * u + bY * v;
      final planeLuma = 0.299 * pr + 0.587 * pg + 0.114 * pb;
      final deviation = math.max(
        (lumaMap[idx] - planeLuma).abs(),
        math.max((r - pr).abs(), math.max((g - pg).abs(), (b - pb).abs())),
      );
      if (deviation > growthDeviationCap) continue;
      var canGrow = false;
      bool deltaWithin(int neighbourIdx) {
        final n3 = neighbourIdx * 3;
        final delta = math.max(
          (r - rgb[n3]).abs(),
          math.max((g - rgb[n3 + 1]).abs(), (b - rgb[n3 + 2]).abs()),
        );
        return delta <= driftTolerance;
      }

      if (x > x0 && isBg[idx - 1] != 0 && deltaWithin(idx - 1)) {
        canGrow = true;
      } else if (x < x1 && isBg[idx + 1] != 0 && deltaWithin(idx + 1)) {
        canGrow = true;
      } else if (y > y0 && isBg[idx - width] != 0 && deltaWithin(idx - width)) {
        canGrow = true;
      } else if (y < y1 && isBg[idx + width] != 0 && deltaWithin(idx + width)) {
        canGrow = true;
      }
      if (!canGrow) continue;
      if (gradientAt(x, y) > edgeGate) continue;
      isBg[idx] = 1;
      foregroundFlag[idx] = 0;
      grownPixels++;

      void tryEnqueue(int nx, int ny) {
        final ni = ny * width + nx;
        if (isBg[ni] != 0 || queued[ni] != 0) return;
        queued[ni] = 1;
        queue[tail++] = ni;
      }

      if (x > x0) tryEnqueue(x - 1, y);
      if (x < x1) tryEnqueue(x + 1, y);
      if (y > y0) tryEnqueue(x, y - 1);
      if (y < y1) tryEnqueue(x, y + 1);
    }

    final foreground = Uint8List(total);
    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      for (var x = x0; x <= x1; x++) {
        final idx = row + x;
        if (foregroundFlag[idx] != 0) foreground[idx] = 255;
      }
    }

    return BackgroundSeparation(
      foreground: foreground,
      background: background,
      shadowPixels: shadowPixels,
      shadowRatio: regionPixels == 0 ? 0 : shadowPixels / regionPixels,
      grownFraction: regionPixels == 0 ? 0 : grownPixels / regionPixels,
      ringInlierFraction: ringInlierFraction,
      ringCoverage: ringPixels == 0 ? 0 : ringBackground / ringPixels,
      planeRms: planeRms,
      textureEnergy: texture,
      regionPixels: regionPixels,
    );
  }

  /// Splits the border ring into non-overlapping horizontal row groups so the
  /// ring can be walked without touching the interior of the guide.
  static List<_RingRowGroup> _ringRowGroups(
    int x0,
    int y0,
    int x1,
    int y1,
    int ring,
  ) {
    final groups = <_RingRowGroup>[];
    final topEnd = math.min(y0 + ring - 1, y1);
    groups.add(_RingRowGroup(y0, topEnd, x0, x1));
    final bottomStart = math.max(y1 - ring + 1, topEnd + 1);
    if (bottomStart <= y1) {
      groups.add(_RingRowGroup(bottomStart, y1, x0, x1));
    }
    final sideStart = topEnd + 1;
    final sideEnd = bottomStart - 1;
    if (sideStart <= sideEnd) {
      groups.add(_RingRowGroup(sideStart, sideEnd, x0, x0 + ring - 1));
      groups.add(_RingRowGroup(sideStart, sideEnd, x1 - ring + 1, x1));
    }
    return groups;
  }

  static double _histogramMedian(Int32List histogram, int count) {
    if (count <= 0) return 0;
    final target = (count + 1) ~/ 2;
    var accumulated = 0;
    for (var i = 0; i < histogram.length; i++) {
      accumulated += histogram[i];
      if (accumulated >= target) return i.toDouble();
    }
    return histogram.length - 1.0;
  }

  /// Solves a symmetric 3x3 system via Cramer's rule; returns `[a, b, c]`
  /// for the model `a + b*u + c*v`, or null when singular.
  static List<double>? _solveSymmetric3(
    double m00,
    double m01,
    double m02,
    double m11,
    double m12,
    double m22,
    double b0,
    double b1,
    double b2,
  ) {
    final det =
        m00 * (m11 * m22 - m12 * m12) -
        m01 * (m01 * m22 - m12 * m02) +
        m02 * (m01 * m12 - m11 * m02);
    if (!det.isFinite || det.abs() < 1e-9) return null;
    final detA =
        b0 * (m11 * m22 - m12 * m12) -
        m01 * (b1 * m22 - m12 * b2) +
        m02 * (b1 * m12 - m11 * b2);
    final detB =
        m00 * (b1 * m22 - m12 * b2) -
        b0 * (m01 * m22 - m12 * m02) +
        m02 * (m01 * b2 - b1 * m02);
    final detC =
        m00 * (m11 * b2 - b1 * m12) -
        m01 * (m01 * b2 - b1 * m02) +
        b0 * (m01 * m12 - m11 * m02);
    final a = detA / det;
    final b = detB / det;
    final c = detC / det;
    if (!a.isFinite || !b.isFinite || !c.isFinite) return null;
    return <double>[a, b, c];
  }

  static List<KeyColorCluster> _buildClusters(
    Uint8List sampleR,
    Uint8List sampleG,
    Uint8List sampleB, {
    required BackgroundPlane plane,
    required int anchorCount,
  }) {
    final total = sampleR.length;
    final counts = Int32List(512);
    final sums = Float64List(512 * 3);
    for (var i = 0; i < total; i++) {
      final r = sampleR[i];
      final g = sampleG[i];
      final b = sampleB[i];
      final key = ((r >> 5) << 6) | ((g >> 5) << 3) | (b >> 5);
      counts[key]++;
      sums[key * 3] += r;
      sums[key * 3 + 1] += g;
      sums[key * 3 + 2] += b;
    }
    final usedBins = <int>[];
    for (var i = 0; i < counts.length; i++) {
      if (counts[i] > 0) usedBins.add(i);
    }
    usedBins.sort((a, b) => counts[b].compareTo(counts[a]));
    final clusters = <KeyColorCluster>[];
    if (usedBins.isNotEmpty) {
      // Compare against the dominant background population (the largest
      // colour bin or the border pixels that fit the local plane, whichever
      // is larger) so a key or object touching the border is not mistaken
      // for a background colour when the background itself spans a gradient.
      final dominant = math.max(counts[usedBins.first], anchorCount);
      for (final bin in usedBins) {
        if (clusters.length >= 6) break;
        if (clusters.isNotEmpty && counts[bin] < dominant * 0.22) break;
        if (counts[bin] < math.max(4, total * 0.015)) continue;
        final count = counts[bin];
        final r = (sums[bin * 3] / count).round();
        final g = (sums[bin * 3 + 1] / count).round();
        final b = (sums[bin * 3 + 2] / count).round();
        clusters.add(
          KeyColorCluster(
            luma: (0.299 * r + 0.587 * g + 0.114 * b).round(),
            red: r,
            green: g,
            blue: b,
          ),
        );
      }
    }
    if (clusters.isEmpty) {
      final center = plane.colorAt(plane.centerX, plane.centerY);
      final r = center.r.round();
      final g = center.g.round();
      final b = center.b.round();
      clusters.add(
        KeyColorCluster(
          luma: (0.299 * r + 0.587 * g + 0.114 * b).round(),
          red: r,
          green: g,
          blue: b,
        ),
      );
    }
    return List<KeyColorCluster>.unmodifiable(clusters);
  }
}

class _RingRowGroup {
  const _RingRowGroup(this.startY, this.endY, this.startX, this.endX);

  final int startY;
  final int endY;
  final int startX;
  final int endX;
}
