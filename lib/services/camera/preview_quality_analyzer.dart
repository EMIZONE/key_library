import 'dart:math' as math;
import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import '../../domain/ports/camera_capture.dart';

class PreviewQualityAnalyzer {
  PreviewQualityAnalyzer({
    this.maxGridDimension = 96,
    this.minMeanLuma = 42.0,
    this.minContrastRange = 50.0,
    this.maxMeanLuma = 246.0,
    this.glareFraction = 0.18,
    this.overexposedFraction = 0.40,
    this.minEdgeScore = 0.45,
    this.maxMotion = 16.0,
  });

  final int maxGridDimension;
  final double minMeanLuma;
  final double minContrastRange;
  final double maxMeanLuma;
  final double glareFraction;
  final double overexposedFraction;
  final double minEdgeScore;
  final double maxMotion;

  Uint8List? _previousLuma;
  int _previousWidth = 0;
  int _previousHeight = 0;

  /// Last measured edge sharpness (higher is sharper).
  double lastEdgeScore = 0;

  /// Last measured luma contrast range across the preview.
  double lastContrastRange = 0;

  void reset() {
    _previousLuma = null;
    _previousWidth = 0;
    _previousHeight = 0;
    lastEdgeScore = 0;
    lastContrastRange = 0;
  }

  CaptureQuality analyze(RawPreviewFrame frame) {
    final extracted = _extractLuma(frame);
    if (extracted == null) {
      return const CaptureQuality(<CaptureIssue>[CaptureIssue.frameNotReady]);
    }
    final luma = extracted.luma;
    final width = extracted.width;
    final height = extracted.height;
    var sum = 0.0;
    var brightCount = 0;
    var minLuma = 255;
    var maxLuma = 0;
    for (final value in luma) {
      sum += value;
      if (value >= 250) brightCount++;
      if (value < minLuma) minLuma = value;
      if (value > maxLuma) maxLuma = value;
    }
    final mean = sum / luma.length;
    final brightFraction = brightCount / luma.length;
    final contrastRange = (maxLuma - minLuma).toDouble();
    final edgeScore = _edgeScore(luma, width, height);
    lastEdgeScore = edgeScore;
    lastContrastRange = contrastRange;
    var motion = 0.0;
    final previous = _previousLuma;
    if (previous != null &&
        previous.length == luma.length &&
        _previousWidth == width &&
        _previousHeight == height) {
      var diff = 0;
      for (var i = 0; i < luma.length; i++) {
        diff += (luma[i] - previous[i]).abs();
      }
      motion = diff / luma.length;
    }
    _previousLuma = Uint8List.fromList(luma);
    _previousWidth = width;
    _previousHeight = height;

    final issues = <CaptureIssue>[];
    // Judge darkness by available contrast, not by the average frame
    // brightness, so a bright key on a black surface remains usable.
    if (mean < minMeanLuma && contrastRange < minContrastRange) {
      issues.add(CaptureIssue.tooDark);
    } else if (mean > maxMeanLuma || brightFraction > overexposedFraction) {
      issues.add(CaptureIssue.overexposed);
    } else if (brightFraction > glareFraction) {
      issues.add(CaptureIssue.glare);
    }
    if (edgeScore < minEdgeScore) issues.add(CaptureIssue.blurred);
    if (motion > maxMotion) issues.add(CaptureIssue.unsteady);
    return CaptureQuality(issues);
  }

  _LumaGrid? _extractLuma(RawPreviewFrame frame) {
    final width = frame.width;
    final height = frame.height;
    if (width <= 0 || height <= 0 || frame.planes.isEmpty) return null;
    final gw = width >= height
        ? math.min(width, maxGridDimension)
        : math.max(
            1,
            (width * math.min(height, maxGridDimension) / height).round(),
          );
    final gh = height >= width
        ? math.min(height, maxGridDimension)
        : math.max(
            1,
            (height * math.min(width, maxGridDimension) / width).round(),
          );
    if (gw <= 0 || gh <= 0) return null;
    final luma = Uint8List(gw * gh);
    final plane = frame.planes.first;
    final rowStride = frame.bytesPerRow.isNotEmpty
        ? frame.bytesPerRow.first
        : 0;
    final bytesPerPixel = frame.bytesPerPixel.isNotEmpty
        ? frame.bytesPerPixel.first
        : 0;
    final isBgra = frame.format == CameraPixelFormat.bgra8888;
    final isLumaPlane =
        frame.format == CameraPixelFormat.yuv420Planar ||
        frame.format == CameraPixelFormat.nv21SemiPlanar ||
        frame.format == CameraPixelFormat.nv12SemiPlanar;
    if (!isBgra && !isLumaPlane) return null;
    final pixelStride = isBgra
        ? (bytesPerPixel > 0 ? bytesPerPixel : 4)
        : (bytesPerPixel > 0 ? bytesPerPixel : 1);
    if (rowStride <= 0) return null;

    for (var gy = 0; gy < gh; gy++) {
      final sy = ((gy + 0.5) * height / gh).floor().clamp(0, height - 1);
      final rowOffset = sy * rowStride;
      for (var gx = 0; gx < gw; gx++) {
        final sx = ((gx + 0.5) * width / gw).floor().clamp(0, width - 1);
        final offset = rowOffset + sx * pixelStride;
        final int value;
        if (isBgra) {
          if (offset + 2 >= plane.length) return null;
          final b = plane[offset];
          final g = plane[offset + 1];
          final r = plane[offset + 2];
          value = (0.299 * r + 0.587 * g + 0.114 * b).round().clamp(0, 255);
        } else {
          if (offset >= plane.length) return null;
          value = plane[offset];
        }
        luma[gy * gw + gx] = value;
      }
    }
    return _LumaGrid(luma, gw, gh);
  }

  double _edgeScore(Uint8List luma, int width, int height) {
    var sum = 0.0;
    var count = 0;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final index = y * width + x;
        if (x + 1 < width) {
          sum += (luma[index + 1] - luma[index]).abs();
          count++;
        }
        if (y + 1 < height) {
          sum += (luma[index + width] - luma[index]).abs();
          count++;
        }
      }
    }
    return count == 0 ? 0.0 : sum / count;
  }
}

class _LumaGrid {
  const _LumaGrid(this.luma, this.width, this.height);

  final Uint8List luma;
  final int width;
  final int height;
}
