import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/matching/profile_comparator.dart';
import 'package:offline_key_identifier/services/matching/reference_matcher.dart';

/// Comparator whose similarity is the first value of the reference vector, so
/// tests can feed exact per-reference scores into [ReferenceMatcher].
class _ScoreComparator extends ProfileComparator {
  const _ScoreComparator();

  @override
  ProfileComparison compare(List<double> query, List<double> reference) {
    if (query.length != reference.length) {
      throw ArgumentError('Profile dimensions must match.');
    }
    return ProfileComparison(similarity: reference.first, aligned: true);
  }

  @override
  ProfileComparison identityOrientation(
    List<double> query,
    List<double> reference,
  ) => compare(query, reference);

  @override
  List<double> alignToAnchor(List<double> anchor, List<double> candidate) =>
      candidate;
}

void main() {
  const comparator = _ScoreComparator();

  test('inlier consensus keeps outlier references from dragging the score', () {
    const matcher = ReferenceMatcher(
      comparator: comparator,
      useInlierConsensus: true,
    );
    final result = matcher.match(
      query: const <double>[0],
      centroid: const <double>[0.38],
      references: const <List<double>>[
        <double>[0.534],
        <double>[0.525],
        <double>[0.459],
        <double>[0.057],
        <double>[0.003],
      ],
    );
    // Best 0.534, support (0.525+0.459)/2 = 0.492, consensus of the three
    // agreeing references = 0.506 replaces the polluted centroid (0.38).
    expect(
      result.score,
      closeTo(0.534 * 0.5 + 0.492 * 0.3 + 0.506 * 0.2, 1e-9),
    );

    final legacy = const ReferenceMatcher(comparator: comparator).match(
      query: const <double>[0],
      centroid: const <double>[0.38],
      references: const <List<double>>[
        <double>[0.534],
        <double>[0.525],
        <double>[0.459],
        <double>[0.057],
        <double>[0.003],
      ],
    );
    expect(legacy.score, closeTo(0.534 * 0.5 + 0.492 * 0.3 + 0.38 * 0.2, 1e-9));
  });

  test('inlier consensus leaves agreeing reference sets unchanged', () {
    const matcher = ReferenceMatcher(
      comparator: comparator,
      useInlierConsensus: true,
    );
    final result = matcher.match(
      query: const <double>[0],
      centroid: const <double>[0.55],
      references: const <List<double>>[
        <double>[0.528],
        <double>[0.523],
        <double>[0.520],
        <double>[0.451],
        <double>[0.415],
      ],
    );
    expect(
      result.score,
      closeTo(
        0.528 * 0.5 + (0.523 + 0.520 + 0.451 + 0.415) / 4 * 0.3 + 0.55 * 0.2,
        1e-9,
      ),
    );
  });

  test('only the best reference agreeing keeps the score at the best one', () {
    const matcher = ReferenceMatcher(
      comparator: comparator,
      useInlierConsensus: true,
    );
    final result = matcher.match(
      query: const <double>[0],
      centroid: const <double>[0.1],
      references: const <List<double>>[
        <double>[0.7],
        <double>[0.2],
        <double>[0.1],
      ],
    );
    expect(result.score, closeTo(0.7, 1e-9));
  });
}
