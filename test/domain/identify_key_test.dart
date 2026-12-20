import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/match_result.dart';
import 'package:offline_key_identifier/domain/ports/key_profile_repository.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';

import '../support/fakes.dart';

void main() {
  group('IdentifyKey', () {
    late FakeKeyProfileRepository repository;
    late FakeVectorScorer scorer;

    setUp(() {
      repository = FakeKeyProfileRepository();
      scorer = FakeVectorScorer();
    });

    IdentifyKey createIdentifyKey({int pageSize = 256}) {
      return IdentifyKey(
        repository: repository,
        scorer: scorer,
        policy: const MatchDecisionPolicy(),
        pipelineId: 'pipeline',
        dimensions: 3,
        pageSize: pageSize,
      );
    }

    void seedProfile(
      int id, {
      String pipelineId = 'pipeline',
      int dimensions = 3,
      required List<double> vector,
    }) {
      repository.profiles[id] = KeyProfile(
        id: id,
        keywayCode: 'KW-$id',
        notes: '',
        createdAtMs: 1,
        updatedAtMs: 1,
      );
      repository.embeddings.putIfAbsent(
        id,
        () => <String, EmbeddingVectorRow>{},
      )[pipelineId] = EmbeddingVectorRow(
        profileId: id,
        pipelineId: pipelineId,
        dimensions: dimensions,
        sampleCount: 2,
        vector: vector,
      );
    }

    test('rejects invalid query vectors before reading storage', () async {
      final identifyKey = createIdentifyKey();
      await expectLater(
        identifyKey.execute(<double>[1, 0]),
        throwsArgumentError,
      );
      await expectLater(
        identifyKey.execute(<double>[2, 0, 0]),
        throwsArgumentError,
      );
      await expectLater(
        identifyKey.execute(<double>[double.nan, 0, 0]),
        throwsArgumentError,
      );
      expect(scorer.calls, 0);
    });

    test('reports an empty catalog without calling the scorer', () async {
      final result = await createIdentifyKey().execute(<double>[1, 0, 0]);
      expect(result.status, MatchStatus.emptyCatalog);
      expect(result.candidates, isEmpty);
      expect(scorer.calls, 0);
    });

    test(
      'reports profiles that have no embedding for the active pipeline',
      () async {
        seedProfile(1, pipelineId: 'other', vector: const <double>[1, 0, 0]);
        seedProfile(2, pipelineId: 'other', vector: const <double>[1, 0, 0]);
        seedProfile(3, dimensions: 4, vector: const <double>[1, 0, 0, 0]);

        final result = await createIdentifyKey().execute(<double>[1, 0, 0]);
        expect(result.status, MatchStatus.reEnrollmentRequired);
        expect(result.catalogCount, 3);
        expect(result.searchableCount, 0);
        expect(result.candidates, isEmpty);
        expect(scorer.calls, 0);
      },
    );

    test('pages through embeddings and merges ranked candidates', () async {
      seedProfile(1, vector: const <double>[1, 0, 0]);
      seedProfile(2, vector: const <double>[0, 1, 0]);
      seedProfile(3, vector: const <double>[0.6, 0.8, 0]);
      seedProfile(4, vector: const <double>[1, 0, 0]);
      seedProfile(1, pipelineId: 'other', vector: const <double>[0, 0, 1]);

      final result = await createIdentifyKey(
        pageSize: 2,
      ).execute(<double>[1, 0, 0]);
      expect(result.status, MatchStatus.noConfidentMatch);
      expect(result.catalogCount, 4);
      expect(result.searchableCount, 4);
      expect(
        result.candidates.map((candidate) => candidate.profile.id).toList(),
        <int>[1, 4, 3, 2],
      );
      expect(result.candidates[0].score, closeTo(1.0, 1e-12));
      expect(result.candidates[2].score, closeTo(0.6, 1e-12));
      expect(scorer.calls, 2);
      expect(scorer.seen.map((item) => item.id).toSet(), <int>{1, 2, 3, 4});
      expect(scorer.seen.every((item) => item.vector.length == 3), isTrue);
    });

    test('caps candidates at the policy maximum', () async {
      for (var id = 1; id <= 7; id++) {
        seedProfile(id, vector: const <double>[1, 0, 0]);
      }
      final result = await createIdentifyKey(
        pageSize: 3,
      ).execute(<double>[1, 0, 0]);
      expect(result.candidates, hasLength(5));
      expect(
        result.candidates.map((candidate) => candidate.profile.id).toList(),
        <int>[1, 2, 3, 4, 5],
      );
      expect(scorer.calls, 3);
    });
  });
}
