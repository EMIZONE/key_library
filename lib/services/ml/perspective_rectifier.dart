import 'dart:typed_data';

import '../../domain/models/mat_quad.dart';
import 'homography.dart';
import 'rgb_image_data.dart';
import 'rgb_source_image.dart';

class PerspectiveRectifier {
  const PerspectiveRectifier();

  RgbImageData? rectify({
    required RgbSourceImage source,
    required MatQuad quad,
    required int size,
  }) {
    if (size < 2) return null;
    final maxCoordinate = (size - 1).toDouble();
    final destination = <Point2D>[
      const Point2D(0, 0),
      Point2D(maxCoordinate, 0),
      Point2D(maxCoordinate, maxCoordinate),
      Point2D(0, maxCoordinate),
    ];
    final Homography inverse;
    try {
      inverse = Homography.fromPoints(
        source: quad.corners,
        destination: destination,
      ).inverse();
    } on Object {
      return null;
    }

    final rgb = Uint8List(size * size * 3);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final Point2D projected;
        try {
          projected = inverse.transform(Point2D(x.toDouble(), y.toDouble()));
        } on Object {
          return null;
        }
        if (!projected.x.isFinite || !projected.y.isFinite) return null;
        final sample = source.sampleBilinear(projected.x, projected.y);
        final index = (y * size + x) * 3;
        rgb[index] = sample.r;
        rgb[index + 1] = sample.g;
        rgb[index + 2] = sample.b;
      }
    }
    return RgbImageData(width: size, height: size, rgb: rgb);
  }
}
