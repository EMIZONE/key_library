import 'dart:typed_data';

class RgbImageData {
  RgbImageData({
    required this.width,
    required this.height,
    required Uint8List rgb,
  }) : rgb = rgb {
    if (width <= 0 || height <= 0) {
      throw ArgumentError('Image dimensions must be positive.');
    }
    if (this.rgb.length != width * height * 3) {
      throw ArgumentError('RGB buffer length does not match image dimensions.');
    }
  }

  final int width;
  final int height;
  final Uint8List rgb;

  int redAt(int x, int y) => rgb[(y * width + x) * 3];

  int greenAt(int x, int y) => rgb[(y * width + x) * 3 + 1];

  int blueAt(int x, int y) => rgb[(y * width + x) * 3 + 2];

  double lumaAt(int x, int y) {
    final index = (y * width + x) * 3;
    return 0.299 * rgb[index] + 0.587 * rgb[index + 1] + 0.114 * rgb[index + 2];
  }

  void setRgb(int x, int y, int r, int g, int b) {
    final index = (y * width + x) * 3;
    rgb[index] = r;
    rgb[index + 1] = g;
    rgb[index + 2] = b;
  }

  ({int r, int g, int b}) sampleBilinear(double x, double y) {
    final cx = x.clamp(0.0, (width - 1).toDouble());
    final cy = y.clamp(0.0, (height - 1).toDouble());
    final x0 = cx.floor();
    final y0 = cy.floor();
    final x1 = x0 + 1 < width ? x0 + 1 : x0;
    final y1 = y0 + 1 < height ? y0 + 1 : y0;
    final fx = cx - x0;
    final fy = cy - y0;
    int channel(int offset) {
      final c00 = rgb[(y0 * width + x0) * 3 + offset];
      final c10 = rgb[(y0 * width + x1) * 3 + offset];
      final c01 = rgb[(y1 * width + x0) * 3 + offset];
      final c11 = rgb[(y1 * width + x1) * 3 + offset];
      final top = c00 + (c10 - c00) * fx;
      final bottom = c01 + (c11 - c01) * fx;
      return (top + (bottom - top) * fy).round().clamp(0, 255);
    }

    return (r: channel(0), g: channel(1), b: channel(2));
  }
}
