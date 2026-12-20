import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/match_result.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/features/identify/identify_controller.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';

import '../support/fakes.dart';

void main() {
  test(
    'keeps the scanned teeth profile only until the result is cleared',
    () async {
      final repository = FakeKeyProfileRepository();
      await repository.saveProfileWithReferences(
        profile: const KeyProfile(
          id: 1,
          keywayCode: 'KW-1',
          notes: '',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: 'pipeline',
        dimensions: 2,
        centroid: const <double>[1, 0],
        references: const <List<double>>[
          <double>[1, 0],
          <double>[1, 0],
        ],
      );
      final controller = IdentifyController(
        identifyKey: IdentifyKey(
          repository: repository,
          scorer: FakeVectorScorer(),
          policy: const MatchDecisionPolicy(),
          pipelineId: 'pipeline',
          dimensions: 2,
        ),
      );
      addTearDown(controller.dispose);

      final result = await controller.identify(const <double>[1, 0]);
      expect(result, isA<MatchResult>());
      expect(controller.queryProfile, isNotNull);
      expect(controller.queryProfile!.top, <double>[1]);
      expect(controller.queryProfile!.bottom, <double>[0]);
      expect(result!.topCandidate!.evidence, isNotNull);
      expect(result.topCandidate!.evidence!.references, hasLength(2));

      controller.clear();
      expect(controller.queryProfile, isNull);
      expect(controller.result, isNull);
    },
  );
}
