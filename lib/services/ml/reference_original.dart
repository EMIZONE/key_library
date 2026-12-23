import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Encodes the persistent high-quality copy kept for a reference shot.
///
/// It is resized once to a maximum side of [maxSide] pixels, has its EXIF
/// orientation baked in (and the rest of the metadata dropped), and is stored
/// at JPEG quality [quality] with full 4:4:4 chroma so background separation
/// keeps its colour cues. The stored bytes are immutable and reused as the
/// source for every future pipeline re-scan.
class EncodedReferenceOriginal {
  const EncodedReferenceOriginal({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}

EncodedReferenceOriginal? encodeReferenceOriginal(
  Uint8List jpegBytes, {
  int maxSide = 1920,
  int quality = 88,
}) {
  try {
    img.Image? decoded;
    try {
      decoded = img.decodeJpg(jpegBytes);
    } on Object {
      decoded = null;
    }
    if (decoded == null) {
      try {
        decoded = img.decodeImage(jpegBytes);
      } on Object {
        decoded = null;
      }
    }
    if (decoded == null) return null;
    var image = decoded;
    final exif = decoded.exif.imageIfd;
    if (exif.hasOrientation && exif.orientation != 1) {
      image = img.bakeOrientation(decoded);
    }
    final longSide = image.width > image.height ? image.width : image.height;
    if (longSide > maxSide && longSide > 0) {
      final scale = maxSide / longSide;
      final width = (image.width * scale).round().clamp(1, maxSide);
      final height = (image.height * scale).round().clamp(1, maxSide);
      image = img.copyResize(
        image,
        width: width,
        height: height,
        interpolation: img.Interpolation.average,
      );
    }
    final encoded = img.encodeJpg(
      image,
      quality: quality,
      chroma: img.JpegChroma.yuv444,
    );
    return EncodedReferenceOriginal(
      bytes: Uint8List.fromList(encoded),
      width: image.width,
      height: image.height,
    );
  } on Object {
    return null;
  }
}
