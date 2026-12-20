import 'dart:math' as math;

import 'processed_key_image.dart' show NormalizedPoint;

class Point2D {
  const Point2D(this.x, this.y);

  final double x;
  final double y;

  Point2D operator +(Point2D other) => Point2D(x + other.x, y + other.y);

  Point2D operator -(Point2D other) => Point2D(x - other.x, y - other.y);

  Point2D operator *(double scalar) => Point2D(x * scalar, y * scalar);

  double distanceTo(Point2D other) {
    final dx = x - other.x;
    final dy = y - other.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  @override
  String toString() => 'Point2D($x, $y)';
}

class MatQuad {
  const MatQuad({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  final Point2D topLeft;
  final Point2D topRight;
  final Point2D bottomRight;
  final Point2D bottomLeft;

  List<Point2D> get corners => <Point2D>[
    topLeft,
    topRight,
    bottomRight,
    bottomLeft,
  ];

  double get signedArea {
    final c = corners;
    var area = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = c[i];
      final b = c[(i + 1) % 4];
      area += a.x * b.y - b.x * a.y;
    }
    return area / 2.0;
  }

  double get area => signedArea.abs();

  double get shortestSide {
    final c = corners;
    var shortest = double.infinity;
    for (var i = 0; i < 4; i++) {
      final d = c[i].distanceTo(c[(i + 1) % 4]);
      if (d < shortest) shortest = d;
    }
    return shortest;
  }

  bool get isConvex {
    final c = corners;
    int? sign;
    for (var i = 0; i < 4; i++) {
      final a = c[i];
      final b = c[(i + 1) % 4];
      final d = c[(i + 2) % 4];
      final cross = (b.x - a.x) * (d.y - b.y) - (b.y - a.y) * (d.x - b.x);
      if (cross.abs() < 1e-9) return false;
      final current = cross > 0 ? 1 : -1;
      if (sign == null) {
        sign = current;
      } else if (sign != current) {
        return false;
      }
    }
    return true;
  }

  bool isDegenerate({required double minArea, required double minSide}) {
    return area < minArea || shortestSide < minSide || !isConvex;
  }

  MatQuad normalized() {
    return MatQuad(
      topLeft: Point2D(topLeft.x, topLeft.y),
      topRight: Point2D(topRight.x, topRight.y),
      bottomRight: Point2D(bottomRight.x, bottomRight.y),
      bottomLeft: Point2D(bottomLeft.x, bottomLeft.y),
    );
  }
}

class NormalizedMatQuad {
  const NormalizedMatQuad({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  final NormalizedPoint topLeft;
  final NormalizedPoint topRight;
  final NormalizedPoint bottomRight;
  final NormalizedPoint bottomLeft;

  List<NormalizedPoint> get corners => <NormalizedPoint>[
    topLeft,
    topRight,
    bottomRight,
    bottomLeft,
  ];
}
