import 'dart:typed_data';

import '../../domain/models/processed_key_image.dart';
import 'key_segmenter.dart';
import 'rgb_image_data.dart';

class CanonicalCropper {
  const CanonicalCropper({
    this.frameFraction = 0.86,
    this.outputSize = 224,
    this.maskedBackgroundRgb = const <int>[235, 235, 235],
  });

  final double frameFraction;
  final int outputSize;
  final List<int> maskedBackgroundRgb;

  ProcessedKeyImage crop({
    required RgbImageData mat,
    required Uint8List mask,
    required PixelBounds bounds,
  }) {
    final outputWidth = outputSize;
    final outputHeight = outputSize;
    final windowWidth = mat.width / frameFraction;
    final windowHeight = mat.height / frameFraction;
    final centerX = bounds.centerX;
    final centerY = bounds.centerY;
    final rgb = Uint8List(outputWidth * outputHeight * 3);
    final outMask = Uint8List(outputWidth * outputHeight);
    final bgR = maskedBackgroundRgb[0];
    final bgG = maskedBackgroundRgb[1];
    final bgB = maskedBackgroundRgb[2];

    for (var oy = 0; oy < outputHeight; oy++) {
      final my = centerY + ((oy + 0.5) / outputHeight - 0.5) * windowHeight;
      final iy = my.round();
      for (var ox = 0; ox < outputWidth; ox++) {
        final mx = centerX + ((ox + 0.5) / outputWidth - 0.5) * windowWidth;
        final ix = mx.round();
        final outIndex = oy * outputWidth + ox;
        final outRgbIndex = outIndex * 3;
        final isForeground =
            ix >= 0 &&
            ix < mat.width &&
            iy >= 0 &&
            iy < mat.height &&
            mask[iy * mat.width + ix] != 0;
        if (!isForeground) {
          rgb[outRgbIndex] = bgR;
          rgb[outRgbIndex + 1] = bgG;
          rgb[outRgbIndex + 2] = bgB;
          continue;
        }
        final sample = mat.sampleBilinear(mx, my);
        rgb[outRgbIndex] = sample.r;
        rgb[outRgbIndex + 1] = sample.g;
        rgb[outRgbIndex + 2] = sample.b;
        outMask[outIndex] = 255;
      }
    }
    return ProcessedKeyImage(
      width: outputWidth,
      height: outputHeight,
      rgb: rgb,
      mask: outMask,
    );
  }
}
