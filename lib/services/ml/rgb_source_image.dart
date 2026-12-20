import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class RgbSample {
  const RgbSample(this.r, this.g, this.b);

  final int r;
  final int g;
  final int b;
}

class RgbSourceImage {
  RgbSourceImage._(this._image, this.width, this.height);

  final img.Image _image;
  final int width;
  final int height;

  static RgbSourceImage? tryDecode(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) return null;
    final oriented = img.bakeOrientation(decoded);
    if (oriented.width <= 0 || oriented.height <= 0) return null;
    return RgbSourceImage._(oriented, oriented.width, oriented.height);
  }

  RgbSample sampleNearest(int x, int y) {
    final cx = x.clamp(0, width - 1);
    final cy = y.clamp(0, height - 1);
    final pixel = _image.getPixel(cx, cy);
    return RgbSample(
      pixel.r.toInt().clamp(0, 255),
      pixel.g.toInt().clamp(0, 255),
      pixel.b.toInt().clamp(0, 255),
    );
  }

  /// Encodes a small review thumbnail from the already-decoded source image.
  ///
  /// The thumbnail never leaves app-private storage and is used only for the
  /// short-lived scan history.
  Uint8List? encodeThumbnailJpeg({int maxSide = 384, int quality = 65}) {
    try {
      final sourceMax = math.max(width, height);
      if (sourceMax <= maxSide) {
        return Uint8List.fromList(img.encodeJpg(_image, quality: quality));
      }
      final scale = maxSide / sourceMax;
      final targetWidth = math.max(1, (width * scale).round());
      final targetHeight = math.max(1, (height * scale).round());
      final resized = img.copyResize(
        _image,
        width: targetWidth,
        height: targetHeight,
        interpolation: img.Interpolation.average,
      );
      return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
    } on Object {
      return null;
    }
  }

  RgbSample sampleBilinear(double x, double y) {
    final cx = x.clamp(0.0, (width - 1).toDouble());
    final cy = y.clamp(0.0, (height - 1).toDouble());
    final x0 = cx.floor();
    final y0 = cy.floor();
    final x1 = math.min(x0 + 1, width - 1);
    final y1 = math.min(y0 + 1, height - 1);
    final fx = cx - x0;
    final fy = cy - y0;
    final p00 = sampleNearest(x0, y0);
    final p10 = sampleNearest(x1, y0);
    final p01 = sampleNearest(x0, y1);
    final p11 = sampleNearest(x1, y1);
    final r = _interpolate(p00.r, p10.r, p01.r, p11.r, fx, fy);
    final g = _interpolate(p00.g, p10.g, p01.g, p11.g, fx, fy);
    final b = _interpolate(p00.b, p10.b, p01.b, p11.b, fx, fy);
    return RgbSample(r, g, b);
  }

  static int _interpolate(
    int c00,
    int c10,
    int c01,
    int c11,
    double fx,
    double fy,
  ) {
    final top = c00 + (c10 - c00) * fx;
    final bottom = c01 + (c11 - c01) * fx;
    return (top + (bottom - top) * fy).round().clamp(0, 255);
  }
}
