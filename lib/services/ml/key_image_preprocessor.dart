import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:image/image.dart' as img;

import '../../domain/models/capture_quality.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/models/processed_key_image.dart';
import '../../domain/ports/image_preprocessor.dart';
import '../diagnostics.dart';
import 'homography.dart';
import 'image_quality_estimator.dart';
import 'key_geometry.dart';
import 'key_segmenter.dart';
import 'pipeline_config.dart';
import 'reference_original.dart';
import 'rgb_image_data.dart';
import 'rgb_source_image.dart';

/// Preprocesses a guided key photo taken on a contrasting surface.
///
/// The blade is located at any in-plane orientation from the key silhouette.
/// A tip-anchored window scaled by blade shaft thickness is resampled to the
/// model input size with neutral background and enhanced grayscale edges.
class KeyImagePreprocessor implements ImagePreprocessor {
  const KeyImagePreprocessor({
    this.qualityEstimator = const ImageQualityEstimator(
      minLaplacianVariance: 18.0,
    ),
    this.segmenter = const KeySegmenter(
      insetFraction: 0.015,
      maxKeyAreaFraction: 0.72,
      multipleComponentRatio: 0.65,
      maxFragmentRatio: 1.15,
      rejectBoundaryContact: false,
    ),
    this.enableDiagnostics = kKeyDiagnostics,
  });

  final ImageQualityEstimator qualityEstimator;
  final KeySegmenter segmenter;

  /// Debug builds keep an annotated detection image for scan history.
  final bool enableDiagnostics;

  @override
  Future<PreprocessOutcome> process(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    return processBytes(jpegBytes, region: region);
  }

  PreprocessOutcome processBytes(Uint8List jpegBytes, {CaptureRegion? region}) {
    final outcome = _processBytesInternal(jpegBytes, region: region);
    _dumpDebugOriginal(jpegBytes, region, outcome);
    return outcome;
  }

  PreprocessOutcome _processBytesInternal(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) {
    final total = Stopwatch()..start();
    var mark = 0;
    final RgbSourceImage? source;
    try {
      source = RgbSourceImage.tryDecode(jpegBytes);
    } on Object {
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.decodeFailed]),
      );
    }
    if (source == null) {
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.decodeFailed]),
      );
    }
    final decodeMs = total.elapsedMilliseconds;
    mark = total.elapsedMilliseconds;

    final crop = _cropGuideRegion(source, region);
    final cropMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    final originalGuide = crop.image;
    final tone = _estimateToneMap(originalGuide);
    final guide = _applyToneMap(originalGuide, tone.gain, tone.offset);
    final segmentation = segmenter.segment(guide, shadowDropScale: tone.gain);
    final segMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    if (segmentation is SegmentationFailure) {
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeyPerf] decode=${decodeMs}ms crop=${cropMs}ms seg=${segMs}ms '
          'failed=${segmentation.issue.name}',
        );
      }
      _dumpFailureDebug(guide, 'seg_${segmentation.issue.name}');
      return PreprocessFailure(
        CaptureQuality(<CaptureIssue>[segmentation.issue]),
      );
    }
    final segmented = segmentation as SegmentationSuccess;
    if (kKeyDiagnostics) {
      SegmentationComponent? selected;
      for (final component in segmented.components) {
        if (component.selected) {
          selected = component;
          break;
        }
      }
      debugPrint(
        '[KeySeg] clusters=${segmented.background.clusters.length} '
        'toneGain=${tone.gain.toStringAsFixed(2)} '
        'bgRms=${segmented.backgroundResidual.toStringAsFixed(2)} '
        'bgTexture=${segmented.backgroundTexture.toStringAsFixed(2)} '
        'ringFit=${segmented.backgroundInliers.toStringAsFixed(2)} '
        'ringBg=${segmented.backgroundCoverage.toStringAsFixed(2)} '
        'lumaTol=${segmented.lumaTolerance.toStringAsFixed(0)} '
        'chromaTol=${segmented.chromaTolerance.toStringAsFixed(3)} '
        'focus=${segmented.selectedFocus.toStringAsFixed(1)} '
        'bgFocus=${segmented.ringSharpness.toStringAsFixed(1)} '
        'colCov=${segmented.colourCoverage.toStringAsFixed(3)} '
        'focCov=${segmented.focusCoverage.toStringAsFixed(3)} '
        'cenCov=${segmented.centralFocusCoverage.toStringAsFixed(3)} '
        'mode=${segmented.backgroundMode.name} '
        'valueContrast=${segmented.valueContrast.toStringAsFixed(2)} '
        'reason=${segmented.backgroundReason} '
        'mask=${segmented.focusSegmented ? 'focus' : 'colour'} '
        'seed=${segmented.centreSeedUsed ? 'center' : 'auto'} '
        'shadowRatio=${segmented.shadowRatio.toStringAsFixed(3)} '
        'components=${segmented.components.length} '
        'selectedArea=${segmented.selectedArea} '
        'areaFraction=${(segmented.selectedArea / (guide.width * guide.height)).toStringAsFixed(3)} '
        'elongation=${segmented.selectedElongation.toStringAsFixed(2)} '
        'touchesBoundary=${segmented.selectedTouchesBoundary} '
        'bounds=(${selected?.bounds.minX},${selected?.bounds.minY})-'
        '(${selected?.bounds.maxX},${selected?.bounds.maxY})',
      );
    }
    final guideArea = guide.width * guide.height;
    final frame = _findBladeFrame(
      guide,
      segmented.mask,
      segmented.geometryMask,
      segmented.focusSegmented,
    );
    if (frame == null) {
      _dumpFailureDebug(guide, 'frame_null', mask: segmented.mask);
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.keyNotFound]),
      );
    }
    if (frame.clipped) {
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeyGeometry] clipped=true tipNearBoundaryOrWindowOutsideGuide '
          'frameWindow=${frame.windowSize.toStringAsFixed(1)}',
        );
      }
      _dumpFailureDebug(guide, 'frame_clipped', mask: segmented.mask);
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.keyClipped]),
      );
    }
    if (segmented.selectedArea > guideArea * 0.32 ||
        segmented.selectedElongation < 1.30) {
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeySeg] rejected mask quality: areaFraction='
          '${(segmented.selectedArea / guideArea).toStringAsFixed(3)} '
          'elongation=${segmented.selectedElongation.toStringAsFixed(2)} '
          'touchesBoundary=${segmented.selectedTouchesBoundary}',
        );
      }
      _dumpFailureDebug(guide, 'quality_ambiguous', mask: segmented.mask);
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.ambiguousMask]),
      );
    }
    if (qualityEstimator.isBlurry(originalGuide)) {
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeyPerf] decode=${decodeMs}ms crop=${cropMs}ms seg=${segMs}ms '
          'failed=blurred',
        );
      }
      _dumpFailureDebug(guide, 'quality_blurred', mask: segmented.mask);
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.blurred]),
      );
    }
    final geometryMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    if (kKeyDiagnostics) {
      debugPrint(
        '[KeyGeometry] roughFrame window=${frame.windowSize.toStringAsFixed(1)} '
        'center=(${frame.centerX.toStringAsFixed(1)},'
        '${frame.centerY.toStringAsFixed(1)}) '
        'angleDeg=${(math.atan2(frame.tipDirY, frame.tipDirX) * 180 / math.pi).toStringAsFixed(1)} '
        'clipped=false',
      );
    }
    // Matching uses one fixed, deterministic tip-anchored geometry. Spine and
    // perspective analysis is diagnostics-only now: it must never change the
    // descriptor between captures of the same key.
    if (enableDiagnostics) {
      final diagnosticFrame = frame.expanded();
      final spin = _analyzeSpine(
        segmented.mask,
        guide.width,
        guide.height,
        diagnosticFrame,
      );
      debugPrint(
        '[KeyGeometry] diagnosticOnly=true spine=${spin.side.name} '
        'fallback=${spin.fallback} score=${spin.fit.score.toStringAsFixed(3)} '
        'inlier=${spin.fit.inlierFraction.toStringAsFixed(2)} '
        'rms=${spin.fit.rmsResidual.toStringAsFixed(2)} applied=false',
      );
    }
    final processed = _cropBlade(
      source,
      crop,
      segmented,
      frame,
      null,
      tone.gain,
      tone.offset,
    );
    final rectifyMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    if (processed == null) {
      _dumpFailureDebug(guide, 'rectify_null', mask: segmented.mask);
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.keyNotFound]),
      );
    }
    if (processed.foregroundPixels == 0) {
      _dumpFailureDebug(guide, 'rectify_empty', mask: segmented.mask);
      return const PreprocessFailure(
        CaptureQuality(<CaptureIssue>[CaptureIssue.ambiguousMask]),
      );
    }
    final thumbnail = _encodeGuideThumbnail(
      originalGuide,
      maxSide: 384,
      quality: 65,
    );
    final thumbMs = total.elapsedMilliseconds - mark;
    mark = total.elapsedMilliseconds;
    Uint8List? diagnostic;
    if (enableDiagnostics) {
      diagnostic = _buildDiagnosticOverlay(crop, segmented, frame, processed);
    }
    final overlayMs = total.elapsedMilliseconds - mark;
    if (kKeyDiagnostics) {
      debugPrint(
        '[KeyPerf] decode=${decodeMs}ms crop=${cropMs}ms seg=${segMs}ms '
        'geometry=${geometryMs}ms rectify=${rectifyMs}ms '
        'thumb=${thumbMs}ms overlay=${overlayMs}ms '
        'total=${total.elapsedMilliseconds}ms '
        'thumbnailBytes=${thumbnail?.length ?? 0} '
        'diagnosticBytes=${diagnostic?.length ?? 0}',
      );
    }
    final original = encodeReferenceOriginal(jpegBytes);
    return PreprocessSuccess(
      processed,
      thumbnailJpeg: thumbnail,
      diagnosticJpeg: diagnostic,
      originalJpeg: original?.bytes,
      originalWidth: original?.width,
      originalHeight: original?.height,
    );
  }

  /// Review thumbnail taken from the 768 px guide crop (already resampled)
  /// instead of shrinking the full-resolution photo again.
  static Uint8List? _encodeGuideThumbnail(
    RgbImageData guide, {
    int maxSide = 384,
    int quality = 65,
  }) {
    try {
      final gw = guide.width;
      final gh = guide.height;
      final sourceMax = math.max(gw, gh);
      final int tw;
      final int th;
      if (sourceMax <= maxSide) {
        tw = gw;
        th = gh;
      } else {
        final scale = maxSide / sourceMax;
        tw = math.max(1, (gw * scale).round());
        th = math.max(1, (gh * scale).round());
      }
      final small = Uint8List(tw * th * 3);
      final stepX = gw / tw;
      final stepY = gh / th;
      var write = 0;
      for (var y = 0; y < th; y++) {
        final y0 = (y * stepY).floor();
        final y1 = math.min(gh, math.max(y0 + 1, ((y + 1) * stepY).ceil()));
        for (var x = 0; x < tw; x++) {
          final x0 = (x * stepX).floor();
          final x1 = math.min(gw, math.max(x0 + 1, ((x + 1) * stepX).ceil()));
          var r = 0;
          var g = 0;
          var b = 0;
          var count = 0;
          for (var sy = y0; sy < y1; sy++) {
            var i = (sy * gw + x0) * 3;
            for (var sx = x0; sx < x1; sx++) {
              r += guide.rgb[i];
              g += guide.rgb[i + 1];
              b += guide.rgb[i + 2];
              i += 3;
              count++;
            }
          }
          small[write++] = (r / count).round();
          small[write++] = (g / count).round();
          small[write++] = (b / count).round();
        }
      }
      final image = img.Image.fromBytes(
        width: tw,
        height: th,
        bytes: small.buffer,
        bytesOffset: small.offsetInBytes,
        order: img.ChannelOrder.rgb,
      );
      return Uint8List.fromList(img.encodeJpg(image, quality: quality));
    } on Object {
      return null;
    }
  }

  /// Mild global auto-levels used before segmentation. Low-light captures with
  /// compressed luminance range gain contrast; already-normal images stay
  /// almost unchanged. The same mapping is applied to high-resolution samples
  /// so the background palette remains consistent with the source image.
  static ({double gain, double offset}) _estimateToneMap(RgbImageData guide) {
    final histogram = List<int>.filled(256, 0);
    final width = guide.width;
    final height = guide.height;
    final pixels = width * height;
    final ring = math.max(4, (math.min(width, height) * 0.06).round());
    var ringSum = 0.0;
    var ringSumSq = 0.0;
    var ringCount = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = (y * width + x) * 3;
        final luma =
            (0.299 * guide.rgb[index] +
                    0.587 * guide.rgb[index + 1] +
                    0.114 * guide.rgb[index + 2])
                .round()
                .clamp(0, 255);
        histogram[luma]++;
        if (x < ring || x >= width - ring || y < ring || y >= height - ring) {
          ringSum += luma;
          ringSumSq += luma * luma;
          ringCount++;
        }
      }
    }
    // Never amplify a textured background: the boost would turn grain and
    // leather/paper texture into false foreground. Only apply auto-levels
    // when the border surface itself is uniform.
    if (ringCount > 0) {
      final mean = ringSum / ringCount;
      final variance = math.max(0.0, ringSumSq / ringCount - mean * mean);
      if (math.sqrt(variance) > 10.0) return (gain: 1.0, offset: 0.0);
    }
    int percentile(double fraction) {
      final target = math.max(1, (pixels * fraction).ceil());
      var cumulative = 0;
      for (var value = 0; value < 256; value++) {
        cumulative += histogram[value];
        if (cumulative >= target) return value;
      }
      return 128;
    }

    final low = percentile(0.02);
    final high = percentile(0.98);
    final range = high - low;
    if (range < 12) return (gain: 1.0, offset: 0.0);
    final gain = (235.0 / range).clamp(1.0, 1.45).toDouble();
    if ((gain - 1.0).abs() < 0.01) return (gain: 1.0, offset: 0.0);
    final offset = 10.0 - low * gain;
    return (gain: gain, offset: offset);
  }

  static RgbImageData _applyToneMap(
    RgbImageData source,
    double gain,
    double offset,
  ) {
    if ((gain - 1.0).abs() < 0.001 && offset.abs() < 0.001) return source;
    final rgb = Uint8List(source.rgb.length);
    for (var i = 0; i < rgb.length; i++) {
      rgb[i] = (source.rgb[i] * gain + offset).round().clamp(0, 255);
    }
    return RgbImageData(width: source.width, height: source.height, rgb: rgb);
  }

  /// Crops the guide region supplied by the camera view and resamples it to
  /// the fixed analysis resolution. Older callers that do not pass a region
  /// fall back to a centered square.
  _GuideCrop _cropGuideRegion(RgbSourceImage source, CaptureRegion? region) {
    final size = PipelineContract.analysisSize;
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
    final rgb = source.resampleRegionBilinear(
      left,
      top,
      regionWidth,
      regionHeight,
      size,
    );
    return _GuideCrop(
      image: RgbImageData(width: size, height: size, rgb: rgb),
      left: left,
      top: top,
      regionWidth: regionWidth,
      regionHeight: regionHeight,
    );
  }

  /// Finds the blade axis, head/tip direction, and a tip-anchored square
  /// window. Returns null when the mask is too small to describe a blade.
  _BladeFrame? _findBladeFrame(
    RgbImageData guide,
    Uint8List mask,
    Uint8List geometryMask,
    bool focusSegmented,
  ) {
    final width = guide.width;
    final height = guide.height;

    // Mask pixel list (single scan); the axis and thickness fits below work
    // on this compact list instead of rescanning the whole guide.
    var pixelCount = 0;
    for (var i = 0; i < mask.length; i++) {
      if (mask[i] != 0) pixelCount++;
    }
    void reject(String reason, String detail) {
      if (kKeyDiagnostics) {
        debugPrint('[KeyGeometry] frameReject reason=$reason $detail');
      }
    }

    if (pixelCount < (width * height * 0.015).round()) {
      reject('tiny', 'pixels=$pixelCount');
      return null;
    }
    final pixelX = Int32List(pixelCount);
    final pixelY = Int32List(pixelCount);
    var p = 0;
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        if (mask[row + x] == 0) continue;
        pixelX[p] = x;
        pixelY[p] = y;
        p++;
      }
    }

    // Axis-fitting pixels: the un-filled geometry mask when available (it is
    // the same silhouette in normal mode). Filled hand/keyring blobs cannot
    // outvote the blade there.
    var axisCount = 0;
    for (var i = 0; i < geometryMask.length; i++) {
      if (geometryMask[i] != 0) axisCount++;
    }
    final useAxisMask = axisCount >= 200;
    if (!useAxisMask) axisCount = pixelCount;
    final axisX = Int32List(axisCount);
    final axisY = Int32List(axisCount);
    if (useAxisMask) {
      var q = 0;
      for (var y = 0; y < height; y++) {
        final row = y * width;
        for (var x = 0; x < width; x++) {
          if (geometryMask[row + x] == 0) continue;
          axisX[q] = x;
          axisY[q] = y;
          q++;
        }
      }
    } else {
      axisX.setRange(0, pixelCount, pixelX);
      axisY.setRange(0, pixelCount, pixelY);
    }

    const bins = 160;
    final vOffset = width + height;
    final vCells = 2 * vOffset + 1;

    var cX = 0.0;
    var cY = 0.0;
    var dirX = 1.0;
    var dirY = 0.0;
    var minU = 0.0;
    var maxU = 0.0;
    var spanU = 1.0;

    double quantile(List<double> values, double q) {
      if (values.isEmpty) return 0;
      values.sort();
      final index = ((values.length - 1) * q).round().clamp(
        0,
        values.length - 1,
      );
      return values[index];
    }

    void fitAxis(Int32List xs, Int32List ys, List<int>? keep) {
      var n = 0;
      var sx = 0.0;
      var sy = 0.0;
      if (keep == null) {
        n = xs.length;
        for (var i = 0; i < n; i++) {
          sx += xs[i];
          sy += ys[i];
        }
      } else {
        n = keep.length;
        for (final i in keep) {
          sx += xs[i];
          sy += ys[i];
        }
      }
      if (n < 3) return;
      cX = sx / n;
      cY = sy / n;
      var xx = 0.0;
      var yy = 0.0;
      var xy = 0.0;
      if (keep == null) {
        for (var i = 0; i < n; i++) {
          final dx = xs[i] - cX;
          final dy = ys[i] - cY;
          xx += dx * dx;
          yy += dy * dy;
          xy += dx * dy;
        }
      } else {
        for (final i in keep) {
          final dx = xs[i] - cX;
          final dy = ys[i] - cY;
          xx += dx * dx;
          yy += dy * dy;
          xy += dx * dy;
        }
      }
      final angle = 0.5 * math.atan2(2 * xy, xx - yy);
      dirX = math.cos(angle);
      dirY = math.sin(angle);
    }

    // Per-bin thickness across the axis measured as the longest contiguous
    // run of silhouette pixels (not the raw min..max extent): a detached
    // background line or keyring fragment in the same bin can no longer
    // inflate the blade thickness. Run centres give the blade centreline.
    ({List<double> thickness, List<double> centreV}) profileAxis() {
      final occ = Uint8List(bins * vCells);
      final crossX = -dirY;
      final crossY = dirX;
      minU = double.infinity;
      maxU = double.negativeInfinity;
      for (var i = 0; i < pixelCount; i++) {
        final dx = pixelX[i] - cX;
        final dy = pixelY[i] - cY;
        final u = dx * dirX + dy * dirY;
        if (u < minU) minU = u;
        if (u > maxU) maxU = u;
      }
      spanU = maxU - minU;
      if (!spanU.isFinite || spanU <= 0) spanU = 1;
      for (var i = 0; i < pixelCount; i++) {
        final dx = pixelX[i] - cX;
        final dy = pixelY[i] - cY;
        final u = dx * dirX + dy * dirY;
        final v = dx * crossX + dy * crossY;
        final bin = ((u - minU) / spanU * (bins - 1)).round().clamp(
          0,
          bins - 1,
        );
        final cell = (v.round() + vOffset).clamp(0, vCells - 1);
        occ[bin * vCells + cell] = 1;
      }
      final thickness = List<double>.filled(bins, 0);
      final centre = List<double>.filled(bins, 0);
      for (var b = 0; b < bins; b++) {
        final base = b * vCells;
        var bestLen = 0;
        var bestStart = 0;
        var bestEnd = 0;
        var runStart = -1;
        var runEnd = -1;
        var gap = 0;
        for (var c = 0; c < vCells; c++) {
          if (occ[base + c] != 0) {
            if (runStart < 0) runStart = c;
            runEnd = c;
            gap = 0;
          } else if (runStart >= 0) {
            gap++;
            if (gap > 2) {
              final len = runEnd - runStart + 1;
              if (len > bestLen) {
                bestLen = len;
                bestStart = runStart;
                bestEnd = runEnd;
              }
              runStart = -1;
              gap = 0;
            }
          }
        }
        if (runStart >= 0) {
          final len = runEnd - runStart + 1;
          if (len > bestLen) {
            bestLen = len;
            bestStart = runStart;
            bestEnd = runEnd;
          }
        }
        if (bestLen > 0) {
          thickness[b] = bestLen.toDouble();
          centre[b] = (bestStart + bestEnd) / 2.0 - vOffset;
        }
      }
      return (thickness: thickness, centreV: centre);
    }

    int binOfPixel(int i) {
      final dx = pixelX[i] - cX;
      final dy = pixelY[i] - cY;
      final u = dx * dirX + dy * dirY;
      return ((u - minU) / spanU * (bins - 1)).round().clamp(0, bins - 1);
    }

    // Initial axis: on a focus-built mask the crosshair sits on the blade,
    // so fit the axis locally around the guide centre. A hand, wrist or
    // keyring in focus beside the head would otherwise tilt the outline PCA
    // by 15-20 degrees (distorting the axis line and the rectified edges).
    if (focusSegmented) {
      final centreX = width / 2.0;
      final centreY = height / 2.0;
      final radius = width * 0.27;
      final radiusSq = radius * radius;
      final localPixels = <int>[];
      for (var i = 0; i < pixelCount; i++) {
        final dx = pixelX[i] - centreX;
        final dy = pixelY[i] - centreY;
        if (dx * dx + dy * dy <= radiusSq) localPixels.add(i);
      }
      if (localPixels.length >= math.max(200, (pixelCount * 0.12).round())) {
        fitAxis(pixelX, pixelY, localPixels);
      } else {
        fitAxis(axisX, axisY, null);
      }
    } else {
      fitAxis(axisX, axisY, null);
    }
    var prof = profileAxis();
    var positive = <double>[];
    for (final value in prof.thickness) {
      if (value > 0) positive.add(value);
    }
    if (positive.length < 4) {
      reject('noProfile', 'bins=${positive.length}');
      return null;
    }

    // On a colour-built mask (crisp patterned backgrounds, synthetic keys)
    // drop thin stray outline bins from the axis fit. Focus-built masks were
    // fitted locally around the crosshair already, which is immune to the
    // thick hand/bow or detached bow lobes; refitting them on width-selected
    // solid pixels would pull the axis towards an asymmetric bow lobe.
    if (!focusSegmented) {
      final shaftGuess = math.max(4.0, quantile(positive, 0.25));
      final minKeepThickness = math.max(2.5, shaftGuess * 0.35);
      final trimmed = Uint8List(bins);
      for (var b = 0; b < bins; b++) {
        if (prof.thickness[b] >= minKeepThickness) trimmed[b] = 1;
      }
      final keep = <int>[];
      for (var i = 0; i < axisCount; i++) {
        final dx = axisX[i] - cX;
        final dy = axisY[i] - cY;
        final u = dx * dirX + dy * dirY;
        final bin = ((u - minU) / spanU * (bins - 1)).round().clamp(
          0,
          bins - 1,
        );
        if (trimmed[bin] != 0) keep.add(i);
      }
      if (keep.length >= math.max(200, (axisCount * 0.5).round())) {
        fitAxis(axisX, axisY, keep);
        prof = profileAxis();
        positive = <double>[];
        for (final value in prof.thickness) {
          if (value > 0) positive.add(value);
        }
        if (positive.length < 4) {
          reject('noProfile', 'bins=${positive.length}');
          return null;
        }
      }
    }
    final thickness = prof.thickness;
    final runCentreV = prof.centreV;
    positive = <double>[];
    for (final value in thickness) {
      if (value > 0) positive.add(value);
    }
    if (positive.length < 4) {
      reject('noProfile', 'bins=${positive.length}');
      return null;
    }
    var shaftExtent = math.max(4.0, quantile(positive, 0.25));
    var minCredible = math.max(2.5, shaftExtent * 0.32);

    // Head/tip direction: the bow (thickest region) marks the head; the tip
    // is the end farther along the axis from it.
    var maxThickness = 0.0;
    for (final value in thickness) {
      if (value > maxThickness) maxThickness = value;
    }
    if (maxThickness <= 0) {
      reject('noThickness', '');
      return null;
    }
    var thickWeight = 0.0;
    var thickWeightedBin = 0.0;
    for (var b = 0; b < bins; b++) {
      final value = thickness[b];
      if (value < maxThickness * 0.94) continue;
      thickWeight += value;
      thickWeightedBin += value * b;
    }
    final thickBin = (thickWeightedBin / math.max(1e-6, thickWeight)).round();

    int walkFrom(int start, int step, double threshold) {
      var last = start;
      var gap = 0;
      var b = start;
      while (b >= 0 && b < bins) {
        if (thickness[b] >= threshold) {
          last = b;
          gap = 0;
        } else {
          gap++;
          if (gap > 2) break;
        }
        b += step;
      }
      return last;
    }

    var firstCredible = walkFrom(thickBin, -1, minCredible);
    var lastCredible = walkFrom(thickBin, 1, minCredible);
    if (lastCredible - firstCredible < 3) {
      reject('shortCredible', 'first=$firstCredible last=$lastCredible');
      return null;
    }
    positive = <double>[];
    for (var b = firstCredible; b <= lastCredible; b++) {
      if (thickness[b] >= minCredible) positive.add(thickness[b]);
    }
    shaftExtent = math.max(4.0, quantile(positive, 0.25));
    minCredible = math.max(2.5, shaftExtent * 0.32);
    firstCredible = walkFrom(thickBin, -1, minCredible);
    lastCredible = walkFrom(thickBin, 1, minCredible);
    if (lastCredible - firstCredible < 3) {
      reject('shortCredible', 'first=$firstCredible last=$lastCredible');
      return null;
    }

    final spanBins = (lastCredible - firstCredible).toDouble();
    final fromFirst = thickBin - firstCredible;
    final fromLast = lastCredible - thickBin;
    double directionSign;
    if (spanBins > 0 && (fromFirst - fromLast).abs() > spanBins * 0.08) {
      directionSign = fromFirst < fromLast ? 1.0 : -1.0;
    } else {
      final quarter = math.max(1, (spanBins * 0.25).round());
      double endMean(int start, int end) {
        var sum = 0.0;
        var n = 0;
        for (var b = start; b <= end && b < bins; b++) {
          if (thickness[b] < minCredible) continue;
          sum += thickness[b];
          n++;
        }
        return n == 0 ? 0 : sum / n;
      }

      final leftMean = endMean(firstCredible, firstCredible + quarter - 1);
      final rightMean = endMean(lastCredible - quarter + 1, lastCredible);
      directionSign = leftMean >= rightMean ? 1.0 : -1.0;
    }
    final tipDirX = dirX * directionSign;
    final tipDirY = dirY * directionSign;
    final phaseX = -tipDirY;
    final phaseY = tipDirX;
    final tipBin = directionSign > 0 ? lastCredible : firstCredible;
    final headBin = directionSign > 0 ? firstCredible : lastCredible;

    // Tip reference: outermost silhouette pixel along the tip axis among the
    // credible key bins (thin stray branches beyond the tip are ignored).
    var tipS = double.negativeInfinity;
    var headS = double.infinity;
    var tipX = double.nan;
    var tipY = double.nan;
    for (var i = 0; i < pixelCount; i++) {
      final b = binOfPixel(i);
      if (b < firstCredible || b > lastCredible) continue;
      final dx = pixelX[i] - cX;
      final dy = pixelY[i] - cY;
      final s = dx * tipDirX + dy * tipDirY;
      if (s > tipS) {
        tipS = s;
        tipX = pixelX[i].toDouble();
        tipY = pixelY[i].toDouble();
      }
      if (s < headS) headS = s;
    }
    if (!tipS.isFinite || !headS.isFinite) {
      reject('noTip', '');
      return null;
    }
    final keyLength = tipS - headS;

    double binS(int b) {
      final u = minU + b / (bins - 1) * spanU;
      return u * directionSign;
    }

    // Blade shaft thickness: lower quartile of the credible bins in the
    // tip-side 60 % of the key, which lies on the blade even when a wide
    // bow or the hand holding it occupies the head end.
    positive = <double>[];
    final tipSideSpan = ((lastCredible - firstCredible) * 0.40).round();
    final tipHalfStart = directionSign > 0
        ? math.max(firstCredible, lastCredible - tipSideSpan)
        : firstCredible;
    final tipHalfEnd = directionSign > 0
        ? lastCredible
        : math.min(lastCredible, firstCredible + tipSideSpan);
    for (var b = tipHalfStart; b <= tipHalfEnd; b++) {
      if (thickness[b] >= minCredible) positive.add(thickness[b]);
    }
    final bladeThickness = positive.isEmpty
        ? shaftExtent
        : math.max(4.0, quantile(positive, 0.25));
    shaftExtent = bladeThickness;
    const double minBladeThickness = 12.0;
    if (bladeThickness < minBladeThickness) {
      reject('thinBlade', 'shaft=${bladeThickness.toStringAsFixed(1)}');
      return null;
    }

    // Blade end (shoulder): first sustained widening from the shaft into the
    // bow/head when walking from the tip. If the head is hidden or narrow the
    // key end itself bounds the scan.
    final widenThreshold = bladeThickness * 1.45;
    final widenRunRequired = math.max(4, (bins * 0.07).round());
    var shoulderBin = headBin;
    var widenRun = 0;
    var widenStart = -1;
    final towardHead = directionSign > 0 ? -1 : 1;
    var b = tipBin;
    while (true) {
      if (thickness[b] > widenThreshold) {
        if (widenRun == 0) widenStart = b;
        widenRun++;
      } else if (widenRun > 0) {
        // Keep the widened run nearest the head (the bow/shoulder): a tooth
        // is a short bump, while the head is a sustained wide end region.
        if (widenRun >= widenRunRequired) shoulderBin = widenStart;
        widenRun = 0;
      }
      if (b == headBin) break;
      b += towardHead;
    }
    if (widenRun >= widenRunRequired) shoulderBin = widenStart;
    final shoulderS = shoulderBin == headBin ? headS : binS(shoulderBin);
    final bladeLength = tipS - shoulderS;

    // Minimum and maximum scan distances: reject tiny/stub fragments, and
    // keep the tip-anchored scan length proportional to the measured blade
    // shaft thickness. Using the shaft (not the shoulder position) keeps the
    // window stable when a finger or the wide bow hides the blade end, and
    // bounds the scan so a tiny mask can never become a full-size descriptor.
    final minBladeLength = math.max(60.0, bladeThickness * 2.0);
    if (bladeLength < minBladeLength) {
      reject(
        'shortBlade',
        'blade=${bladeLength.toStringAsFixed(1)} min=${minBladeLength.toStringAsFixed(1)} shaft=${bladeThickness.toStringAsFixed(1)} shoulder=$shoulderBin head=$headBin tip=$tipBin first=$firstCredible last=$lastCredible thick=$thickBin maxTh=$maxThickness minCred=${minCredible.toStringAsFixed(1)} dir=$directionSign',
      );
      return null;
    }
    final inset = segmenter.insetFraction;
    final bx0 = (width * inset).round().clamp(0, width - 1).toDouble();
    final by0 = (height * inset).round().clamp(0, height - 1).toDouble();
    final bx1 = (width * (1 - inset)).round().clamp(0, width - 1).toDouble();
    final by1 = (height * (1 - inset)).round().clamp(0, height - 1).toDouble();
    const scanShaftRatio = 4.2;
    final maxWindow = bladeThickness * 8.5;
    // Length available inside the guide for the window start along the axis
    // line through the centroid, so a key held low in the guide clamps the
    // window instead of failing as clipped when the head crosses the border.
    const edgeMargin = 3.0;
    var minStartS = double.negativeInfinity;
    if (tipDirX > 1e-6) {
      minStartS = math.max(minStartS, (bx0 + edgeMargin - cX) / tipDirX);
    } else if (tipDirX < -1e-6) {
      minStartS = math.max(minStartS, (bx1 - edgeMargin - cX) / tipDirX);
    }
    if (tipDirY > 1e-6) {
      minStartS = math.max(minStartS, (by0 + edgeMargin - cY) / tipDirY);
    } else if (tipDirY < -1e-6) {
      minStartS = math.max(minStartS, (by1 - edgeMargin - cY) / tipDirY);
    }
    var availableLength = minStartS.isFinite ? tipS - minStartS : keyLength;
    if (!availableLength.isFinite || availableLength < 0) {
      availableLength = 0;
    }
    var windowLength = math.min(keyLength, bladeThickness * scanShaftRatio);
    windowLength = math.min(windowLength, maxWindow);
    // Do not run far past the detected blade end into the bow/shoulder: the
    // shaft-proportional length stays stable for flat or occluded heads, and
    // this cap only trims clearly excessive overrun into the head.
    windowLength = math.min(windowLength, bladeLength + bladeThickness * 0.35);
    windowLength = math.min(windowLength, availableLength);
    const minWindowLength = 60.0;
    if (windowLength < minWindowLength) {
      reject(
        'tinyWindow',
        'window=${windowLength.toStringAsFixed(1)} shaft=${bladeThickness.toStringAsFixed(1)} avail=${availableLength.toStringAsFixed(1)}',
      );
      return null;
    }
    final startS = tipS - windowLength;
    final centerS = tipS - windowLength / 2.0;

    // Blade centre across the axis: median of the run centres over the
    // scanned window, robust to detached branches sharing a bin.
    final centres = <double>[];
    final halfBin = spanU / (bins - 1) / 2.0;
    for (var bin = firstCredible; bin <= lastCredible; bin++) {
      if (thickness[bin] < minCredible) continue;
      final s = binS(bin);
      if (s < startS + halfBin || s > tipS - halfBin) continue;
      centres.add(runCentreV[bin] * directionSign);
    }
    if (centres.isEmpty) {
      reject('noCentre', '');
      return null;
    }
    centres.sort();
    final centerV = centres[centres.length ~/ 2];

    // Clipping: only the blade tip and the scanned window start matter, so a
    // hand or keyring crossing the guide near the head stays acceptable.
    const boundaryMargin = 2.0;
    final tipNearBoundary =
        tipX <= bx0 + boundaryMargin ||
        tipY <= by0 + boundaryMargin ||
        tipX >= bx1 - boundaryMargin ||
        tipY >= by1 - boundaryMargin;
    final startX = cX + startS * tipDirX;
    final startY = cY + startS * tipDirY;
    final windowClipped =
        startX <= bx0 + boundaryMargin ||
        startY <= by0 + boundaryMargin ||
        startX >= bx1 - boundaryMargin ||
        startY >= by1 - boundaryMargin;
    if (kKeyDiagnostics) {
      debugPrint(
        '[KeyGeometry] bladeSpan tip=(${tipX.toStringAsFixed(1)},${tipY.toStringAsFixed(1)}) '
        'blade=${bladeLength.toStringAsFixed(1)} window=${windowLength.toStringAsFixed(1)} '
        'key=${keyLength.toStringAsFixed(1)} shaft=${bladeThickness.toStringAsFixed(1)} '
        'bins=$firstCredible..$lastCredible tipBin=$tipBin headBin=$headBin '
        'shoulderBin=$shoulderBin thickBin=$thickBin',
      );
    }
    if (kKeyDiagnostics && (tipNearBoundary || windowClipped)) {
      debugPrint(
        '[KeyGeometry] clippedCheck tipNear=$tipNearBoundary '
        'windowClipped=$windowClipped tip=(${tipX.toStringAsFixed(1)},'
        '${tipY.toStringAsFixed(1)}) start=(${startX.toStringAsFixed(1)},'
        '${startY.toStringAsFixed(1)}) bounds=($bx0,$by0)-($bx1,$by1) '
        'windowLength=${windowLength.toStringAsFixed(1)} '
        'bladeLength=${bladeLength.toStringAsFixed(1)} '
        'keyLength=${keyLength.toStringAsFixed(1)} '
        'shaft=${bladeThickness.toStringAsFixed(1)}',
      );
    }

    final baseWindowSize = math.max(16.0, windowLength / 0.94);
    final extendedLength = math.min(
      keyLength,
      math.max(windowLength, bladeThickness * 12.0),
    );
    final extendedCenterS = tipS - extendedLength / 2.0;
    final pivotX = cX + centerS * tipDirX + centerV * phaseX;
    final pivotY = cY + centerS * tipDirY + centerV * phaseY;
    var frameTipDirX = tipDirX;
    var frameTipDirY = tipDirY;
    var framePhaseX = phaseX;
    var framePhaseY = phaseY;
    var frameCenterX = pivotX;
    var frameCenterY = pivotY;
    final extendedFrameCenterX =
        cX + extendedCenterS * tipDirX + centerV * phaseX;
    final extendedFrameCenterY =
        cY + extendedCenterS * tipDirY + centerV * phaseY;

    // Follow the central groove/ridge of the blade when it is visible: it is
    // a more stable axis reference than the silhouette alone (teeth notches
    // and hand/background residue bias the PCA axis slightly).
    final sampleTs = <double>[];
    const midlineSamples = 28;
    for (var i = 0; i < midlineSamples; i++) {
      final fraction = 0.08 + 0.80 * i / (midlineSamples - 1);
      sampleTs.add(tipS - fraction * windowLength - centerS);
    }
    final midline = _refineBladeMidline(
      guide,
      mask,
      pivotX,
      pivotY,
      tipDirX,
      tipDirY,
      phaseX,
      phaseY,
      bladeThickness,
      sampleTs,
    );
    if (midline != null) {
      final cosA = math.cos(midline.angleDelta);
      final sinA = math.sin(midline.angleDelta);
      final rotatedTipX = tipDirX * cosA - tipDirY * sinA;
      final rotatedTipY = tipDirX * sinA + tipDirY * cosA;
      final rotatedPhaseX = phaseX * cosA - phaseY * sinA;
      final rotatedPhaseY = phaseX * sinA + phaseY * cosA;
      frameTipDirX = rotatedTipX;
      frameTipDirY = rotatedTipY;
      framePhaseX = rotatedPhaseX;
      framePhaseY = rotatedPhaseY;
      frameCenterX = pivotX + midline.offset * rotatedPhaseX;
      frameCenterY = pivotY + midline.offset * rotatedPhaseY;
      final ex = extendedFrameCenterX - pivotX;
      final ey = extendedFrameCenterY - pivotY;
      final rotatedExtendedX = frameCenterX + ex * cosA - ey * sinA;
      final rotatedExtendedY = frameCenterY + ex * sinA + ey * cosA;
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeyGeometry] midline deltaDeg='
          '${(midline.angleDelta * 180 / math.pi).toStringAsFixed(1)} '
          'offset=${midline.offset.toStringAsFixed(1)} '
          'ridge=${midline.ridge.toStringAsFixed(1)}',
        );
      }
      return _BladeFrame(
        centerX: frameCenterX,
        centerY: frameCenterY,
        tipDirX: frameTipDirX,
        tipDirY: frameTipDirY,
        phaseX: framePhaseX,
        phaseY: framePhaseY,
        windowSize: baseWindowSize,
        clipped: tipNearBoundary || windowClipped,
        shearSlope: 0,
        shearIntercept: _geometryGridSize / 2.0,
        spineSide: KeySpineSide.none,
        extendedCenterX: rotatedExtendedX,
        extendedCenterY: rotatedExtendedY,
        extendedWindowSize: math.max(16.0, extendedLength / 0.94),
      );
    }
    return _BladeFrame(
      centerX: frameCenterX,
      centerY: frameCenterY,
      tipDirX: frameTipDirX,
      tipDirY: frameTipDirY,
      phaseX: framePhaseX,
      phaseY: framePhaseY,
      windowSize: baseWindowSize,
      clipped: tipNearBoundary || windowClipped,
      shearSlope: 0,
      shearIntercept: _geometryGridSize / 2.0,
      spineSide: KeySpineSide.none,
      extendedCenterX: extendedFrameCenterX,
      extendedCenterY: extendedFrameCenterY,
      extendedWindowSize: math.max(16.0, extendedLength / 0.94),
    );
  }

  /// Searches for the blade's longitudinal centre groove/ridge and returns a
  /// small rotation and perpendicular offset for the blade frame.
  ///
  /// The ridge is scored by contrast against two parallel flanks; a weak
  /// regularisation towards the current axis avoids latching onto bevels or
  /// random texture when no clear midline exists (flat synthetic keys return
  /// null and keep the silhouette-derived frame).
  static ({double angleDelta, double offset, double ridge})?
  _refineBladeMidline(
    RgbImageData guide,
    Uint8List mask,
    double pivotX,
    double pivotY,
    double tipDirX,
    double tipDirY,
    double phaseX,
    double phaseY,
    double shaftExtent,
    List<double> sampleTs,
  ) {
    if (sampleTs.length < 6 || shaftExtent <= 0) return null;
    final width = guide.width;
    final height = guide.height;
    final rgb = guide.rgb;
    final luma = Float32List(width * height);
    for (var i = 0; i < luma.length; i++) {
      final j = i * 3;
      luma[i] = 0.299 * rgb[j] + 0.587 * rgb[j + 1] + 0.114 * rgb[j + 2];
    }
    double lumaAt(double x, double y) {
      if (x < 0 || y < 0 || x > width - 1.001 || y > height - 1.001) {
        return -1;
      }
      final x0 = x.floor();
      final y0 = y.floor();
      final x1 = math.min(x0 + 1, width - 1);
      final y1 = math.min(y0 + 1, height - 1);
      final fx = x - x0;
      final fy = y - y0;
      final i00 = y0 * width + x0;
      final i10 = y0 * width + x1;
      final i01 = y1 * width + x0;
      final i11 = y1 * width + x1;
      final top = luma[i00] + (luma[i10] - luma[i00]) * fx;
      final bottom = luma[i01] + (luma[i11] - luma[i01]) * fx;
      return top + (bottom - top) * fy;
    }

    bool insideMask(double x, double y) {
      final ix = x.round();
      final iy = y.round();
      if (ix < 0 || iy < 0 || ix >= width || iy >= height) return false;
      return mask[iy * width + ix] != 0;
    }

    final flank = (shaftExtent * 0.20).clamp(7.0, 18.0).toDouble();
    final deltaLimit = 10.0 * math.pi / 180.0;
    final offsetLimit = 0.24 * shaftExtent;
    ({double score, double ridge}) evaluate(double delta, double offset) {
      final cosD = math.cos(delta);
      final sinD = math.sin(delta);
      final dirX = tipDirX * cosD - tipDirY * sinD;
      final dirY = tipDirX * sinD + tipDirY * cosD;
      final phX = phaseX * cosD - phaseY * sinD;
      final phY = phaseX * sinD + phaseY * cosD;
      final cx = pivotX + offset * phX;
      final cy = pivotY + offset * phY;
      var sum = 0.0;
      var used = 0;
      for (final t in sampleTs) {
        final x = cx + t * dirX;
        final y = cy + t * dirY;
        if (!insideMask(x, y)) continue;
        final center = lumaAt(x, y);
        final leftX = x - flank * phX;
        final leftY = y - flank * phY;
        final rightX = x + flank * phX;
        final rightY = y + flank * phY;
        // Both flanks must lie on the key itself; otherwise a candidate line
        // close to a silhouette edge would score high from the background
        // contrast even when the key has no central groove (flat synthetic
        // keys, bevelled sides, etc.).
        if (!insideMask(leftX, leftY) || !insideMask(rightX, rightY)) {
          continue;
        }
        final left = lumaAt(leftX, leftY);
        final right = lumaAt(rightX, rightY);
        if (center < 0 || left < 0 || right < 0) continue;
        sum += (center - 0.5 * (left + right)).abs();
        used++;
      }
      if (used < (sampleTs.length * 0.5).ceil()) {
        return (score: -1e9, ridge: 0);
      }
      final ridge = sum / used;
      final normDelta = delta / deltaLimit;
      final normOffset = offset / offsetLimit;
      final penalty =
          6.0 * (0.5 * normDelta * normDelta + 0.5 * normOffset * normOffset);
      return (score: ridge - penalty, ridge: ridge);
    }

    var bestDelta = 0.0;
    var bestOffset = 0.0;
    var bestScore = -1e9;
    var bestRidge = 0.0;
    for (var ai = 0; ai <= 10; ai++) {
      final delta = (-10.0 + ai * 2.0) * math.pi / 180.0;
      for (var oi = -4; oi <= 4; oi++) {
        final offset = oi * 0.06 * shaftExtent;
        final result = evaluate(delta, offset);
        if (result.score > bestScore) {
          bestScore = result.score;
          bestDelta = delta;
          bestOffset = offset;
          bestRidge = result.ridge;
        }
      }
    }
    final coarseDelta = bestDelta;
    final coarseOffset = bestOffset;
    for (var ai = -4; ai <= 4; ai++) {
      final delta = coarseDelta + ai * 0.5 * math.pi / 180.0;
      if (delta.abs() > deltaLimit + 0.5 * math.pi / 180.0) continue;
      for (var oi = -3; oi <= 3; oi++) {
        final offset = coarseOffset + oi * 0.02 * shaftExtent;
        if (offset.abs() > offsetLimit + 0.02 * shaftExtent) continue;
        final result = evaluate(delta, offset);
        if (result.score > bestScore) {
          bestScore = result.score;
          bestDelta = delta;
          bestOffset = offset;
          bestRidge = result.ridge;
        }
      }
    }
    if (bestRidge < 10.0 || bestScore <= 0) {
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeyGeometry] midlineSkip ridge=${bestRidge.toStringAsFixed(1)} '
          'score=${bestScore.toStringAsFixed(1)} '
          'deltaDeg=${(bestDelta * 180 / math.pi).toStringAsFixed(1)} '
          'offset=${bestOffset.toStringAsFixed(1)} samples=${sampleTs.length}',
        );
      }
      return null;
    }
    return (angleDelta: bestDelta, offset: bestOffset, ridge: bestRidge);
  }

  /// Samples a small rectified mask grid and checks which silhouette side is
  /// straighter. The straighter side becomes the spine reference used to
  /// shear the final blade window and level the teeth profile.
  _SpineAnalysis _analyzeSpine(
    Uint8List mask,
    int width,
    int height,
    _BladeFrame frame,
  ) {
    const size = _geometryGridSize;
    final topXs = <double>[];
    final topYs = <double>[];
    final bottomXs = <double>[];
    final bottomYs = <double>[];
    for (var ox = 0; ox < size; ox++) {
      final x = ox + 0.5;
      double? top;
      double? bottom;
      for (var oy = 0; oy < size; oy++) {
        final y = oy + 0.5;
        final t = (x / size - 0.5) * frame.windowSize;
        final v = (y / size - 0.5) * frame.windowSize;
        final gx = frame.centerX + t * frame.tipDirX + v * frame.phaseX;
        final gy = frame.centerY + t * frame.tipDirY + v * frame.phaseY;
        if (_maskCoverage(mask, width, height, gx, gy) >= 0.5) {
          top ??= y;
          bottom = y;
        }
      }
      if (top != null && bottom != null && bottom > top) {
        topXs.add(x);
        topYs.add(top);
        bottomXs.add(x);
        bottomYs.add(bottom);
      }
    }
    if (topXs.length < 12) {
      return _SpineAnalysis.fallback();
    }
    // Fit only the middle of the blade. The head/shoulder and rounded tip
    // deform both edges and were the main reason spine selection flipped
    // between captures.
    final firstX = topXs.first;
    final lastX = topXs.last;
    final spanX = math.max(1.0, lastX - firstX);
    final fitTopXs = <double>[];
    final fitTopYs = <double>[];
    final fitBottomXs = <double>[];
    final fitBottomYs = <double>[];
    for (var i = 0; i < topXs.length; i++) {
      final fraction = (topXs[i] - firstX) / spanX;
      if (fraction < 0.18 || fraction > 0.94) continue;
      fitTopXs.add(topXs[i]);
      fitTopYs.add(topYs[i]);
      fitBottomXs.add(bottomXs[i]);
      fitBottomYs.add(bottomYs[i]);
    }
    if (fitTopXs.length < 10) {
      fitTopXs
        ..clear()
        ..addAll(topXs);
      fitTopYs
        ..clear()
        ..addAll(topYs);
      fitBottomXs
        ..clear()
        ..addAll(bottomXs);
      fitBottomYs
        ..clear()
        ..addAll(bottomYs);
    }
    final topFit = fitRobustLine(fitTopXs, fitTopYs, tolerance: 3.2);
    final bottomFit = fitRobustLine(fitBottomXs, fitBottomYs, tolerance: 3.2);
    final topWins = topFit.score >= bottomFit.score;
    final best = topWins ? topFit : bottomFit;
    // Require a clearly straight side before using spine-based geometry.
    // Ambiguous or toothed edges stay on the stable rough-frame fallback
    // instead of switching geometry between captures of the same key. The
    // descriptor format itself is identical in both modes.
    final confident =
        best.score >= 0.60 &&
        best.inlierFraction >= 0.62 &&
        best.longestRunFraction >= 0.50 &&
        best.inlierCount >= 4 &&
        best.slope.isFinite &&
        best.slope.abs() <= 0.12;
    if (kKeyDiagnostics) {
      debugPrint(
        '[KeyGeometry] spineDiag topScore=${topFit.score.toStringAsFixed(3)} '
        'topInlier=${topFit.inlierFraction.toStringAsFixed(2)} '
        'topRun=${topFit.longestRunFraction.toStringAsFixed(2)} '
        'topSlope=${topFit.slope.toStringAsFixed(4)} '
        'bottomScore=${bottomFit.score.toStringAsFixed(3)} '
        'bottomInlier=${bottomFit.inlierFraction.toStringAsFixed(2)} '
        'bottomRun=${bottomFit.longestRunFraction.toStringAsFixed(2)} '
        'bottomSlope=${bottomFit.slope.toStringAsFixed(4)} '
        'chosen=${topWins ? 'top' : 'bottom'} confident=$confident',
      );
    }
    if (!confident) {
      return _SpineAnalysis.fallback(
        score: best.score,
        inlier: best.inlierFraction,
        rms: best.rmsResidual,
      );
    }
    return _SpineAnalysis(
      fit: best,
      side: topWins ? KeySpineSide.top : KeySpineSide.bottom,
      fallback: false,
      teethFit: topWins ? bottomFit : topFit,
    );
  }

  /// Rectifies the blade window from the original-resolution image.
  ///
  /// The guide mask confines sampling to the already-selected key component.
  /// Four subpixel samples per output pixel then re-evaluate the foreground
  /// colour rule on the source image, producing an antialiased silhouette at
  /// the higher blade resolution instead of a staircase from the guide mask.
  ProcessedKeyImage? _cropBlade(
    RgbSourceImage source,
    _GuideCrop crop,
    SegmentationSuccess segmentation,
    _BladeFrame frame,
    Homography? outputToRough,
    double toneGain,
    double toneOffset,
  ) {
    final outputSize = PipelineContract.bladeInputSize;
    final background = PipelineContract.maskedBackgroundRgb;
    final guide = crop.image;
    final guideMask = segmentation.mask;
    final backgroundModel = segmentation.background;
    final rgb = Uint8List(outputSize * outputSize * 3);
    final outputMask = Uint8List(outputSize * outputSize);
    final luma = Float64List(outputSize * outputSize);
    final half = frame.windowSize / 2.0;
    if (half <= 0) return null;

    const subpixelOffsets = <double>[-0.25, 0.25];
    const samplesPerPixel = 4;
    final guideStep = frame.windowSize / outputSize;
    final roughSize = _geometryGridSize.toDouble();
    final roughScale = roughSize / outputSize;
    ({double gx, double gy}) outputToGuide(double outX, double outY) {
      final xOutput = outX * roughScale;
      final yOutput = outY * roughScale;
      double xRough;
      double yRough;
      if (outputToRough != null) {
        final projected = outputToRough.transform(Point2D(xOutput, yOutput));
        xRough = projected.x;
        yRough = projected.y;
      } else {
        xRough = xOutput;
        // Shear that puts the fitted spine on the centre row. With no spine
        // (slope 0, intercept size/2) this is the identity.
        yRough =
            yOutput +
            frame.shearSlope * xRough +
            frame.shearIntercept -
            roughSize / 2.0;
      }
      final t = (xRough / roughSize - 0.5) * frame.windowSize;
      final v = (yRough / roughSize - 0.5) * frame.windowSize;
      return (
        gx: frame.centerX + t * frame.tipDirX + v * frame.phaseX,
        gy: frame.centerY + t * frame.tipDirY + v * frame.phaseY,
      );
    }

    for (var oy = 0; oy < outputSize; oy++) {
      for (var ox = 0; ox < outputSize; ox++) {
        final center = outputToGuide(ox + 0.5, oy + 0.5);
        final gx = center.gx;
        final gy = center.gy;
        final centerCoverage = _maskCoverage(
          guideMask,
          guide.width,
          guide.height,
          gx,
          gy,
        );
        final north = _maskCoverage(
          guideMask,
          guide.width,
          guide.height,
          gx,
          gy - guideStep * 0.75,
        );
        final south = _maskCoverage(
          guideMask,
          guide.width,
          guide.height,
          gx,
          gy + guideStep * 0.75,
        );
        final west = _maskCoverage(
          guideMask,
          guide.width,
          guide.height,
          gx - guideStep * 0.75,
          gy,
        );
        final east = _maskCoverage(
          guideMask,
          guide.width,
          guide.height,
          gx + guideStep * 0.75,
          gy,
        );
        final minCoverage = math.min(
          centerCoverage,
          math.min(math.min(north, south), math.min(west, east)),
        );
        final maxCoverage = math.max(
          centerCoverage,
          math.max(math.max(north, south), math.max(west, east)),
        );
        if (maxCoverage <= 0.001) continue;

        final outIndex = oy * outputSize + ox;
        if (segmentation.focusSegmented) {
          // The focus mask is the authoritative silhouette: supersample its
          // antialiased coverage instead of re-testing colours, which used to
          // bite dark metal chunks out of the blade edge where the metal
          // happened to match a background colour cluster.
          var coverageSum = 0.0;
          var lumaSum = 0.0;
          var weightSum = 0.0;
          for (final dy in subpixelOffsets) {
            for (final dx in subpixelOffsets) {
              final samplePoint = outputToGuide(ox + 0.5 + dx, oy + 0.5 + dy);
              final cov = _maskCoverage(
                guideMask,
                guide.width,
                guide.height,
                samplePoint.gx,
                samplePoint.gy,
              );
              if (cov <= 0) continue;
              coverageSum += cov;
              if (cov < 0.2) continue;
              final sx = crop.sourceX(samplePoint.gx);
              final sy = crop.sourceY(samplePoint.gy);
              final packed = source.sampleBilinearPacked(sx, sy);
              final r = (packed >> 16) & 0xFF;
              final g = (packed >> 8) & 0xFF;
              final b = packed & 0xFF;
              lumaSum += (0.299 * r + 0.587 * g + 0.114 * b) * cov;
              weightSum += cov;
            }
          }
          if (coverageSum <= 0) continue;
          outputMask[outIndex] = (coverageSum * 255 / samplesPerPixel)
              .round()
              .clamp(1, 255);
          luma[outIndex] = weightSum > 0
              ? lumaSum / weightSum
              : background[0].toDouble();
          continue;
        }
        if (minCoverage >= 0.999) {
          // Clearly inside the selected key: one source sample is enough.
          final sx = crop.sourceX(gx);
          final sy = crop.sourceY(gy);
          final packed = source.sampleBilinearPacked(sx, sy);
          final r = (packed >> 16) & 0xFF;
          final g = (packed >> 8) & 0xFF;
          final b = packed & 0xFF;
          outputMask[outIndex] = 255;
          luma[outIndex] = 0.299 * r + 0.587 * g + 0.114 * b;
          continue;
        }

        // Boundary band: supersample the silhouette against the source image
        // and the shadow-aware background rule.
        var foregroundSamples = 0;
        var lumaSum = 0.0;
        for (final dy in subpixelOffsets) {
          for (final dx in subpixelOffsets) {
            final samplePoint = outputToGuide(ox + 0.5 + dx, oy + 0.5 + dy);
            final sgx = samplePoint.gx;
            final sgy = samplePoint.gy;
            if (_maskCoverage(guideMask, guide.width, guide.height, sgx, sgy) <
                0.2) {
              continue;
            }
            final sx = crop.sourceX(sgx);
            final sy = crop.sourceY(sgy);
            final packed = source.sampleBilinearPacked(sx, sy);
            final r = (packed >> 16) & 0xFF;
            final g = (packed >> 8) & 0xFF;
            final b = packed & 0xFF;
            // Match the auto-levels applied to the guide before segmentation.
            final adjusted = RgbSample(
              (r * toneGain + toneOffset).round().clamp(0, 255),
              (g * toneGain + toneOffset).round().clamp(0, 255),
              (b * toneGain + toneOffset).round().clamp(0, 255),
            );
            if (backgroundModel.isForegroundAt(
                  sgx,
                  sgy,
                  adjusted.r,
                  adjusted.g,
                  adjusted.b,
                ) &&
                _matchesKeyColour(adjusted, segmentation.keyColor)) {
              foregroundSamples++;
              lumaSum += 0.299 * r + 0.587 * g + 0.114 * b;
            }
          }
        }
        if (foregroundSamples == 0) continue;
        outputMask[outIndex] = (foregroundSamples * 255 / samplesPerPixel)
            .round();
        luma[outIndex] = lumaSum / foregroundSamples;
      }
    }

    // Contrast stretch with a small unsharp mask computed on the rectified
    // grid, keeping tooth edges crisp while keeping the neutral background.
    double lumaAt(int x, int y) {
      if (x < 0 || y < 0 || x >= outputSize || y >= outputSize) {
        return background[0].toDouble();
      }
      final index = y * outputSize + x;
      if (outputMask[index] == 0) return background[0].toDouble();
      return luma[index];
    }

    for (var oy = 0; oy < outputSize; oy++) {
      for (var ox = 0; ox < outputSize; ox++) {
        final outIndex = oy * outputSize + ox;
        final outRgbIndex = outIndex * 3;
        if (outputMask[outIndex] == 0) {
          rgb[outRgbIndex] = background[0];
          rgb[outRgbIndex + 1] = background[1];
          rgb[outRgbIndex + 2] = background[2];
          continue;
        }
        final center = luma[outIndex];
        final neighbors =
            (lumaAt(ox - 1, oy) +
                lumaAt(ox + 1, oy) +
                lumaAt(ox, oy - 1) +
                lumaAt(ox, oy + 1)) /
            4.0;
        final sharpened = center + 0.8 * (center - neighbors);
        final contrasted = (sharpened - 128.0) * 1.35 + 128.0;
        final value = contrasted.round().clamp(0, 255);
        rgb[outRgbIndex] = value;
        rgb[outRgbIndex + 1] = value;
        rgb[outRgbIndex + 2] = value;
      }
    }
    return ProcessedKeyImage(
      width: outputSize,
      height: outputSize,
      rgb: rgb,
      mask: outputMask,
      spineSide: frame.spineSide,
    );
  }

  /// Saves the full-resolution captured JPEG (and its guide region) for every
  /// processed shot when diagnostics are enabled, so real captures can be
  /// re-analysed offline at their original resolution.
  static void _dumpDebugOriginal(
    Uint8List jpegBytes,
    CaptureRegion? region,
    PreprocessOutcome outcome,
  ) {
    if (!kKeyDiagnostics) return;
    try {
      final dir = Directory('${Directory.systemTemp.path}/key_library_debug');
      dir.createSync(recursive: true);
      final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
      final label = outcome is PreprocessSuccess
          ? 'ok'
          : 'fail_${(outcome as PreprocessFailure).quality.primaryIssue?.name ?? 'unknown'}';
      final regionTag = region == null
          ? 'noregion'
          : 'r${region.left.toStringAsFixed(4)}_t${region.top.toStringAsFixed(4)}_w${region.width.toStringAsFixed(4)}_h${region.height.toStringAsFixed(4)}';
      File(
        '${dir.path}/${stamp}_orig_${label}_${regionTag}.jpg',
      ).writeAsBytesSync(jpegBytes, flush: false);
      final originals =
          dir
              .listSync()
              .whereType<File>()
              .where((file) => file.uri.pathSegments.last.contains('_orig_'))
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      while (originals.length > 20) {
        try {
          originals.removeAt(0).deleteSync();
        } on Object {
          break;
        }
      }
    } on Object {
      // Debug dumps must never affect capture.
    }
  }

  /// Saves the tone-mapped guide (and the separated mask when available) to
  /// the temporary directory when a shot is rejected, so failed real captures
  /// can be inspected later. Only active with diagnostics enabled.
  static void _dumpFailureDebug(
    RgbImageData guide,
    String label, {
    Uint8List? mask,
  }) {
    if (!kKeyDiagnostics) return;
    try {
      final dir = Directory('${Directory.systemTemp.path}/key_library_debug');
      dir.createSync(recursive: true);
      final stamp = DateTime.now().toUtc().millisecondsSinceEpoch;
      final image = img.Image.fromBytes(
        width: guide.width,
        height: guide.height,
        bytes: Uint8List.fromList(guide.rgb).buffer,
        order: img.ChannelOrder.rgb,
      );
      File(
        '${dir.path}/${stamp}_${label}_guide.jpg',
      ).writeAsBytesSync(img.encodeJpg(image, quality: 85));
      if (mask != null) {
        final overlay = img.Image(width: guide.width, height: guide.height);
        for (var y = 0; y < guide.height; y++) {
          for (var x = 0; x < guide.width; x++) {
            final index = (y * guide.width + x) * 3;
            if (mask[y * guide.width + x] != 0) {
              overlay.setPixelRgb(
                x,
                y,
                guide.rgb[index],
                guide.rgb[index + 1],
                guide.rgb[index + 2],
              );
            } else {
              overlay.setPixelRgb(
                x,
                y,
                (guide.rgb[index] * 0.45).round(),
                (guide.rgb[index + 1] * 0.45).round(),
                (guide.rgb[index + 2] * 0.55).round(),
              );
            }
          }
        }
        File(
          '${dir.path}/${stamp}_${label}_mask.jpg',
        ).writeAsBytesSync(img.encodeJpg(overlay, quality: 85));
      }
      final files =
          dir
              .listSync()
              .whereType<File>()
              .where(
                (file) =>
                    file.path.endsWith('.jpg') &&
                    !file.uri.pathSegments.last.contains('_orig_'),
              )
              .toList()
            ..sort((a, b) => a.path.compareTo(b.path));
      while (files.length > 40) {
        try {
          files.removeAt(0).deleteSync();
        } on Object {
          break;
        }
      }
    } on Object {
      // Debug dumps must never affect capture.
    }
  }

  /// Builds a debug-only two-panel image: the selected/rejected components and
  /// blade window on the left, and the rectified silhouette with detected edge
  /// points on the right. It is kept with scan history and expires with it.
  Uint8List? _buildDiagnosticOverlay(
    _GuideCrop crop,
    SegmentationSuccess segmentation,
    _BladeFrame frame,
    ProcessedKeyImage processed,
  ) {
    try {
      const panel = 384;
      final canvas = img.Image(width: panel * 2, height: panel);
      img.fill(canvas, color: img.ColorRgb8(20, 20, 24));
      final guide = crop.image;
      final guideSize = guide.width;
      final scale = panel / guideSize;

      for (var y = 0; y < panel; y++) {
        final gy = (((y + 0.5) / scale) - 0.5).round().clamp(0, guideSize - 1);
        for (var x = 0; x < panel; x++) {
          final gx = (((x + 0.5) / scale) - 0.5).round().clamp(
            0,
            guideSize - 1,
          );
          final index = (gy * guideSize + gx) * 3;
          if (segmentation.mask[gy * guideSize + gx] != 0) {
            canvas.setPixelRgb(
              x,
              y,
              guide.rgb[index],
              guide.rgb[index + 1],
              guide.rgb[index + 2],
            );
          } else {
            // Tint the separated background so the selected key silhouette
            // stands out in the Detección tab.
            canvas.setPixelRgb(
              x,
              y,
              (guide.rgb[index] * 0.45).round(),
              (guide.rgb[index + 1] * 0.45).round(),
              (guide.rgb[index + 2] * 0.55).round(),
            );
          }
        }
      }

      for (final component in segmentation.components) {
        final color = component.selected
            ? const <int>[40, 220, 110]
            : const <int>[255, 95, 95];
        _drawDiagnosticRect(
          canvas,
          component.bounds.minX * scale,
          component.bounds.minY * scale,
          component.bounds.maxX * scale,
          component.bounds.maxY * scale,
          color,
        );
      }

      ({double x, double y}) panelPoint(double gx, double gy) =>
          (x: gx * scale, y: gy * scale);
      final half = frame.windowSize / 2.0;
      ({double x, double y}) windowCorner(double tSign, double vSign) {
        final gx =
            frame.centerX +
            tSign * half * frame.tipDirX +
            vSign * half * frame.phaseX;
        final gy =
            frame.centerY +
            tSign * half * frame.tipDirY +
            vSign * half * frame.phaseY;
        return panelPoint(gx, gy);
      }

      final topLeft = windowCorner(-1, -1);
      final topRight = windowCorner(1, -1);
      final bottomRight = windowCorner(1, 1);
      final bottomLeft = windowCorner(-1, 1);
      const cyan = [80, 220, 255];
      _drawDiagnosticLine(canvas, topLeft, topRight, cyan);
      _drawDiagnosticLine(canvas, topRight, bottomRight, cyan);
      _drawDiagnosticLine(canvas, bottomRight, bottomLeft, cyan);
      _drawDiagnosticLine(canvas, bottomLeft, topLeft, cyan);

      final axisStart = windowCorner(-1, 0);
      final axisEnd = windowCorner(1, 0);
      _drawDiagnosticLine(canvas, axisStart, axisEnd, const <int>[
        255,
        220,
        60,
      ]);
      final tip = panelPoint(
        frame.centerX + half * frame.tipDirX,
        frame.centerY + half * frame.tipDirY,
      );
      _drawDiagnosticMarker(canvas, tip.x, tip.y, const <int>[255, 70, 70]);

      // Right panel: rectified blade with sampled edge points.
      final rectScaleX = panel / processed.width;
      final rectScaleY = panel / processed.height;
      for (var y = 0; y < processed.height; y++) {
        final oy = (y * rectScaleY).round().clamp(0, panel - 1);
        for (var x = 0; x < processed.width; x++) {
          final ox = (x * rectScaleX).round().clamp(0, panel - 1);
          final index = (y * processed.width + x) * 3;
          canvas.setPixelRgb(
            panel + ox,
            oy,
            processed.rgb[index],
            processed.rgb[index + 1],
            processed.rgb[index + 2],
          );
        }
      }
      if (processed.spineSide != KeySpineSide.none) {
        final spineY = panel / 2.0;
        _drawDiagnosticLine(
          canvas,
          (x: panel.toDouble(), y: spineY),
          (x: (panel * 2 - 1).toDouble(), y: spineY),
          const <int>[60, 230, 110],
        );
      }
      for (var x = 0; x < processed.width; x++) {
        var top = processed.height;
        var bottom = -1;
        for (var y = 0; y < processed.height; y++) {
          if (processed.mask[y * processed.width + x] >= 128) {
            if (y < top) top = y;
            if (y > bottom) bottom = y;
          }
        }
        if (bottom < 0) continue;
        final px = panel + (x * rectScaleX).round();
        _drawDiagnosticMarker(
          canvas,
          px.toDouble(),
          top * rectScaleY,
          const <int>[255, 220, 60],
        );
        _drawDiagnosticMarker(
          canvas,
          px.toDouble(),
          bottom * rectScaleY,
          const <int>[70, 235, 235],
        );
      }
      return Uint8List.fromList(img.encodeJpg(canvas, quality: 70));
    } on Object {
      return null;
    }
  }

  static void _drawDiagnosticLine(
    img.Image canvas,
    ({double x, double y}) a,
    ({double x, double y}) b,
    List<int> color,
  ) {
    final dx = b.x - a.x;
    final dy = b.y - a.y;
    final steps = math.max(dx.abs(), dy.abs()).ceil().clamp(1, 4000);
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = (a.x + dx * t).round();
      final y = (a.y + dy * t).round();
      _drawDiagnosticMarker(canvas, x.toDouble(), y.toDouble(), color);
    }
  }

  static void _drawDiagnosticRect(
    img.Image canvas,
    double left,
    double top,
    double right,
    double bottom,
    List<int> color,
  ) {
    final points = <({double x, double y})>[
      (x: left, y: top),
      (x: right, y: top),
      (x: right, y: bottom),
      (x: left, y: bottom),
    ];
    for (var i = 0; i < 4; i++) {
      _drawDiagnosticLine(canvas, points[i], points[(i + 1) % 4], color);
    }
  }

  static void _drawDiagnosticMarker(
    img.Image canvas,
    double x,
    double y,
    List<int> color,
  ) {
    final cx = x.round();
    final cy = y.round();
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        final px = cx + dx;
        final py = cy + dy;
        if (px < 0 || py < 0 || px >= canvas.width || py >= canvas.height) {
          continue;
        }
        canvas.setPixelRgb(px, py, color[0], color[1], color[2]);
      }
    }
  }

  /// Rejects a touching background pattern whose colour is very different
  /// from the selected key component while allowing normal metal shading.
  static bool _matchesKeyColour(RgbSample sample, KeyColorCluster? keyColor) {
    if (keyColor == null) return true;
    final maxDelta = math.max(
      (sample.r - keyColor.red).abs(),
      math.max(
        (sample.g - keyColor.green).abs(),
        (sample.b - keyColor.blue).abs(),
      ),
    );
    return maxDelta <= 90;
  }

  /// Bilinear coverage of the binary guide mask at a guide-space coordinate.
  static double _maskCoverage(
    Uint8List mask,
    int width,
    int height,
    double x,
    double y,
  ) {
    if (x < 0 || y < 0 || x > width - 1 || y > height - 1) return 0.0;
    final x0 = x.floor();
    final y0 = y.floor();
    final x1 = math.min(x0 + 1, width - 1);
    final y1 = math.min(y0 + 1, height - 1);
    final fx = x - x0;
    final fy = y - y0;
    final top = mask[y0 * width + x0] * (1 - fx) + mask[y0 * width + x1] * fx;
    final bottom =
        mask[y1 * width + x0] * (1 - fx) + mask[y1 * width + x1] * fx;
    return (top * (1 - fy) + bottom * fy) / 255.0;
  }
}

class _GuideCrop {
  const _GuideCrop({
    required this.image,
    required this.left,
    required this.top,
    required this.regionWidth,
    required this.regionHeight,
  });

  final RgbImageData image;
  final double left;
  final double top;
  final double regionWidth;
  final double regionHeight;

  double get _size => image.width.toDouble();

  /// Maps a guide-image pixel coordinate back to the oriented source image.
  double sourceX(double guideX) =>
      left + (guideX + 0.5) * regionWidth / _size - 0.5;

  double sourceY(double guideY) =>
      top + (guideY + 0.5) * regionHeight / _size - 0.5;
}

/// Number of pixels used by the cheap rough-mask geometry pass.
const int _geometryGridSize = 160;

class _SpineAnalysis {
  const _SpineAnalysis({
    required this.fit,
    required this.side,
    required this.fallback,
    this.teethFit,
  });

  factory _SpineAnalysis.fallback({
    double? score,
    double? inlier,
    double? rms,
  }) {
    return _SpineAnalysis(
      fit: LineFit(
        slope: 0,
        intercept: _geometryGridSize / 2.0,
        inlierFraction: inlier ?? 0,
        rmsResidual: rms ?? double.infinity,
        longestRunFraction: 0,
        score: score ?? 0,
        inlierCount: 0,
      ),
      side: KeySpineSide.none,
      fallback: true,
    );
  }

  final LineFit fit;
  final KeySpineSide side;
  final bool fallback;

  /// Robust baseline of the opposite (teeth) side when a spine was found.
  final LineFit? teethFit;
}

class _BladeFrame {
  const _BladeFrame({
    required this.centerX,
    required this.centerY,
    required this.tipDirX,
    required this.tipDirY,
    required this.phaseX,
    required this.phaseY,
    required this.windowSize,
    required this.clipped,
    required this.shearSlope,
    required this.shearIntercept,
    required this.spineSide,
    required this.extendedCenterX,
    required this.extendedCenterY,
    required this.extendedWindowSize,
  });

  final double centerX;
  final double centerY;
  final double tipDirX;
  final double tipDirY;
  final double phaseX;
  final double phaseY;
  final double windowSize;
  final bool clipped;

  /// Rough-grid shear (y = slope*x + intercept) that levels the spine.
  final double shearSlope;
  final double shearIntercept;
  final KeySpineSide spineSide;

  /// Wider tip-anchored window used when a straight spine is found so longer
  /// blades keep their shoulder-side teeth.
  final double extendedCenterX;
  final double extendedCenterY;
  final double extendedWindowSize;

  _BladeFrame expanded() {
    return _BladeFrame(
      centerX: extendedCenterX,
      centerY: extendedCenterY,
      tipDirX: tipDirX,
      tipDirY: tipDirY,
      phaseX: phaseX,
      phaseY: phaseY,
      windowSize: extendedWindowSize,
      clipped: clipped,
      shearSlope: 0,
      shearIntercept: _geometryGridSize / 2.0,
      spineSide: KeySpineSide.none,
      extendedCenterX: extendedCenterX,
      extendedCenterY: extendedCenterY,
      extendedWindowSize: extendedWindowSize,
    );
  }
}
