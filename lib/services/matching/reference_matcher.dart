import '../../domain/models/match_result.dart';
import '../../domain/models/teeth_profile.dart';
import 'profile_comparator.dart';

/// Overall score plus the detailed evidence used to explain it.
class ReferenceMatchResult {
  const ReferenceMatchResult({required this.score, required this.evidence});

  final double score;
  final MatchEvidence evidence;
}

/// Scores a query against a stored profile using its centroid and, when
/// available, every accepted individual reference.
///
/// With two or more references, one unusually strong match cannot determine
/// the whole result: the score combines the best reference, supporting
/// references, and the centroid. With three or more references the support
/// term averages every reference within [inlierTolerance] of the best one,
/// ignoring outliers while still rewarding profiles whose independent shots
/// agree. With a single reference or only a legacy centroid the remaining
/// weights are folded in so an identical query still scores 1.0.
class ReferenceMatcher {
  const ReferenceMatcher({
    this.comparator = const ProfileComparator(),
    this.bestReferenceWeight = 0.50,
    this.secondReferenceWeight = 0.30,
    this.centroidWeight = 0.20,
    this.inlierTolerance = 0.15,
    this.similarityTransform,
    this.useInlierConsensus = false,
  });

  final ProfileComparator comparator;
  final double bestReferenceWeight;
  final double secondReferenceWeight;
  final double centroidWeight;

  /// Calibrated-score distance below the best reference within which another
  /// reference still counts as agreeing with it.
  final double inlierTolerance;

  /// Optional score calibration applied per reference and centroid before
  /// aggregation. Null keeps raw cosine similarity.
  final double Function(double)? similarityTransform;

  /// When true (used by the dimple matcher), outlier references are kept out
  /// of the whole score, not only out of the support average: if some
  /// references fall outside [inlierTolerance] of the best one, the stored
  /// centroid term (which such references pull away) is replaced by the mean
  /// of the agreeing references whenever that consensus is higher. If none of
  /// the other references agrees, the score stays at the best reference.
  final bool useInlierConsensus;

  double _scoreOf(double raw) {
    final transform = similarityTransform;
    return transform == null ? raw : transform(raw);
  }

  double score({
    required List<double> query,
    required List<double> centroid,
    required List<List<double>> references,
  }) {
    return match(
      query: query,
      centroid: centroid,
      references: references,
    ).score;
  }

  /// Compares [query] with every usable reference and keeps each alignment so
  /// the result can be inspected visually.
  ReferenceMatchResult match({
    required List<double> query,
    required List<double> centroid,
    required List<List<double>> references,
  }) {
    if (query.length != centroid.length) {
      throw ArgumentError('Profile dimensions must match.');
    }
    final centroidComparison = comparator.compare(query, centroid);
    final centroidScore = _scoreOf(centroidComparison.similarity);
    final compared = <ReferenceEvidence>[];
    for (var index = 0; index < references.length; index++) {
      final reference = references[index];
      if (reference.length != query.length) continue;
      final comparison = comparator.compare(query, reference);
      compared.add(
        ReferenceEvidence(
          index: index,
          similarity: _scoreOf(comparison.similarity),
          rawSimilarity: comparison.similarity,
          rawGlobalSimilarity: comparison.globalSimilarity,
          profile: TeethProfile.tryFromDescriptor(reference),
          alignment: comparison.teethAlignment,
        ),
      );
    }
    final evidence = MatchEvidence(
      references: compared,
      centroidSimilarity: centroidScore,
    );
    if (compared.isEmpty) {
      return ReferenceMatchResult(score: centroidScore, evidence: evidence);
    }
    compared.sort((a, b) {
      final byScore = b.similarity.compareTo(a.similarity);
      if (byScore != 0) return byScore;
      return a.index.compareTo(b.index);
    });
    final totalWeight =
        bestReferenceWeight + secondReferenceWeight + centroidWeight;
    if (compared.length == 1) {
      final referenceWeight = bestReferenceWeight + secondReferenceWeight;
      final score =
          (compared.first.similarity * referenceWeight +
              centroidScore * centroidWeight) /
          totalWeight;
      return ReferenceMatchResult(
        score: score.clamp(-1.0, 1.0),
        evidence: evidence,
      );
    }
    final best = compared[0].similarity;
    final double support;
    var centroidTerm = centroidScore;
    if (compared.length >= 3) {
      final inliers = compared
          .skip(1)
          .map((item) => item.similarity)
          .where((score) => score >= best - inlierTolerance)
          .toList(growable: false);
      if (useInlierConsensus) {
        if (inliers.isEmpty) {
          // Only the best reference agrees with the query; contradictory
          // references (for example forced low-quality shots) must not drag
          // the score down.
          support = best;
          centroidTerm = best;
        } else {
          final inlierSum = inliers.reduce((a, b) => a + b);
          support = inlierSum / inliers.length;
          if (inliers.length < compared.length - 1) {
            final consensus = (best + inlierSum) / (inliers.length + 1);
            if (consensus > centroidTerm) centroidTerm = consensus;
          }
        }
      } else {
        support = inliers.isEmpty
            ? compared[1].similarity
            : inliers.reduce((a, b) => a + b) / inliers.length;
      }
    } else {
      support = compared[1].similarity;
    }
    final score =
        (best * bestReferenceWeight +
            support * secondReferenceWeight +
            centroidTerm * centroidWeight) /
        totalWeight;
    return ReferenceMatchResult(
      score: score.clamp(-1.0, 1.0),
      evidence: evidence,
    );
  }
}
