import 'dart:math' as math;

import '../ml/pipeline_config.dart';
import 'profile_comparator.dart';

/// Comparator for 24×48 dimple-channel descriptors.
///
/// Supports bounded translations on the grid (more along the key than across
/// the channel) and a 180° in-plane rotation (the key may be placed tip-up or
/// tip-down), but deliberately does not mirror the face: only the enrolled
/// face with dimples is recognised.
class DimpleComparator extends ProfileComparator {
  const DimpleComparator({
    this.maxShiftX = 1,
    this.maxShiftY = 2,
    this.columns = PipelineContract.dimpleGridColumns,
    this.rows = PipelineContract.dimpleGridRows,
  });

  /// Maximum grid shift across the channel (columns).
  final int maxShiftX;

  /// Maximum grid shift along the key (rows).
  final int maxShiftY;

  final int columns;
  final int rows;

  @override
  ProfileComparison compare(List<double> query, List<double> reference) {
    if (query.length != reference.length) {
      throw ArgumentError('Profile dimensions must match.');
    }
    if (query.length != columns * rows) {
      final similarity = _cosine(query, reference);
      return ProfileComparison(
        similarity: similarity,
        aligned: false,
        globalSimilarity: similarity,
      );
    }
    var best = -2.0;
    var bestRotated = false;
    for (final rotated in const <bool>[false, true]) {
      final similarity = _bestShifted(query, reference, rotated: rotated);
      if (similarity > best + 1e-12) {
        best = similarity;
        bestRotated = rotated;
      }
    }
    final clamped = best.clamp(-1.0, 1.0).toDouble();
    return ProfileComparison(
      similarity: clamped,
      aligned: true,
      reversed: bestRotated,
      flipped: false,
      globalSimilarity: clamped,
    );
  }

  @override
  ProfileComparison identityOrientation(
    List<double> query,
    List<double> reference,
  ) {
    if (query.length != reference.length) {
      throw ArgumentError('Profile dimensions must match.');
    }
    if (query.length != columns * rows) {
      final similarity = _cosine(query, reference);
      return ProfileComparison(
        similarity: similarity,
        aligned: false,
        globalSimilarity: similarity,
      );
    }
    final direct = _cosine(query, reference);
    final rotated = _cosine(query, _rotate180(reference));
    final best = math.max(direct, rotated);
    return ProfileComparison(
      similarity: best,
      aligned: true,
      reversed: rotated > direct + 1e-12,
      flipped: false,
      globalSimilarity: best,
    );
  }

  @override
  List<double> alignToAnchor(List<double> anchor, List<double> candidate) {
    if (anchor.length != candidate.length) {
      throw ArgumentError('Profile dimensions must match.');
    }
    if (anchor.length != columns * rows) return _normalized(candidate);
    final orientation = identityOrientation(anchor, candidate);
    final oriented = orientation.reversed ? _rotate180(candidate) : candidate;
    return _normalized(oriented);
  }

  double _bestShifted(
    List<double> query,
    List<double> reference, {
    required bool rotated,
  }) {
    final ref = rotated ? _rotate180(reference) : reference;
    var best = -2.0;
    for (var dy = -maxShiftY; dy <= maxShiftY; dy++) {
      final qStartY = math.max(0, -dy);
      final qEndY = math.min(rows, rows - dy);
      if (qEndY <= qStartY) continue;
      for (var dx = -maxShiftX; dx <= maxShiftX; dx++) {
        final qStartX = math.max(0, -dx);
        final qEndX = math.min(columns, columns - dx);
        if (qEndX <= qStartX) continue;
        var dot = 0.0;
        var qNorm = 0.0;
        var rNorm = 0.0;
        for (var y = qStartY; y < qEndY; y++) {
          final qRow = y * columns;
          final rRow = (y + dy) * columns;
          for (var x = qStartX; x < qEndX; x++) {
            final qv = query[qRow + x];
            final rv = ref[rRow + x + dx];
            dot += qv * rv;
            qNorm += qv * qv;
            rNorm += rv * rv;
          }
        }
        if (qNorm <= 1e-12 || rNorm <= 1e-12) continue;
        final similarity = (dot / math.sqrt(qNorm * rNorm))
            .clamp(-1.0, 1.0)
            .toDouble();
        if (similarity > best) best = similarity;
      }
    }
    return best <= -2.0 ? 0.0 : best;
  }

  List<double> _rotate180(List<double> source) {
    final output = List<double>.filled(source.length, 0.0);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < columns; x++) {
        output[(rows - 1 - y) * columns + (columns - 1 - x)] =
            source[y * columns + x];
      }
    }
    return output;
  }

  static double _cosine(List<double> a, List<double> b) {
    var dot = 0.0;
    var na = 0.0;
    var nb = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      na += a[i] * a[i];
      nb += b[i] * b[i];
    }
    if (na <= 1e-12 || nb <= 1e-12) return 0.0;
    return (dot / math.sqrt(na * nb)).clamp(-1.0, 1.0).toDouble();
  }

  static List<double> _normalized(List<double> vector) {
    var sum = 0.0;
    for (final value in vector) {
      sum += value * value;
    }
    final norm = math.sqrt(sum);
    if (!norm.isFinite || norm < 1e-9) {
      throw ArgumentError('Cannot align a degenerate dimple descriptor.');
    }
    return List<double>.unmodifiable(<double>[
      for (final value in vector) value / norm,
    ]);
  }
}
