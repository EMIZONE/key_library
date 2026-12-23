/// A 2D point in image or rectified coordinates.
class Point2D {
  const Point2D(this.x, this.y);

  final double x;
  final double y;

  @override
  String toString() => 'Point2D($x, $y)';
}

class Homography {
  const Homography._(this._values);

  final List<double> _values;

  double get determinant3x3 {
    final m = _values;
    return m[0] * (m[4] * m[8] - m[5] * m[7]) -
        m[1] * (m[3] * m[8] - m[5] * m[6]) +
        m[2] * (m[3] * m[7] - m[4] * m[6]);
  }

  Point2D transform(Point2D point) {
    final m = _values;
    final denominator = m[6] * point.x + m[7] * point.y + m[8];
    if (!denominator.isFinite || denominator.abs() < 1e-12) {
      throw StateError('Homography produced a degenerate projection.');
    }
    return Point2D(
      (m[0] * point.x + m[1] * point.y + m[2]) / denominator,
      (m[3] * point.x + m[4] * point.y + m[5]) / denominator,
    );
  }

  Homography inverse() {
    final m = _values;
    final a = m[0], b = m[1], c = m[2];
    final d = m[3], e = m[4], f = m[5];
    final g = m[6], h = m[7], i = m[8];
    final det = a * (e * i - f * h) - b * (d * i - f * g) + c * (d * h - e * g);
    if (!det.isFinite || det.abs() < 1e-12) {
      throw StateError('Homography cannot be inverted.');
    }
    final invDet = 1.0 / det;
    return Homography._(<double>[
      (e * i - f * h) * invDet,
      (c * h - b * i) * invDet,
      (b * f - c * e) * invDet,
      (f * g - d * i) * invDet,
      (a * i - c * g) * invDet,
      (c * d - a * f) * invDet,
      (d * h - e * g) * invDet,
      (b * g - a * h) * invDet,
      (a * e - b * d) * invDet,
    ]);
  }

  static Homography fromPoints({
    required List<Point2D> source,
    required List<Point2D> destination,
  }) {
    if (source.length != 4 || destination.length != 4) {
      throw ArgumentError('A homography requires exactly four point pairs.');
    }
    final matrix = List<List<double>>.generate(
      8,
      (_) => List<double>.filled(9, 0.0),
    );
    for (var i = 0; i < 4; i++) {
      final x = source[i].x;
      final y = source[i].y;
      final u = destination[i].x;
      final v = destination[i].y;
      final rowX = matrix[i * 2];
      rowX[0] = x;
      rowX[1] = y;
      rowX[2] = 1;
      rowX[6] = -u * x;
      rowX[7] = -u * y;
      rowX[8] = u;
      final rowY = matrix[i * 2 + 1];
      rowY[3] = x;
      rowY[4] = y;
      rowY[5] = 1;
      rowY[6] = -v * x;
      rowY[7] = -v * y;
      rowY[8] = v;
    }

    for (var col = 0; col < 8; col++) {
      var pivot = col;
      var pivotValue = matrix[col][col].abs();
      for (var row = col + 1; row < 8; row++) {
        final candidate = matrix[row][col].abs();
        if (candidate > pivotValue) {
          pivot = row;
          pivotValue = candidate;
        }
      }
      if (!pivotValue.isFinite || pivotValue < 1e-10) {
        throw StateError('Point configuration is degenerate.');
      }
      if (pivot != col) {
        final swap = matrix[col];
        matrix[col] = matrix[pivot];
        matrix[pivot] = swap;
      }
      final divisor = matrix[col][col];
      for (var j = col; j < 9; j++) {
        matrix[col][j] /= divisor;
      }
      for (var row = 0; row < 8; row++) {
        if (row == col) continue;
        final factor = matrix[row][col];
        if (factor == 0) continue;
        for (var j = col; j < 9; j++) {
          matrix[row][j] -= factor * matrix[col][j];
        }
      }
    }

    final coefficients = List<double>.generate(8, (int i) => matrix[i][8]);
    if (!coefficients.every((double value) => value.isFinite)) {
      throw StateError('Point configuration produced a non-finite transform.');
    }
    return Homography._(<double>[...coefficients, 1.0]);
  }
}
