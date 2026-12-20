import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/match_result.dart';
import 'package:offline_key_identifier/domain/ports/vector_scorer.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';

KeyProfile _profile(int id) {
  return KeyProfile(
    id: id,
    keywayCode: 'KW-$id',
    notes: '',
    createdAtMs: 1,
    updatedAtMs: 1,
  );
}

ScoredVector _score(int id, double score) {
  return ScoredVector(profileId: id, score: score);
}

void main() {
  group('MatchDecisionPolicy', () {
    test('reports empty and unsearchable catalogs', () {
      const policy = MatchDecisionPolicy();
      final empty = policy.decide(
        ranked: const <ScoredVector>[],
        profilesById: const <int, KeyProfile>{},
        catalogCount: 0,
        searchableCount: 0,
      );
      expect(empty.status, MatchStatus.emptyCatalog);
      expect(empty.candidates, isEmpty);

      final needsReEnrollment = policy.decide(
        ranked: const <ScoredVector>[],
        profilesById: const <int, KeyProfile>{},
        catalogCount: 3,
        searchableCount: 0,
      );
      expect(needsReEnrollment.status, MatchStatus.reEnrollmentRequired);
      expect(needsReEnrollment.candidates, isEmpty);
      expect(needsReEnrollment.catalogCount, 3);
      expect(needsReEnrollment.searchableCount, 0);
    });

    test('returns ranked suggestions without thresholds', () {
      const policy = MatchDecisionPolicy(maxCandidates: 2);
      final result = policy.decide(
        ranked: <ScoredVector>[
          _score(1, 0.9),
          _score(2, 0.8),
          _score(3, 0.7),
          _score(4, 0.6),
        ],
        profilesById: <int, KeyProfile>{
          1: _profile(1),
          2: _profile(2),
          3: _profile(3),
        },
        catalogCount: 3,
        searchableCount: 3,
      );
      expect(result.status, MatchStatus.noConfidentMatch);
      expect(
        result.candidates.map((candidate) => candidate.profile.id).toList(),
        <int>[1, 2],
      );
      expect(result.candidates.first.score, closeTo(0.9, 1e-12));
      expect(result.topScore, closeTo(0.9, 1e-12));
      expect(result.topCandidate?.profile.id, 1);
    });

    test('skips missing profiles and non-finite scores', () {
      const policy = MatchDecisionPolicy();
      final result = policy.decide(
        ranked: <ScoredVector>[
          _score(1, double.nan),
          _score(2, 0.9),
          _score(3, double.infinity),
          _score(4, 0.7),
        ],
        profilesById: <int, KeyProfile>{
          1: _profile(1),
          2: _profile(2),
          4: _profile(4),
        },
        catalogCount: 4,
        searchableCount: 4,
      );
      expect(
        result.candidates.map((candidate) => candidate.profile.id).toList(),
        <int>[2, 4],
      );
      expect(result.status, MatchStatus.noConfidentMatch);
    });

    test('matches using absolute score and top-two margin thresholds', () {
      const thresholds = MatchThresholds(
        minTopScore: 0.8,
        minTopTwoMargin: 0.1,
      );
      const policy = MatchDecisionPolicy(thresholds: thresholds);
      final profiles = <int, KeyProfile>{1: _profile(1), 2: _profile(2)};

      final matched = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.9), _score(2, 0.75)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(matched.status, MatchStatus.matched);

      final narrowMargin = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.9), _score(2, 0.85)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(narrowMargin.status, MatchStatus.noConfidentMatch);
      expect(narrowMargin.candidates, hasLength(2));

      final lowScore = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.79), _score(2, 0.1)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(lowScore.status, MatchStatus.noConfidentMatch);

      final singleCandidate = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.8)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(singleCandidate.status, MatchStatus.matched);
    });

    test('provisional thresholds produce confident and ambiguous results', () {
      const policy = MatchDecisionPolicy(
        thresholds: MatchThresholds.provisional,
      );
      final profiles = <int, KeyProfile>{1: _profile(1), 2: _profile(2)};

      final matched = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.94), _score(2, 0.81)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(matched.status, MatchStatus.matched);
      expect(matched.isAmbiguous, isFalse);
      expect(matched.ambiguousMargin, 0.05);

      final ambiguous = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.80), _score(2, 0.78)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(ambiguous.status, MatchStatus.noConfidentMatch);
      expect(ambiguous.isAmbiguous, isTrue);

      final lowScore = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.55), _score(2, 0.20)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(lowScore.status, MatchStatus.noConfidentMatch);
      expect(lowScore.isAmbiguous, isFalse);

      final weakTie = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.05), _score(2, 0.04)],
        profilesById: profiles,
        catalogCount: 2,
        searchableCount: 2,
      );
      expect(weakTie.status, MatchStatus.noConfidentMatch);
      expect(weakTie.isAmbiguous, isFalse);

      final single = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.76)],
        profilesById: <int, KeyProfile>{1: _profile(1)},
        catalogCount: 1,
        searchableCount: 1,
      );
      expect(single.status, MatchStatus.matched);
    });

    test('returns no confident match when no candidate has a profile', () {
      const policy = MatchDecisionPolicy(
        thresholds: MatchThresholds(minTopScore: 0.1, minTopTwoMargin: 0.1),
      );
      final result = policy.decide(
        ranked: <ScoredVector>[_score(1, 0.9)],
        profilesById: const <int, KeyProfile>{},
        catalogCount: 1,
        searchableCount: 1,
      );
      expect(result.status, MatchStatus.noConfidentMatch);
      expect(result.candidates, isEmpty);
    });
  });
}
