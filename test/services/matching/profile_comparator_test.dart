import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/teeth_profile.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/matching/profile_comparator.dart';
import 'package:offline_key_identifier/services/matching/reference_matcher.dart';
import 'package:offline_key_identifier/domain/models/enrollment_result.dart';

const int _columns = 288;

List<double> _edge(List<int> bumps, {double baseline = 0.0}) {
  final values = List<double>.filled(_columns, baseline);
  for (final center in bumps) {
    for (var d = -4; d <= 4; d++) {
      final index = center + d;
      if (index < 0 || index >= _columns) continue;
      values[index] += 1.0 * math.exp(-(d * d) / 6.0);
    }
  }
  return values;
}

List<double> _unitProfile(List<double> top, List<double> bottom) {
  final result = <double>[...top, ...bottom];
  var sum = 0.0;
  for (final value in result) {
    sum += value * value;
  }
  final norm = math.sqrt(sum);
  return <double>[for (final value in result) value / norm];
}

List<double> _swapped(List<double> profile) {
  return <double>[
    ...profile.sublist(_columns),
    ...profile.sublist(0, _columns),
  ];
}

List<double> _reversed(List<double> profile) {
  return <double>[
    ...profile.sublist(0, _columns).reversed,
    ...profile.sublist(_columns).reversed,
  ];
}

List<double> _resample(
  List<double> profile, {
  required double scale,
  required int shift,
}) {
  final center = (_columns - 1) / 2.0;
  List<double> edge(int offset) {
    final output = List<double>.filled(_columns, 0.0);
    for (var i = 0; i < _columns; i++) {
      var j = (((i - center) / scale) + center - shift).round();
      j = j.clamp(0, _columns - 1);
      output[i] = profile[offset + j];
    }
    return output;
  }

  return _unitProfile(edge(0), edge(_columns));
}

class _FixedScoreComparator extends ProfileComparator {
  const _FixedScoreComparator();

  @override
  ProfileComparison compare(List<double> query, List<double> reference) {
    return ProfileComparison(similarity: reference.first);
  }
}

void main() {
  const comparator = ProfileComparator();
  final top = _edge(<int>[52, 118, 196, 246]);
  final bottom = _edge(<int>[76, 150, 220]);
  final reference = _unitProfile(top, bottom);
  final different = _unitProfile(_edge(<int>[62, 108, 190, 246]), bottom);

  test('keeps the identity for identical profiles', () {
    final result = comparator.compare(reference, reference);
    expect(result.similarity, closeTo(1.0, 1e-9));
    expect(result.shift, 0);
    expect(result.scale, 1.0);
    expect(result.flipped, isFalse);
    expect(result.reversed, isFalse);
    expect(result.aligned, isTrue);
  });

  test('tolerates small longitudinal shifts and scale changes', () {
    for (final shift in <int>[-4, -2, 3, 5]) {
      final moved = _resample(reference, scale: 1.0, shift: shift);
      final result = comparator.compare(reference, moved);
      expect(result.similarity, greaterThan(0.93), reason: 'shift=$shift');
      expect(result.shift.abs(), lessThanOrEqualTo(6));
      expect(result.flipped, isFalse, reason: 'shift=$shift');
    }
    for (final scale in <double>[0.975, 0.99, 1.01, 1.025]) {
      final scaled = _resample(reference, scale: scale, shift: 0);
      final result = comparator.compare(reference, scaled);
      expect(result.similarity, greaterThan(0.90), reason: 'scale=$scale');
      expect(result.scale, isNot(1.0), reason: 'scale=$scale');
    }
  });

  test('recognizes face-down, end-reversed, and combined flips', () {
    final faceFlipped = _swapped(reference);
    final fromFace = comparator.compare(reference, faceFlipped);
    expect(fromFace.similarity, closeTo(1.0, 1e-9));
    expect(fromFace.flipped, isTrue);
    expect(fromFace.reversed, isFalse);

    final endReversed = _reversed(reference);
    final fromEnd = comparator.compare(reference, endReversed);
    expect(fromEnd.similarity, closeTo(1.0, 1e-9));
    expect(fromEnd.reversed, isTrue);
    expect(fromEnd.flipped, isFalse);

    final both = _reversed(faceFlipped);
    final combined = comparator.compare(reference, both);
    expect(combined.similarity, closeTo(1.0, 1e-9));
    expect(combined.flipped, isTrue);
    expect(combined.reversed, isTrue);
  });

  test('still distinguishes profiles with one different tooth', () {
    final direct = comparator.compare(reference, different);
    final flipped = comparator.compare(reference, _swapped(different));
    final shiftedSame = comparator.compare(
      reference,
      _resample(reference, scale: 1.0, shift: 3),
    );
    expect(reference, isNot(different));
    expect(direct.similarity, lessThan(0.90));
    expect(flipped.similarity, lessThan(0.90));
    expect(direct.similarity, lessThan(shiftedSame.similarity - 0.1));
  });

  test('aligns a flipped candidate to the enrollment anchor', () {
    final aligned = comparator.alignToAnchor(reference, _swapped(reference));
    for (var i = 0; i < reference.length; i++) {
      expect(aligned[i], closeTo(reference[i], 1e-9));
    }
  });

  test('accepts flipped enrollment samples and keeps the centroid intact', () {
    const policy = EnrollmentPolicy();
    final result = policy.evaluate(
      samples: <List<double>>[
        reference,
        _swapped(reference),
        _resample(_swapped(reference), scale: 1.01, shift: 2),
      ],
      dimensions: reference.length,
    );
    expect(result, isA<EnrollmentAccepted>());
    final accepted = result as EnrollmentAccepted;
    expect(accepted.minPairwiseSimilarity, greaterThan(0.85));
    expect(accepted.references, hasLength(3));
    expect(accepted.references[1][0], closeTo(reference[0], 1e-6));
    final flippedQuery = _swapped(reference);
    final score = comparator
        .compare(flippedQuery, accepted.centroid)
        .similarity;
    expect(score, greaterThan(0.95));
  });

  test('combines multiple references without rewarding a single outlier', () {
    const matcher = ReferenceMatcher();
    final shifted = _resample(reference, scale: 1.0, shift: 3);
    final good = matcher.score(
      query: shifted,
      centroid: reference,
      references: <List<double>>[reference, _swapped(reference)],
    );
    final bad = matcher.score(
      query: different,
      centroid: reference,
      references: <List<double>>[reference, _swapped(reference)],
    );
    expect(good, greaterThan(0.9));
    expect(bad, lessThan(good - 0.15));
  });

  test('match returns per-reference evidence and the closest alignment', () {
    const matcher = ReferenceMatcher();
    final reversed = _reversed(reference);
    final shifted = _resample(reference, scale: 1.0, shift: 3);
    final references = <List<double>>[different, reversed, shifted];
    final result = matcher.match(
      query: reference,
      centroid: reference,
      references: references,
    );

    expect(
      result.score,
      matcher.score(
        query: reference,
        centroid: reference,
        references: references,
      ),
    );
    expect(result.evidence.references, hasLength(3));
    expect(result.evidence.references.map((item) => item.index), <int>[
      0,
      1,
      2,
    ]);
    final queryProfile = TeethProfile.fromDescriptor(reference);
    for (final item in result.evidence.references) {
      expect(
        item.similarity,
        closeTo(
          comparator.compare(reference, references[item.index]).similarity,
          1e-12,
        ),
      );
      expect(item.profile, isA<TeethProfile>());
      expect(item.profile!.columns, _columns);
      expect(
        item.alignment.referenceColumnFor(10, queryProfile.columns),
        isNotNull,
      );
    }

    final closest = result.evidence.closestReference!;
    expect(closest.index, 1);
    expect(closest.similarity, closeTo(1.0, 1e-9));
    expect(closest.alignment.aligned, isTrue);
    expect(closest.alignment.reversed, isTrue);
    expect(closest.alignment.flipped, isFalse);
    expect(result.evidence.centroidSimilarity, closeTo(1.0, 1e-9));
  });

  test('recovers wider scale and shift offsets without saturating', () {
    expect(comparator.maxShift, 14);
    for (final shift in <int>[-8, 8]) {
      final moved = _resample(reference, scale: 1.0, shift: shift);
      final result = comparator.compare(reference, moved);
      expect(result.similarity, greaterThan(0.93), reason: 'shift=$shift');
      expect(result.shift, shift, reason: 'shift=$shift');
    }
    for (final scale in <double>[0.95, 1.05]) {
      final scaled = _resample(reference, scale: scale, shift: 0);
      final result = comparator.compare(reference, scaled);
      expect(result.similarity, greaterThan(0.90), reason: 'scale=$scale');
      expect(result.scale, isNot(1.0), reason: 'scale=$scale');
    }
  });

  test('averages agreeing inlier references and ignores outliers', () {
    const matcher = ReferenceMatcher(comparator: _FixedScoreComparator());
    final withOutlier = matcher.match(
      query: const <double>[0],
      centroid: const <double>[0.6],
      references: const <List<double>>[
        <double>[1.0],
        <double>[0.90],
        <double>[0.88],
        <double>[0.20],
      ],
    );
    expect(
      withOutlier.score,
      closeTo(0.5 * 1.0 + 0.3 * 0.89 + 0.2 * 0.6, 1e-9),
    );

    final onlySecondAgrees = matcher.match(
      query: const <double>[0],
      centroid: const <double>[0.6],
      references: const <List<double>>[
        <double>[1.0],
        <double>[0.90],
        <double>[0.20],
        <double>[0.15],
      ],
    );
    expect(
      onlySecondAgrees.score,
      closeTo(0.5 * 1.0 + 0.3 * 0.90 + 0.2 * 0.6, 1e-9),
    );

    final twoReferences = matcher.match(
      query: const <double>[0],
      centroid: const <double>[0.6],
      references: const <List<double>>[
        <double>[1.0],
        <double>[0.90],
      ],
    );
    expect(
      twoReferences.score,
      closeTo(0.5 * 1.0 + 0.3 * 0.90 + 0.2 * 0.6, 1e-9),
    );
  });

  test('ignores shared flat ends and scores the central teeth band', () {
    List<double> withEnds(List<int> middleBumps) {
      final endTop = List<double>.filled(_columns, 0.0);
      final endBottom = List<double>.filled(_columns, 0.0);
      for (final center in <int>[8, 18, 28, 262, 272, 280]) {
        for (var d = -3; d <= 3; d++) {
          endTop[center + d] += 4.0 * math.exp(-(d * d) / 4.0);
        }
      }
      for (final center in <int>[12, 24, 266, 276]) {
        for (var d = -3; d <= 3; d++) {
          endBottom[center + d] += 4.0 * math.exp(-(d * d) / 4.0);
        }
      }
      final midTop = List<double>.filled(_columns, 0.0);
      final midBottom = List<double>.filled(_columns, 0.0);
      for (final center in middleBumps) {
        for (var d = -3; d <= 3; d++) {
          midTop[center + d] += 0.5 * math.exp(-(d * d) / 4.0);
          midBottom[center + d] += 0.5 * math.exp(-(d * d) / 4.0);
        }
      }
      return _unitProfile(
        <double>[for (var i = 0; i < _columns; i++) endTop[i] + midTop[i]],
        <double>[
          for (var i = 0; i < _columns; i++) endBottom[i] + midBottom[i],
        ],
      );
    }

    final a = withEnds(<int>[90, 160, 210]);
    final same = withEnds(<int>[90, 160, 210]);
    final differentMiddleTooth = withEnds(<int>[90, 170, 210]);

    final identical = comparator.compare(a, same);
    expect(identical.similarity, closeTo(1.0, 1e-9));
    final different = comparator.compare(a, differentMiddleTooth);
    // The shared, strong ends keep the full-profile cosine very high...
    expect(different.globalSimilarity, greaterThan(0.93));
    // ...while the stored similarity ignores them and focuses on the tooth.
    expect(different.similarity, lessThan(0.88));
    expect(different.similarity, lessThan(different.globalSimilarity! - 0.08));
  });

  test('reference health flags an outlier shot among accepted samples', () {
    const policy = EnrollmentPolicy();
    final shifted = _resample(reference, scale: 1.0, shift: 3);
    final healthy = policy.referenceHealth(<List<double>>[
      reference,
      _swapped(reference),
      shifted,
    ]);
    expect(healthy.hasOutlier, isFalse);
    expect(healthy.pairCount, 3);
    expect(healthy.minPairwiseSimilarity, greaterThan(0.8));
    expect(healthy.meanPairwiseSimilarity, greaterThan(0.9));

    final far = _unitProfile(
      List<double>.generate(_columns, (i) => math.sin(i * 0.9)),
      List<double>.generate(_columns, (i) => math.cos(i * 1.3)),
    );
    final unhealthy = policy.referenceHealth(<List<double>>[
      reference,
      _swapped(reference),
      far,
    ]);
    expect(unhealthy.hasOutlier, isTrue);
    expect(unhealthy.lowPairCount, 2);
    expect(unhealthy.worstFirstIndex, isNot(unhealthy.worstSecondIndex));
    expect(unhealthy.minPairwiseSimilarity, lessThan(0.8));
  });

  test('falls back to cosine for short legacy vectors', () {
    final result = comparator.compare(
      const <double>[1, 0, 0],
      const <double>[0.6, 0.8, 0],
    );
    expect(result.similarity, closeTo(0.6, 1e-12));
    expect(result.aligned, isFalse);
    expect(
      comparator.alignToAnchor(
        const <double>[1, 0, 0],
        const <double>[0, 2, 0],
      ),
      const <double>[0, 1, 0],
    );
  });
}
