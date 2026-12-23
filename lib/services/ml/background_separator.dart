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
/// A pixel is background when both its luminance and its colour channels are
/// close to the plane (or to a border cluster), or when it is a cast shadow
/// with the same chromaticity as the background.
class KeyBackground {
  const KeyBackground({
    required this.clusters,
    this.shadowMaxLumaDrop = defaultShadowMaxLumaDrop,
    this.plane,
    this.lumaTolerance = defaultLumaTolerance,
    this.chromaTolerance = defaultChromaTolerance,
  });

  static const double defaultLumaTolerance = 24.0;
  static const double defaultChromaTolerance = 0.075;
  static const double defaultShadowMaxLumaDrop = 76.0;

  final List<KeyColorCluster> clusters;

  /// Scaled with global tone gain so contrast stretching does not turn a
  /// normal soft shadow into foreground.
  final double shadowMaxLumaDrop;

  /// Local background model fitted to the guide border ring.
  final BackgroundPlane? plane;

  /// Adaptive tolerances computed from the border ring residual noise and
  /// texture energy by [BackgroundSeparator].
  final double lumaTolerance;

  /// Maximum per-channel difference of normalised chromaticity `(r, g, b) /
  /// (r + g + b)` allowed for a pixel to be considered background.
  final double chromaTolerance;

  static double _luma(num r, num g, num b) => 0.299 * r + 0.587 * g + 0.114 * b;

  static double _maxChromaDelta(
    int r,
    int g,
    int b,
    double refR,
    double refG,
    double refB,
  ) {
    final sampleSum = math.max(1.0, r + g + b + 0.0);
    final referenceSum = math.max(1.0, refR + refG + refB);
    var delta = (r / sampleSum - refR / referenceSum).abs();
    var other = (g / sampleSum - refG / referenceSum).abs();
    if (other > delta) delta = other;
    other = (b / sampleSum - refB / referenceSum).abs();
    if (other > delta) delta = other;
    return delta;
  }

  bool _clusterExplained(KeyColorCluster cluster, int r, int g, int b) {
    final sampleLuma = _luma(r, g, b);
    if ((sampleLuma - cluster.luma).abs() > lumaTolerance) return false;
    return _maxChromaDelta(
          r,
          g,
          b,
          cluster.red.toDouble(),
          cluster.green.toDouble(),
          cluster.blue.toDouble(),
        ) <=
        chromaTolerance;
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
    return _maxChromaDelta(
          r,
          g,
          b,
          referenceRed,
          referenceGreen,
          referenceBlue,
        ) <=
        chromaTolerance;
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
      final lumaClose = (sampleLuma - modelLuma).abs() <= lumaTolerance;
      if (lumaClose &&
          _maxChromaDelta(r, g, b, clampedR, clampedG, clampedB) <=
              chromaTolerance) {
        return false;
      }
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
    required this.ringInlierFraction,
    required this.ringCoverage,
    required this.planeRms,
    required this.textureEnergy,
    required this.regionPixels,
    this.centreSeed,
    this.centreSeedProtected = false,
    this.sharpness,
    this.focusDetail,
    this.ringSharpness = 0,
    this.ringFocus = 0,
    this.valueContrast = 0,
  });

  /// `255` for candidate foreground pixels, `0` for background.
  final Uint8List foreground;
  final KeyBackground background;
  final int shadowPixels;
  final double shadowRatio;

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

  /// Median colour sampled under the centre crosshair of the guide.
  final KeyColorCluster? centreSeed;

  /// True when the centre seed colour is distinct from the background plane
  /// and was protected from the background colour palette.
  final bool centreSeedProtected;

  /// Local luminance sharpness map (central gradient magnitude) per guide
  /// pixel. Close-up keys are in focus while complex backgrounds are often
  /// defocused, so this separates crisp key details from blurry background
  /// patches that share its colour family.
  final Float32List? sharpness;

  /// Local sharpness averaged over a 7x7 neighbourhood. Unlike the raw
  /// gradient ([sharpness]), which is only high on thin edges, this gives a
  /// thick response over crisp in-focus metal detail while defocused
  /// background patches stay near zero.
  final Float32List? focusDetail;

  /// Mean sharpness of the border ring background pixels.
  final double ringSharpness;

  /// Mean neighbourhood sharpness ([focusDetail]) of the border ring inlier
  /// pixels, used to set an adaptive in-focus gate on defocused backgrounds.
  final double ringFocus;

  /// Absolute luminance (value) contrast between the colour under the centre
  /// crosshair and the fitted background plane, normalised to 0..1.
  final double valueContrast;
}

/// Adaptive background separator for the key guide image.
///
/// 1. Fits a robust local colour plane to the border ring (handles lighting
///    gradients and vignetting) and measures residual noise and texture.
/// 2. Builds border colour clusters for patterned / multi-colour backgrounds.
/// 3. Classifies pixels against the local plane and clusters using adaptive
///    tolerances, requiring both luminance and colour-channel agreement so a
///    key that shares the background brightness but not its hue stays
///    foreground. Cast shadows with the background chromaticity remain
///    background.
///
/// The classifier is deliberately pure per-pixel: there is no region growth
/// that could leak across soft focus/camera-blurred key edges on textured
/// backgrounds (black fabric, wood grain), which used to eat the silhouette.
class BackgroundSeparator {
  const BackgroundSeparator({
    this.lumaToleranceFloor = 24.0,
    this.maxLumaTolerance = 40.0,
    this.chromaToleranceFloor = 0.03,
    this.maxChromaTolerance = 0.04,
    this.ringFraction = 0.06,
  });

  final double lumaToleranceFloor;
  final double maxLumaTolerance;
  final double chromaToleranceFloor;
  final double maxChromaTolerance;
  final double ringFraction;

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

    // --- Border ring samples (every 3 x 2 px) for the robust plane fit. ---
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
    var chromaSqSum = 0.0;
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
        final sampleSum = math.max(1.0, r + g + b + 0.0);
        final planeSum = math.max(1.0, pr + pg + pb);
        final drc = r / sampleSum - pr / planeSum;
        final dgc = g / sampleSum - pg / planeSum;
        final dbc = b / sampleSum - pb / planeSum;
        chromaSqSum += (drc * drc + dgc * dgc + dbc * dbc) / 3.0;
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
    final chromaSigma = ringInliers == 0
        ? 0.0
        : math.sqrt(chromaSqSum / ringInliers);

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

    final lumaTolerance = (lumaToleranceFloor + 1.0 * planeRms + 0.75 * texture)
        .clamp(lumaToleranceFloor, maxLumaTolerance)
        .toDouble();
    final chromaTolerance = (chromaToleranceFloor + 2.5 * chromaSigma)
        .clamp(chromaToleranceFloor, maxChromaTolerance)
        .toDouble();

    final ringInlierFraction = ringPixels == 0 ? 0.0 : ringInliers / ringPixels;
    final centreSeed = _sampleCentreSeed(
      rgb,
      width,
      (x0 + x1) ~/ 2,
      (y0 + y1) ~/ 2,
    );
    var centreSeedProtected = false;
    var valueContrast = 0.0;
    if (centreSeed != null) {
      final cx = ((x0 + x1) ~/ 2).toDouble();
      final cy = ((y0 + y1) ~/ 2).toDouble();
      final u = (cx - centerX) / halfW;
      final v = (cy - centerY) / halfH;
      final pr = (rO + rX * u + rY * v).clamp(0.0, 255.0);
      final pg = (gO + gX * u + gY * v).clamp(0.0, 255.0);
      final pb = (bO + bX * u + bY * v).clamp(0.0, 255.0);
      final seedLuma = centreSeed.luma.toDouble();
      final planeLuma = 0.299 * pr + 0.587 * pg + 0.114 * pb;
      final lumaDiff = (seedLuma - planeLuma).abs();
      valueContrast = (lumaDiff / 255.0).clamp(0.0, 1.0).toDouble();
      final chromaDelta = _chromaDeltaRgb(
        centreSeed.red.toDouble(),
        centreSeed.green.toDouble(),
        centreSeed.blue.toDouble(),
        pr,
        pg,
        pb,
      );
      final planeMatchesSeed =
          (lumaDiff <= lumaTolerance && chromaDelta <= chromaTolerance) ||
          (planeLuma - seedLuma > lumaTolerance &&
              planeLuma - seedLuma <=
                  KeyBackground.defaultShadowMaxLumaDrop * shadowDropScale &&
              chromaDelta <= chromaTolerance);
      var seedRingMatches = 0;
      for (var i = 0; i < sampleCount; i++) {
        final r = sampleR[i];
        final g = sampleG[i];
        final b = sampleB[i];
        final luma = 0.299 * r + 0.587 * g + 0.114 * b;
        if ((luma - seedLuma).abs() > lumaTolerance * 0.85) continue;
        if (_chromaDeltaRgb(
              r.toDouble(),
              g.toDouble(),
              b.toDouble(),
              centreSeed.red.toDouble(),
              centreSeed.green.toDouble(),
              centreSeed.blue.toDouble(),
            ) >
            chromaTolerance * 0.85) {
          continue;
        }
        seedRingMatches++;
      }
      final seedRingShare = sampleCount == 0
          ? 0.0
          : seedRingMatches / sampleCount;
      // A seed colour that is common around the border belongs to the
      // background (or to a hand holding the key) and must not be protected.
      centreSeedProtected = !planeMatchesSeed && seedRingShare < 0.18;
    }
    final clusters = _buildClusters(
      sampleR,
      sampleG,
      sampleB,
      plane: plane,
      lumaTolerance: lumaTolerance,
      chromaTolerance: chromaTolerance,
      protectedSeed: centreSeedProtected ? centreSeed : null,
    );
    final background = KeyBackground(
      clusters: clusters,
      shadowMaxLumaDrop:
          KeyBackground.defaultShadowMaxLumaDrop * shadowDropScale,
      plane: plane,
      lumaTolerance: lumaTolerance,
      chromaTolerance: chromaTolerance,
    );

    // --- Per-pixel classification. ---------------------------------------
    final isBg = Uint8List(total);
    final foregroundFlag = Uint8List(total);
    final shadowDropLimit = background.shadowMaxLumaDrop;
    var shadowPixels = 0;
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
        final pr = rBase + rX * u;
        final pg = gBase + gX * u;
        final pb = bBase + bX * u;
        u += uStep;
        final luma = 0.299 * r + 0.587 * g + 0.114 * b;
        lumaMap[idx] = luma;
        final planeLuma = 0.299 * pr + 0.587 * pg + 0.114 * pb;
        final dl = luma - planeLuma;
        final dlAbs = dl < 0 ? -dl : dl;
        final clampedR = pr.clamp(0.0, 255.0);
        final clampedG = pg.clamp(0.0, 255.0);
        final clampedB = pb.clamp(0.0, 255.0);
        final sampleSum = math.max(1.0, r + g + b + 0.0);
        final planeSum = math.max(1.0, clampedR + clampedG + clampedB);
        // Chromaticity distance between the pixel and the local plane.
        var chromaDelta = (r / sampleSum - clampedR / planeSum).abs();
        var chromaOff = (g / sampleSum - clampedG / planeSum).abs();
        if (chromaOff > chromaDelta) chromaDelta = chromaOff;
        chromaOff = (b / sampleSum - clampedB / planeSum).abs();
        if (chromaOff > chromaDelta) chromaDelta = chromaOff;
        // Background needs both luminance and chromaticity agreement with
        // the local surface; a key that shares the background brightness but
        // not its hue (brass on dark fabric, for example) stays foreground.
        var isBackground =
            dlAbs <= lumaTolerance && chromaDelta <= chromaTolerance;
        if (!isBackground) {
          // Cast shadow of the local background surface: darker luma but the
          // same chromaticity, within the scaled drop limit.
          final drop = -dl;
          if (drop > lumaTolerance &&
              drop <= shadowDropLimit &&
              chromaDelta <= chromaTolerance) {
            isBackground = true;
            shadowPixels++;
          }
        }
        if (!isBackground) {
          var clusterExplained = false;
          for (final cluster in clusters) {
            if ((luma - cluster.luma).abs() > lumaTolerance) continue;
            final clusterSum = math.max(
              1.0,
              (cluster.red + cluster.green + cluster.blue).toDouble(),
            );
            var cDelta = (r / sampleSum - cluster.red / clusterSum).abs();
            var cOff = (g / sampleSum - cluster.green / clusterSum).abs();
            if (cOff > cDelta) cDelta = cOff;
            cOff = (b / sampleSum - cluster.blue / clusterSum).abs();
            if (cOff > cDelta) cDelta = cOff;
            if (cDelta <= chromaTolerance) {
              clusterExplained = true;
              break;
            }
          }
          if (clusterExplained) {
            isBackground = true;
          } else if (background.isShadowLike(r, g, b)) {
            isBackground = true;
            shadowPixels++;
          }
        }
        if (isBackground) {
          isBg[idx] = 1;
        } else {
          foregroundFlag[idx] = 1;
        }
      }
    }

    // Local sharpness map: central luminance gradient magnitude. Blurred
    // backgrounds stay low while in-focus keys keep crisp edges and metal
    // machining detail.
    final sharpness = Float32List(total);
    for (var y = y0; y <= y1; y++) {
      final yu = y > y0 ? y - 1 : y0;
      final yd = y < y1 ? y + 1 : y1;
      final row = y * width;
      final upRow = yu * width;
      final downRow = yd * width;
      for (var x = x0; x <= x1; x++) {
        final xl = x > x0 ? x - 1 : x0;
        final xr = x < x1 ? x + 1 : x1;
        final gx = lumaMap[row + xr] - lumaMap[row + xl];
        final gy = lumaMap[downRow + x] - lumaMap[upRow + x];
        sharpness[row + x] = (gx.abs() + gy.abs()) * 0.5;
      }
    }
    // Thick focus response: box-average the raw sharpness over the guide
    // region so crisp key outlines and machining grooves become solid blobs,
    // while out-of-focus background patches remain weak.
    final focusDetail = Float32List(total);
    _boxBlurRegion(sharpness, focusDetail, width, x0, y0, x1, y1, const <int>[
      1,
    ]);
    var ringBackground = 0;
    var ringSharpnessSum = 0.0;
    var ringFocusSum = 0.0;
    for (final group in ringRowGroups) {
      for (var y = group.startY; y <= group.endY; y++) {
        final row = y * width;
        for (var x = group.startX; x <= group.endX; x++) {
          final idx = row + x;
          if (isBg[idx] == 0) continue;
          ringBackground++;
          if (inlierMask[idx] != 0) {
            ringSharpnessSum += sharpness[idx];
            ringFocusSum += focusDetail[idx];
          }
        }
      }
    }
    final ringSharpness = ringInliers == 0
        ? 0.0
        : ringSharpnessSum / ringInliers;
    final ringFocus = ringInliers == 0 ? 0.0 : ringFocusSum / ringInliers;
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
      ringInlierFraction: ringInlierFraction,
      ringCoverage: ringPixels == 0 ? 0 : ringBackground / ringPixels,
      planeRms: planeRms,
      textureEnergy: texture,
      regionPixels: regionPixels,
      centreSeed: centreSeed,
      centreSeedProtected: centreSeedProtected,
      sharpness: sharpness,
      focusDetail: focusDetail,
      ringSharpness: ringSharpness,
      ringFocus: ringFocus,
      valueContrast: valueContrast,
    );
  }

  /// Separable box blur restricted to the guide region; values outside the
  /// region are never read. Uses sliding sums so the cost is linear.
  static void _boxBlurRegion(
    Float32List src,
    Float32List dst,
    int width,
    int x0,
    int y0,
    int x1,
    int y1,
    List<int> radii,
  ) {
    if (radii.isEmpty) return;
    final radius = radii.first;
    if (radius <= 0) {
      radii.length > 1
          ? _boxBlurRegion(src, dst, width, x0, y0, x1, y1, radii.sublist(1))
          : dst.setRange(0, src.length, src);
      return;
    }
    final temp = Float32List(src.length);
    final window = 2 * radius + 1;
    for (var y = y0; y <= y1; y++) {
      final row = y * width;
      var sum = 0.0;
      for (var k = -radius; k <= radius; k++) {
        final sx = (x0 + k).clamp(x0, x1);
        sum += src[row + sx];
      }
      for (var x = x0; x <= x1; x++) {
        temp[row + x] = sum / window;
        final addX = (x + radius + 1).clamp(x0, x1);
        final subX = (x - radius).clamp(x0, x1);
        sum += src[row + addX] - src[row + subX];
      }
    }
    for (var x = x0; x <= x1; x++) {
      var sum = 0.0;
      for (var k = -radius; k <= radius; k++) {
        final sy = (y0 + k).clamp(y0, y1);
        sum += temp[sy * width + x];
      }
      for (var y = y0; y <= y1; y++) {
        dst[y * width + x] = sum / window;
        final addY = (y + radius + 1).clamp(y0, y1);
        final subY = (y - radius).clamp(y0, y1);
        sum += temp[addY * width + x] - temp[subY * width + x];
      }
    }
  }

  static KeyColorCluster? _sampleCentreSeed(
    Uint8List rgb,
    int width,
    int cx,
    int cy,
  ) {
    const radius = 5;
    final reds = <int>[];
    final greens = <int>[];
    final blues = <int>[];
    final height = rgb.length ~/ (width * 3);
    for (var dy = -radius; dy <= radius; dy++) {
      final y = cy + dy;
      if (y < 0 || y >= height) continue;
      for (var dx = -radius; dx <= radius; dx++) {
        final x = cx + dx;
        if (x < 0 || x >= width) continue;
        final i3 = (y * width + x) * 3;
        reds.add(rgb[i3]);
        greens.add(rgb[i3 + 1]);
        blues.add(rgb[i3 + 2]);
      }
    }
    if (reds.isEmpty) return null;
    reds.sort();
    greens.sort();
    blues.sort();
    final mid = reds.length ~/ 2;
    final r = reds[mid];
    final g = greens[mid];
    final b = blues[mid];
    return KeyColorCluster(
      luma: (0.299 * r + 0.587 * g + 0.114 * b).round(),
      red: r,
      green: g,
      blue: b,
    );
  }

  static double _chromaDeltaRgb(
    double r,
    double g,
    double b,
    double otherR,
    double otherG,
    double otherB,
  ) {
    final sum = math.max(1.0, r + g + b);
    final otherSum = math.max(1.0, otherR + otherG + otherB);
    var delta = (r / sum - otherR / otherSum).abs();
    var other = (g / sum - otherG / otherSum).abs();
    if (other > delta) delta = other;
    other = (b / sum - otherB / otherSum).abs();
    if (other > delta) delta = other;
    return delta;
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

  /// Builds a palette of up to eight background colour families from the
  /// border ring with deterministic k-means in (luma, chromaticity) space.
  ///
  /// Complex or defocused backgrounds usually show several colour families
  /// around the guide (dark areas, warm objects, a hand holding the key...).
  /// Modelling them explicitly keeps those regions as background instead of
  /// fragmenting them into false foreground components. When the centre
  /// crosshair points at a key colour that is distinct from the background
  /// plane, samples close to that colour are excluded so the key cannot turn
  /// into a background cluster just because it touches the guide border.
  static List<KeyColorCluster> _buildClusters(
    Uint8List sampleR,
    Uint8List sampleG,
    Uint8List sampleB, {
    required BackgroundPlane plane,
    required double lumaTolerance,
    required double chromaTolerance,
    KeyColorCluster? protectedSeed,
  }) {
    final total = sampleR.length;
    final lumaScale = math.max(1.0, lumaTolerance);
    final chromaScale = math.max(0.01, chromaTolerance);
    final indices = <int>[];
    for (var i = 0; i < total; i++) {
      if (protectedSeed != null) {
        final r = sampleR[i];
        final g = sampleG[i];
        final b = sampleB[i];
        final luma = 0.299 * r + 0.587 * g + 0.114 * b;
        if ((luma - protectedSeed.luma).abs() <= lumaScale * 0.85 &&
            _chromaDeltaRgb(
                  r.toDouble(),
                  g.toDouble(),
                  b.toDouble(),
                  protectedSeed.red.toDouble(),
                  protectedSeed.green.toDouble(),
                  protectedSeed.blue.toDouble(),
                ) <=
                chromaScale * 0.85) {
          continue;
        }
      }
      indices.add(i);
    }
    if (indices.isEmpty) {
      for (var i = 0; i < total; i++) {
        indices.add(i);
      }
    }
    if (indices.isEmpty) return <KeyColorCluster>[];

    double scaledDistance(int i, double cr, double cg, double cb) {
      final r = sampleR[i].toDouble();
      final g = sampleG[i].toDouble();
      final b = sampleB[i].toDouble();
      final luma = 0.299 * r + 0.587 * g + 0.114 * b;
      final refLuma = 0.299 * cr + 0.587 * cg + 0.114 * cb;
      final sum = math.max(1.0, r + g + b);
      final refSum = math.max(1.0, cr + cg + cb);
      final dl = (luma - refLuma) / lumaScale;
      final dr = (r / sum - cr / refSum) / chromaScale;
      final db = (b / sum - cb / refSum) / chromaScale;
      return dl * dl + dr * dr + db * db;
    }

    // Deterministic farthest-first initialisation over a subsample: start at
    // the medoid (densest region) and repeatedly add the colour farthest from
    // the chosen centroids.
    final stride = math.max(1, indices.length ~/ 3000);
    final samplePoints = <int>[];
    for (var i = 0; i < indices.length; i += stride) {
      samplePoints.add(indices[i]);
    }
    var centroidR = <double>[];
    var centroidG = <double>[];
    var centroidB = <double>[];
    final pointCount = samplePoints.length;
    if (pointCount > 0) {
      var medoidIndex = samplePoints.first;
      var bestTotal = double.infinity;
      final medoidStep = math.max(1, pointCount ~/ 120);
      for (var a = 0; a < pointCount; a += medoidStep) {
        final ia = samplePoints[a];
        var totalDist = 0.0;
        final probeStep = math.max(1, pointCount ~/ 80);
        for (var b = 0; b < pointCount; b += probeStep) {
          totalDist += scaledDistance(
            ia,
            sampleR[samplePoints[b]].toDouble(),
            sampleG[samplePoints[b]].toDouble(),
            sampleB[samplePoints[b]].toDouble(),
          );
        }
        if (totalDist < bestTotal) {
          bestTotal = totalDist;
          medoidIndex = ia;
        }
      }
      const maxClusters = 8;
      centroidR.add(sampleR[medoidIndex].toDouble());
      centroidG.add(sampleG[medoidIndex].toDouble());
      centroidB.add(sampleB[medoidIndex].toDouble());
      while (centroidR.length < maxClusters) {
        var farthestPoint = -1;
        var farthestDist = 0.0;
        for (var p = 0; p < pointCount; p++) {
          final idx = samplePoints[p];
          var nearest = double.infinity;
          for (var k = 0; k < centroidR.length; k++) {
            final d = scaledDistance(
              idx,
              centroidR[k],
              centroidG[k],
              centroidB[k],
            );
            if (d < nearest) nearest = d;
          }
          if (nearest > farthestDist) {
            farthestDist = nearest;
            farthestPoint = idx;
          }
        }
        // Stop when the next family is essentially a duplicate colour.
        if (farthestPoint < 0 || farthestDist < 0.09) break;
        centroidR.add(sampleR[farthestPoint].toDouble());
        centroidG.add(sampleG[farthestPoint].toDouble());
        centroidB.add(sampleB[farthestPoint].toDouble());
      }

      // Lloyd iterations on the subsample.
      final k = centroidR.length;
      for (var iteration = 0; iteration < 4; iteration++) {
        final sumR = Float64List(k);
        final sumG = Float64List(k);
        final sumB = Float64List(k);
        final count = Int32List(k);
        for (var p = 0; p < pointCount; p++) {
          final idx = samplePoints[p];
          var nearest = double.infinity;
          var nearestK = 0;
          for (var c = 0; c < k; c++) {
            final d = scaledDistance(
              idx,
              centroidR[c],
              centroidG[c],
              centroidB[c],
            );
            if (d < nearest) {
              nearest = d;
              nearestK = c;
            }
          }
          count[nearestK]++;
          sumR[nearestK] += sampleR[idx];
          sumG[nearestK] += sampleG[idx];
          sumB[nearestK] += sampleB[idx];
        }
        for (var c = 0; c < k; c++) {
          if (count[c] == 0) continue;
          centroidR[c] = sumR[c] / count[c];
          centroidG[c] = sumG[c] / count[c];
          centroidB[c] = sumB[c] / count[c];
        }
      }

      // Final assignment over all ring samples for stable colour means/counts.
      final sumR = Float64List(k);
      final sumG = Float64List(k);
      final sumB = Float64List(k);
      final count = Int32List(k);
      for (final idx in indices) {
        var nearest = double.infinity;
        var nearestK = 0;
        for (var c = 0; c < k; c++) {
          final d = scaledDistance(
            idx,
            centroidR[c],
            centroidG[c],
            centroidB[c],
          );
          if (d < nearest) {
            nearest = d;
            nearestK = c;
          }
        }
        count[nearestK]++;
        sumR[nearestK] += sampleR[idx];
        sumG[nearestK] += sampleG[idx];
        sumB[nearestK] += sampleB[idx];
      }
      final minCount = math.max(8, (total * 0.025).round());
      final order = List<int>.generate(k, (c) => c)
        ..sort((a, b) => count[b].compareTo(count[a]));
      final clusters = <KeyColorCluster>[];
      for (final c in order) {
        if (count[c] < minCount) continue;
        final r = (sumR[c] / count[c]).round();
        final g = (sumG[c] / count[c]).round();
        final b = (sumB[c] / count[c]).round();
        clusters.add(
          KeyColorCluster(
            luma: (0.299 * r + 0.587 * g + 0.114 * b).round(),
            red: r,
            green: g,
            blue: b,
          ),
        );
      }
      if (clusters.isNotEmpty) {
        return List<KeyColorCluster>.unmodifiable(clusters);
      }
    }
    final center = plane.colorAt(plane.centerX, plane.centerY);
    final r = center.r.round();
    final g = center.g.round();
    final b = center.b.round();
    return List<KeyColorCluster>.unmodifiable(<KeyColorCluster>[
      KeyColorCluster(
        luma: (0.299 * r + 0.587 * g + 0.114 * b).round(),
        red: r,
        green: g,
        blue: b,
      ),
    ]);
  }
}

class _RingRowGroup {
  const _RingRowGroup(this.startY, this.endY, this.startX, this.endX);

  final int startY;
  final int endY;
  final int startX;
  final int endX;
}
