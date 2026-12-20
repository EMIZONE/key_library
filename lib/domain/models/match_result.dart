import 'key_profile.dart';
import 'teeth_profile.dart';

enum MatchStatus {
  matched,
  noConfidentMatch,
  emptyCatalog,
  reEnrollmentRequired,
}

/// Comparison against one accepted reference shot of a candidate key.
class ReferenceEvidence {
  const ReferenceEvidence({
    required this.index,
    required this.similarity,
    required this.profile,
    required this.alignment,
    this.rawSimilarity,
    this.rawGlobalSimilarity,
  });

  /// Zero-based position among the stored references.
  final int index;

  /// Calibrated central-band similarity used for ranking and display.
  final double similarity;

  /// Uncalibrated central-band similarity, kept for diagnostics.
  final double? rawSimilarity;

  /// Uncalibrated full-profile cosine at the chosen alignment, including the
  /// shoulder and tip anchors, kept for diagnostics.
  final double? rawGlobalSimilarity;

  /// Null for legacy descriptors that cannot be split into two edge curves.
  final TeethProfile? profile;
  final TeethAlignment alignment;
}

/// Detailed comparison evidence behind a candidate's overall score.
class MatchEvidence {
  MatchEvidence({
    required List<ReferenceEvidence> references,
    this.centroidSimilarity,
  }) : references = List<ReferenceEvidence>.unmodifiable(references);

  final List<ReferenceEvidence> references;
  final double? centroidSimilarity;

  /// The reference that matched the scan most closely, if any are available.
  ReferenceEvidence? get closestReference {
    ReferenceEvidence? best;
    for (final reference in references) {
      if (best == null || reference.similarity > best.similarity) {
        best = reference;
      }
    }
    return best;
  }
}

class MatchCandidate {
  const MatchCandidate({
    required this.profile,
    required this.score,
    this.evidence,
  });

  final KeyProfile profile;
  final double score;

  /// Reference-level scores and alignment used for the teeth comparison view.
  final MatchEvidence? evidence;
}

class MatchResult {
  const MatchResult({
    required this.status,
    required this.candidates,
    this.catalogCount = 0,
    this.searchableCount = 0,
    this.ambiguousMargin = 0.05,
  });

  final MatchStatus status;
  final List<MatchCandidate> candidates;
  final int catalogCount;
  final int searchableCount;

  /// Top-two score gap below which suggestions are labeled as ambiguous.
  /// The decision policy supplies the same margin used for confident matches.
  final double ambiguousMargin;

  /// Minimum calibrated top score before a near-tie counts as an ambiguous
  /// match. Two weak candidates that happen to be close must stay a plain
  /// ranked list instead of being presented as "Possible matches".
  static const double minAmbiguousScore = 0.40;

  double? get topScore => candidates.isEmpty ? null : candidates.first.score;

  MatchCandidate? get topCandidate =>
      candidates.isEmpty ? null : candidates.first;

  /// True when the strongest two suggestions are almost tied and at least one
  /// of them is above the minimum useful score. The UI asks for another angle
  /// instead of presenting an arbitrary winner as definitive.
  bool get isAmbiguous =>
      candidates.length >= 2 &&
      candidates[0].score >= minAmbiguousScore &&
      (candidates[0].score - candidates[1].score).abs() < ambiguousMargin;
}
