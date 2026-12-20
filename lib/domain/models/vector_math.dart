import 'dart:math' as math;

const double unitNormTolerance = 1e-3;
const double defaultMinNorm = 1e-6;

bool hasOnlyFiniteValues(List<double> vector) {
  for (final value in vector) {
    if (!value.isFinite) return false;
  }
  return true;
}

double l2Norm(List<double> vector) {
  var sum = 0.0;
  for (final value in vector) {
    sum += value * value;
  }
  return math.sqrt(sum);
}

bool isUnitNorm(List<double> vector, {double tolerance = unitNormTolerance}) {
  if (!hasOnlyFiniteValues(vector)) return false;
  final norm = l2Norm(vector);
  return norm.isFinite && (norm - 1.0).abs() <= tolerance;
}

List<double> normalizeVectorOrThrow(
  List<double> vector, {
  double minNorm = defaultMinNorm,
}) {
  if (!hasOnlyFiniteValues(vector)) {
    throw ArgumentError('Vector contains a non-finite value.');
  }
  final norm = l2Norm(vector);
  if (!norm.isFinite || norm < minNorm) {
    throw ArgumentError('Vector norm is too small to normalize.');
  }
  return List<double>.unmodifiable(
    List<double>.generate(vector.length, (int i) => vector[i] / norm),
  );
}

/// Dot product for vectors that callers already know are finite unit vectors.
double dotProduct(List<double> a, List<double> b) {
  if (a.length != b.length) {
    throw ArgumentError(
      'Vector dimensions differ: ${a.length} vs ${b.length}.',
    );
  }
  var dot = 0.0;
  for (var i = 0; i < a.length; i++) {
    dot += a[i] * b[i];
  }
  if (!dot.isFinite) {
    throw StateError('Cosine similarity became non-finite.');
  }
  return dot;
}

/// Cosine similarity for vectors that callers already know are finite unit
/// vectors. This is the same as their dot product.
double cosineFromUnitVectors(List<double> a, List<double> b) {
  return dotProduct(a, b);
}
