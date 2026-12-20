import 'dart:typed_data';

import '../../domain/models/capture_quality.dart';
import 'rgb_image_data.dart';

class ImageQualityEstimator {
  const ImageQualityEstimator({
    this.insetFraction = 0.10,
    this.minMeanLuma = 60.0,
    this.maxMeanLuma = 245.0,
    this.glareFraction = 0.025,
    this.overexposedFraction = 0.30,
    this.minLaplacianVariance = 28.0,
  });

  final double insetFraction;
  final double minMeanLuma;
  final double maxMeanLuma;
  final double glareFraction;
  final double overexposedFraction;
  final double minLaplacianVariance;

  CaptureIssue? checkLighting(RgbImageData image) {
    final bounds = _insetBounds(image);
    var count = 0;
    var sum = 0.0;
    var brightCount = 0;
    for (var y = bounds.y0; y <= bounds.y1; y++) {
      for (var x = bounds.x0; x <= bounds.x1; x++) {
        final index = (y * image.width + x) * 3;
        final r = image.rgb[index];
        final g = image.rgb[index + 1];
        final b = image.rgb[index + 2];
        final luma = 0.299 * r + 0.587 * g + 0.114 * b;
        sum += luma;
        count++;
        if (luma >= 248.0) brightCount++;
      }
    }
    if (count == 0) return CaptureIssue.decodeFailed;
    final mean = sum / count;
    final brightFraction = brightCount / count;
    if (mean < minMeanLuma) return CaptureIssue.tooDark;
    if (mean > maxMeanLuma || brightFraction > overexposedFraction) {
      return CaptureIssue.overexposed;
    }
    if (brightFraction > glareFraction) return CaptureIssue.glare;
    return null;
  }

  bool isBlurry(RgbImageData image) {
    final bounds = _insetBounds(image);
    final luma = Float64List(image.width * image.height);
    for (var y = 0; y < image.height; y++) {
      for (var x = 0; x < image.width; x++) {
        luma[y * image.width + x] = image.lumaAt(x, y);
      }
    }
    var count = 0;
    var sum = 0.0;
    var sumSquares = 0.0;
    for (var y = bounds.y0 + 1; y <= bounds.y1 - 1; y++) {
      for (var x = bounds.x0 + 1; x <= bounds.x1 - 1; x++) {
        final index = y * image.width + x;
        final laplacian =
            4 * luma[index] -
            luma[index - 1] -
            luma[index + 1] -
            luma[index - image.width] -
            luma[index + image.width];
        sum += laplacian;
        sumSquares += laplacian * laplacian;
        count++;
      }
    }
    if (count == 0) return true;
    final mean = sum / count;
    final variance = sumSquares / count - mean * mean;
    return !variance.isFinite || variance < minLaplacianVariance;
  }

  ({int x0, int y0, int x1, int y1}) _insetBounds(RgbImageData image) {
    final x0 = (image.width * insetFraction).round().clamp(0, image.width - 1);
    final y0 = (image.height * insetFraction).round().clamp(
      0,
      image.height - 1,
    );
    final x1 = (image.width * (1 - insetFraction)).round().clamp(
      x0 + 1,
      image.width - 1,
    );
    final y1 = (image.height * (1 - insetFraction)).round().clamp(
      y0 + 1,
      image.height - 1,
    );
    return (x0: x0, y0: y0, x1: x1, y1: y1);
  }
}
