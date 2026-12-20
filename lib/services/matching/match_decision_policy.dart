import '../../domain/models/key_profile.dart';
import '../../domain/models/match_result.dart';
import '../../domain/ports/vector_scorer.dart';

class MatchThresholds {
  const MatchThresholds({
    required this.minTopScore,
    required this.minTopTwoMargin,
  });

  /// Provisional thresholds for the aligned multi-reference teeth matcher,
  /// calibrated for the central-band similarity scale (0.60 displayed
  /// corresponds to roughly 0.80 raw band similarity).
  static const MatchThresholds provisional = MatchThresholds(
    minTopScore: 0.60,
    minTopTwoMargin: 0.05,
  );

  /// Thresholds for the dimple-face pipeline, expressed on the displayed
  /// (calibrated) scale of the channel descriptor. Set on 2026-12-20 from
  /// real captures of four dimple keys: with the outlier-robust reference
  /// scorer, the correct key scored 0.516-0.967 while closer margins stayed
  /// below the ambiguity limit; revisit after the v5 band/resolution change
  /// with fresh captures.
  static const MatchThresholds dimple = MatchThresholds(
    minTopScore: 0.50,
    minTopTwoMargin: 0.06,
  );

  final double minTopScore;
  final double minTopTwoMargin;
}

class MatchDecisionPolicy {
  const MatchDecisionPolicy({this.thresholds, this.maxCandidates = 5})
    : assert(maxCandidates > 0);

  final MatchThresholds? thresholds;
  final int maxCandidates;

  MatchResult decide({
    required List<ScoredVector> ranked,
    required Map<int, KeyProfile> profilesById,
    required int catalogCount,
    required int searchableCount,
    Map<int, MatchEvidence> evidenceById = const <int, MatchEvidence>{},
  }) {
    if (catalogCount <= 0) {
      return const MatchResult(
        status: MatchStatus.emptyCatalog,
        candidates: <MatchCandidate>[],
      );
    }
    if (searchableCount <= 0) {
      return MatchResult(
        status: MatchStatus.reEnrollmentRequired,
        candidates: const <MatchCandidate>[],
        catalogCount: catalogCount,
        searchableCount: 0,
      );
    }

    final candidates = <MatchCandidate>[];
    for (final row in ranked) {
      if (candidates.length >= maxCandidates) break;
      final profile = profilesById[row.profileId];
      if (profile == null || !row.score.isFinite) continue;
      candidates.add(
        MatchCandidate(
          profile: profile,
          score: row.score,
          evidence: evidenceById[row.profileId],
        ),
      );
    }

    if (candidates.isEmpty) {
      return MatchResult(
        status: MatchStatus.noConfidentMatch,
        candidates: const <MatchCandidate>[],
        catalogCount: catalogCount,
        searchableCount: searchableCount,
      );
    }

    final activeThresholds = thresholds;
    bool confident = false;
    if (activeThresholds != null) {
      final topScore = candidates.first.score;
      final passesAbsolute = topScore >= activeThresholds.minTopScore;
      if (candidates.length == 1) {
        confident = passesAbsolute;
      } else {
        final margin = topScore - candidates[1].score;
        confident =
            passesAbsolute && margin >= activeThresholds.minTopTwoMargin;
      }
    }

    return MatchResult(
      status: confident ? MatchStatus.matched : MatchStatus.noConfidentMatch,
      candidates: List<MatchCandidate>.unmodifiable(candidates),
      catalogCount: catalogCount,
      searchableCount: searchableCount,
      ambiguousMargin: activeThresholds?.minTopTwoMargin ?? 0.05,
    );
  }
}
