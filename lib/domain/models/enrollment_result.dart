import 'capture_quality.dart';
import 'key_profile.dart';

sealed class EnrollmentEvaluation {
  const EnrollmentEvaluation();
}

class EnrollmentAccepted extends EnrollmentEvaluation {
  const EnrollmentAccepted({
    required this.centroid,
    required this.sampleCount,
    required this.minPairwiseSimilarity,
    this.bestReferenceSimilarity,
    this.agreeingReferences = 0,
    this.comparedReferences = 0,
    this.profile,
    this.references = const <List<double>>[],
  });

  final List<double> centroid;
  final int sampleCount;

  /// For two samples this is their direct similarity. For three or more it is
  /// the newest candidate's similarity to the centroid of the prior references.
  final double minPairwiseSimilarity;
  final double? bestReferenceSimilarity;
  final int agreeingReferences;
  final int comparedReferences;
  final KeyProfile? profile;

  /// Unit-length accepted references aligned to one another. Empty for
  /// policies that do not expose individual samples.
  final List<List<double>> references;
}

class EnrollmentRejected extends EnrollmentEvaluation {
  const EnrollmentRejected({
    required this.issue,
    required this.message,
    this.minPairwiseSimilarity,
    this.bestReferenceSimilarity,
    this.agreeingReferences = 0,
    this.comparedReferences = 0,
  });

  final CaptureIssue issue;
  final String message;
  final double? minPairwiseSimilarity;
  final double? bestReferenceSimilarity;
  final int agreeingReferences;
  final int comparedReferences;
}
