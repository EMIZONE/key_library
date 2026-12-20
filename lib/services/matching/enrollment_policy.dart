import 'dart:math' as math;

import '../../domain/models/capture_quality.dart';
import '../../domain/models/embedding_math.dart';
import '../../domain/models/enrollment_result.dart';
import 'profile_comparator.dart';

class EnrollmentConfig {
  const EnrollmentConfig._();

  static const int minimumSamples = 2;
  static const int suggestedSamples = 3;
  static const int maximumSamples = 5;

  /// A newly accepted shot at or above this similarity to an existing
  /// reference gets a non-blocking "similar angle" note. It is never rejected.
  static const double duplicateSimilarityThreshold = 0.995;

  /// Dimple keys only: minimum raw similarity to the existing references for
  /// a rejected candidate to be force-kept ("Keep shot"). The effective guard
  /// is `max(this, enrollment threshold)`: real captures showed forced
  /// references far below the threshold poisoning the reference set.
  static const double dimpleForceGuardSimilarity = 0.30;
}

class EnrollmentThresholds {
  const EnrollmentThresholds({required this.minPairwiseSimilarity});

  /// Minimum similarity between the newest candidate and either the single
  /// existing reference or the centroid of the existing references.
  final double minPairwiseSimilarity;
}

/// Pairwise agreement summary across all accepted reference shots.
///
/// A minimum near or below the enrollment threshold means at least one
/// reference shot stands apart from the rest and may be worth retaking.
class EnrollmentReferenceHealth {
  const EnrollmentReferenceHealth({
    required this.minPairwiseSimilarity,
    required this.meanPairwiseSimilarity,
    required this.worstFirstIndex,
    required this.worstSecondIndex,
    required this.pairCount,
    required this.lowPairCount,
  });

  final double minPairwiseSimilarity;
  final double meanPairwiseSimilarity;
  final int worstFirstIndex;
  final int worstSecondIndex;
  final int pairCount;

  /// Number of reference pairs below the enrollment similarity threshold.
  final int lowPairCount;

  /// Pairs below this similarity are so far apart that one shot is likely
  /// contaminated or from another key, not merely a different angle.
  static const double severeOutlierSimilarity = 0.55;

  bool get hasOutlier => lowPairCount > 0;

  /// Stronger warning used for the non-blocking capture note; varied but valid
  /// angles can legitimately dip below the enrollment threshold.
  bool get hasSevereOutlier => minPairwiseSimilarity < severeOutlierSimilarity;
}

class EnrollmentPolicy {
  const EnrollmentPolicy({
    this.thresholds = const EnrollmentThresholds(minPairwiseSimilarity: 0.72),
    this.comparator = const ProfileComparator(),
  });

  final EnrollmentThresholds thresholds;
  final ProfileComparator comparator;

  /// Compares every pair of accepted samples so outlier references can be
  /// reported without blocking enrollment.
  EnrollmentReferenceHealth referenceHealth(List<List<double>> samples) {
    if (samples.length < 2) {
      return const EnrollmentReferenceHealth(
        minPairwiseSimilarity: 1.0,
        meanPairwiseSimilarity: 1.0,
        worstFirstIndex: 0,
        worstSecondIndex: 0,
        pairCount: 0,
        lowPairCount: 0,
      );
    }
    var minimum = double.infinity;
    var sum = 0.0;
    var pairs = 0;
    var lowPairs = 0;
    var worstFirst = 0;
    var worstSecond = 1;
    for (var i = 0; i < samples.length; i++) {
      for (var j = i + 1; j < samples.length; j++) {
        final similarity = comparator
            .compare(samples[i], samples[j])
            .similarity;
        if (!similarity.isFinite) continue;
        sum += similarity;
        pairs++;
        if (similarity < thresholds.minPairwiseSimilarity) lowPairs++;
        if (similarity < minimum) {
          minimum = similarity;
          worstFirst = i;
          worstSecond = j;
        }
      }
    }
    if (pairs == 0) {
      return const EnrollmentReferenceHealth(
        minPairwiseSimilarity: 1.0,
        meanPairwiseSimilarity: 1.0,
        worstFirstIndex: 0,
        worstSecondIndex: 1,
        pairCount: 0,
        lowPairCount: 0,
      );
    }
    return EnrollmentReferenceHealth(
      minPairwiseSimilarity: minimum,
      meanPairwiseSimilarity: sum / pairs,
      worstFirstIndex: worstFirst,
      worstSecondIndex: worstSecond,
      pairCount: pairs,
      lowPairCount: lowPairs,
    );
  }

  /// Validates the newest sample against the samples already accepted, then
  /// aligns all accepted samples and builds their centroid.
  ///
  /// With three or more total samples the newest candidate must:
  /// 1. match the existing aligned centroid at or above the threshold, and
  /// 2. agree with at least half of the individual existing references.
  ///
  /// This avoids letting one earlier awkward-angle reference block every later
  /// shot, while still rejecting a candidate that belongs to a different key.
  /// Highly similar or duplicate shots are never rejected for being similar.
  EnrollmentEvaluation evaluate({
    required List<List<double>> samples,
    required int dimensions,
    bool ignoreSimilarity = false,
  }) {
    if (samples.length < EnrollmentConfig.minimumSamples ||
        samples.length > EnrollmentConfig.maximumSamples) {
      return const EnrollmentRejected(
        issue: CaptureIssue.inconsistentCaptures,
        message:
            'Captura de dos a cinco fotos de la misma llave. Dos o tres suelen bastar.',
      );
    }
    if (dimensions <= 0) {
      throw ArgumentError.value(dimensions, 'dimensions', 'Must be positive.');
    }

    final unitVectors = <List<double>>[];
    for (final sample in samples) {
      if (sample.length != dimensions) {
        return const EnrollmentRejected(
          issue: CaptureIssue.degenerateEmbedding,
          message:
              'Las capturas no coinciden con el modelo activo. Repite las fotos de referencia.',
        );
      }
      try {
        unitVectors.add(normalizeVectorOrThrow(sample));
      } on ArgumentError {
        return EnrollmentRejected(
          issue: CaptureIssue.degenerateEmbedding,
          message: CaptureQuality.hintFor(CaptureIssue.degenerateEmbedding),
        );
      }
    }

    final candidate = unitVectors.last;
    final existing = unitVectors.sublist(0, unitVectors.length - 1);
    final anchor = existing.first;

    final List<List<double>> alignedExisting;
    final List<double> existingCentroid;
    try {
      alignedExisting = <List<double>>[
        for (final vector in existing)
          normalizeVectorOrThrow(
            identical(vector, anchor)
                ? vector
                : comparator.alignToAnchor(anchor, vector),
          ),
      ];
      existingCentroid = _centroid(alignedExisting, dimensions);
    } on ArgumentError {
      return EnrollmentRejected(
        issue: CaptureIssue.degenerateEmbedding,
        message: CaptureQuality.hintFor(CaptureIssue.degenerateEmbedding),
      );
    }

    final double similarity;
    final double bestSimilarity;
    final int agreeing;
    final int requiredAgreeing;
    if (existing.length == 1) {
      final comparison = comparator.compare(anchor, candidate);
      similarity = comparison.similarity;
      bestSimilarity = similarity;
      agreeing = similarity >= thresholds.minPairwiseSimilarity ? 1 : 0;
      requiredAgreeing = 1;
    } else {
      similarity = comparator.compare(existingCentroid, candidate).similarity;
      final individual = <double>[
        for (final reference in alignedExisting)
          comparator.compare(reference, candidate).similarity,
      ]..sort((a, b) => b.compareTo(a));
      bestSimilarity = individual.first;
      agreeing = individual
          .where((value) => value >= thresholds.minPairwiseSimilarity)
          .length;
      requiredAgreeing = (alignedExisting.length / 2).ceil();
    }

    final finite =
        similarity.isFinite && bestSimilarity.isFinite && agreeing >= 0;
    final consistent =
        finite &&
        (ignoreSimilarity ||
            (similarity >= thresholds.minPairwiseSimilarity &&
                agreeing >= requiredAgreeing));
    if (!consistent) {
      return EnrollmentRejected(
        issue: CaptureIssue.inconsistentCaptures,
        message: CaptureQuality.hintFor(CaptureIssue.inconsistentCaptures),
        minPairwiseSimilarity: similarity.isFinite ? similarity : null,
        bestReferenceSimilarity: bestSimilarity.isFinite
            ? bestSimilarity
            : null,
        agreeingReferences: agreeing,
        comparedReferences: existing.length,
      );
    }

    final List<List<double>> aligned;
    final List<double> centroid;
    try {
      aligned = <List<double>>[
        ...alignedExisting,
        normalizeVectorOrThrow(comparator.alignToAnchor(anchor, candidate)),
      ];
      centroid = _centroid(aligned, dimensions);
    } on ArgumentError {
      return EnrollmentRejected(
        issue: CaptureIssue.degenerateEmbedding,
        message: CaptureQuality.hintFor(CaptureIssue.degenerateEmbedding),
      );
    }

    return EnrollmentAccepted(
      centroid: centroid,
      sampleCount: aligned.length,
      minPairwiseSimilarity: similarity,
      bestReferenceSimilarity: bestSimilarity,
      agreeingReferences: agreeing,
      comparedReferences: existing.length,
      references: List<List<double>>.unmodifiable(aligned),
    );
  }

  static List<double> _centroid(List<List<double>> vectors, int dimensions) {
    final sum = List<double>.filled(dimensions, 0.0);
    for (final vector in vectors) {
      for (var i = 0; i < dimensions; i++) {
        sum[i] += vector[i];
      }
    }
    for (var i = 0; i < dimensions; i++) {
      sum[i] /= vectors.length;
    }
    // Normalizing through the shared helper keeps the degenerate-vector check
    // in one place. The small epsilon guard is handled by the caller.
    final norm = math.sqrt(sum.fold<double>(0.0, (a, b) => a + b * b));
    if (!norm.isFinite || norm < defaultMinNorm) {
      throw ArgumentError('Centroid is degenerate.');
    }
    return <double>[for (final value in sum) value / norm];
  }
}
