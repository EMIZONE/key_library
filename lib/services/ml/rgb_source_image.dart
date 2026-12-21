import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

class RgbSample {
  const RgbSample(this.r, this.g, this.b);

  final int r;
  final int g;
  final int b;
}

/// Decoded camera photo with direct access to its packed RGB bytes.
///
/// Sampling works on a plain [Uint8List] (three bytes per pixel) so the hot
/// resize and rectification loops do not allocate per-pixel objects or go
/// through dynamic pixel lookups.
class RgbSourceImage {
  RgbSourceImage._(this._rgb, this.width, this.height);

  final Uint8List _rgb;
  final int width;
  final int height;

  /// Packed RGB bytes (`width * height * 3`), row-major.
  Uint8List get rgb => _rgb;

  static RgbSourceImage? tryDecode(Uint8List bytes) {
    // Camera stills are JPEG; fall back to format sniffing for other inputs
    // without letting a failed JPEG probe abort the fallback.
    img.Image? decoded;
    try {
      decoded = img.decodeJpg(bytes);
    } on Object {
      decoded = null;
    }
    if (decoded == null) {
      try {
        decoded = img.decodeImage(bytes);
      } on Object {
        decoded = null;
      }
    }
    if (decoded == null) return null;
    img.Image oriented = decoded;
    final exif = decoded.exif.imageIfd;
    // bakeOrientation always copies the image when there is nothing to fix;
    // only pay for it when the photo actually carries a rotation.
    if (exif.hasOrientation && exif.orientation != 1) {
      oriented = img.bakeOrientation(decoded);
    }
    if (oriented.width <= 0 || oriented.height <= 0) return null;
    final rgb = oriented.getBytes(order: img.ChannelOrder.rgb);
    // Keep only the packed RGB buffer; the decoded image can be collected as
    // soon as it has been converted instead of staying alive for the whole
    // preprocessing pass.
    return RgbSourceImage._(rgb, oriented.width, oriented.height);
  }

  RgbSample sampleNearest(int x, int y) {
    final cx = x.clamp(0, width - 1);
    final cy = y.clamp(0, height - 1);
    final i = (cy * width + cx) * 3;
    return RgbSample(_rgb[i], _rgb[i + 1], _rgb[i + 2]);
  }

  /// Bilinear RGB sample packed as `0xRRGGBB`.
  int sampleBilinearPacked(double x, double y) {
    final cx = x.clamp(0.0, (width - 1).toDouble());
    final cy = y.clamp(0.0, (height - 1).toDouble());
    final x0 = cx.floor();
    final y0 = cy.floor();
    final x1 = math.min(x0 + 1, width - 1);
    final y1 = math.min(y0 + 1, height - 1);
    final fx = cx - x0;
    final fy = cy - y0;
    final i00 = (y0 * width + x0) * 3;
    final i10 = (y0 * width + x1) * 3;
    final i01 = (y1 * width + x0) * 3;
    final i11 = (y1 * width + x1) * 3;
    final r = _interpolate(_rgb[i00], _rgb[i10], _rgb[i01], _rgb[i11], fx, fy);
    final g = _interpolate(
      _rgb[i00 + 1],
      _rgb[i10 + 1],
      _rgb[i01 + 1],
      _rgb[i11 + 1],
      fx,
      fy,
    );
    final b = _interpolate(
      _rgb[i00 + 2],
      _rgb[i10 + 2],
      _rgb[i01 + 2],
      _rgb[i11 + 2],
      fx,
      fy,
    );
    return (r << 16) | (g << 8) | b;
  }

  RgbSample sampleBilinear(double x, double y) {
    final packed = sampleBilinearPacked(x, y);
    return RgbSample(
      (packed >> 16) & 0xFF,
      (packed >> 8) & 0xFF,
      packed & 0xFF,
    );
  }

  /// Resamples the rectangular guide region to a `size`×`size` square with
  /// bilinear interpolation, reading source bytes directly.
  Uint8List resampleRegionBilinear(
    double left,
    double top,
    double regionWidth,
    double regionHeight,
    int size,
  ) {
    final out = Uint8List(size * size * 3);
    final stepX = regionWidth / size;
    final stepY = regionHeight / size;
    final maxX = (width - 1).toDouble();
    final maxY = (height - 1).toDouble();
    var write = 0;
    for (var y = 0; y < size; y++) {
      final sy = (top + (y + 0.5) * stepY - 0.5).clamp(0.0, maxY);
      final y0 = sy.floor();
      final y1 = math.min(y0 + 1, height - 1);
      final fy = sy - y0;
      final row0 = y0 * width;
      final row1 = y1 * width;
      for (var x = 0; x < size; x++) {
        final sx = (left + (x + 0.5) * stepX - 0.5).clamp(0.0, maxX);
        final x0 = sx.floor();
        final x1 = math.min(x0 + 1, width - 1);
        final fx = sx - x0;
        final i00 = (row0 + x0) * 3;
        final i10 = (row0 + x1) * 3;
        final i01 = (row1 + x0) * 3;
        final i11 = (row1 + x1) * 3;
        out[write++] = _interpolate(
          _rgb[i00],
          _rgb[i10],
          _rgb[i01],
          _rgb[i11],
          fx,
          fy,
        );
        out[write++] = _interpolate(
          _rgb[i00 + 1],
          _rgb[i10 + 1],
          _rgb[i01 + 1],
          _rgb[i11 + 1],
          fx,
          fy,
        );
        out[write++] = _interpolate(
          _rgb[i00 + 2],
          _rgb[i10 + 2],
          _rgb[i01 + 2],
          _rgb[i11 + 2],
          fx,
          fy,
        );
      }
    }
    return out;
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
