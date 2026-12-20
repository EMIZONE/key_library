import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/models/enrollment_result.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';

import '../support/fakes.dart';

void main() {
  group('EnrollmentPolicy', () {
    const policy = EnrollmentPolicy();

    test(
      'accepts two consistent samples and returns a normalized centroid',
      () {
        final result = policy.evaluate(
          samples: const <List<double>>[
            <double>[3, 4],
            <double>[3, 4],
          ],
          dimensions: 2,
        );
        expect(result, isA<EnrollmentAccepted>());
        final accepted = result as EnrollmentAccepted;
        expect(accepted.sampleCount, 2);
        expect(accepted.minPairwiseSimilarity, closeTo(1.0, 1e-12));
        expect(accepted.centroid[0], closeTo(0.6, 1e-12));
        expect(accepted.centroid[1], closeTo(0.8, 1e-12));
        expect(accepted.profile, isNull);
      },
    );

    test('accepts three samples at the configured similarity threshold', () {
      final result = policy.evaluate(
        samples: const <List<double>>[
          <double>[1, 0],
          <double>[1, 0],
          <double>[0.8, 0.6],
        ],
        dimensions: 2,
      );
      expect(result, isA<EnrollmentAccepted>());
      final accepted = result as EnrollmentAccepted;
      expect(accepted.sampleCount, 3);
      expect(accepted.minPairwiseSimilarity, closeTo(0.8, 1e-12));
      expect(accepted.centroid.length, 2);
      expect(accepted.centroid[0], greaterThan(0.9));
    });

    test('accepts two to five samples and rejects other counts', () {
      for (final count in <int>[0, 1, 6]) {
        final samples = <List<double>>[
          for (var i = 0; i < count; i++) const <double>[1, 0],
        ];
        final result = policy.evaluate(samples: samples, dimensions: 2);
        expect(result, isA<EnrollmentRejected>(), reason: 'count=$count');
        expect(
          (result as EnrollmentRejected).issue,
          CaptureIssue.inconsistentCaptures,
        );
      }
      for (final count in <int>[2, 3, 4, 5]) {
        final result = policy.evaluate(
          samples: <List<double>>[
            for (var i = 0; i < count; i++) const <double>[1, 0],
          ],
          dimensions: 2,
        );
        expect(result, isA<EnrollmentAccepted>(), reason: 'count=$count');
        final accepted = result as EnrollmentAccepted;
        expect(accepted.references, hasLength(count));
        expect(accepted.sampleCount, count);
      }
    });

    test('rejects mismatched dimensions, degenerate samples, and outliers', () {
      final wrongDims = policy.evaluate(
        samples: const <List<double>>[
          <double>[1, 0, 0],
          <double>[1, 0, 0],
        ],
        dimensions: 2,
      );
      expect(wrongDims, isA<EnrollmentRejected>());
      expect(
        (wrongDims as EnrollmentRejected).issue,
        CaptureIssue.degenerateEmbedding,
      );

      final zero = policy.evaluate(
        samples: const <List<double>>[
          <double>[0, 0],
          <double>[1, 0],
        ],
        dimensions: 2,
      );
      expect(zero, isA<EnrollmentRejected>());
      expect(
        (zero as EnrollmentRejected).issue,
        CaptureIssue.degenerateEmbedding,
      );

      final nonFinite = policy.evaluate(
        samples: const <List<double>>[
          <double>[double.nan, 0],
          <double>[1, 0],
        ],
        dimensions: 2,
      );
      expect(nonFinite, isA<EnrollmentRejected>());
      expect(
        (nonFinite as EnrollmentRejected).issue,
        CaptureIssue.degenerateEmbedding,
      );

      final inconsistent = policy.evaluate(
        samples: const <List<double>>[
          <double>[1, 0],
          <double>[0.6, 0.8],
        ],
        dimensions: 2,
      );
      expect(inconsistent, isA<EnrollmentRejected>());
      expect(
        (inconsistent as EnrollmentRejected).issue,
        CaptureIssue.inconsistentCaptures,
      );
    });

    test(
      'accepts a fifth shot even when one earlier reference is below threshold',
      () {
        List<double> at(double degrees) {
          final radians = degrees * math.pi / 180.0;
          return <double>[math.cos(radians), math.sin(radians)];
        }

        final samples = <List<double>>[
          at(0), // anchor
          at(34), // ~0.829 to anchor
          at(-10), // ~0.719 to shot 2, consistent with the group
          at(10),
          at(-20), // ~0.588 to shot 2, but consistent with the other four
        ];
        // Every incremental prefix must validate its newest shot.
        for (var count = 2; count <= samples.length; count++) {
          final result = policy.evaluate(
            samples: samples.sublist(0, count),
            dimensions: 2,
          );
          expect(
            result,
            isA<EnrollmentAccepted>(),
            reason:
                'count=$count rejected: '
                '${result is EnrollmentRejected ? '${result.issue} ${result.message} sim=${result.minPairwiseSimilarity} agree=${result.agreeingReferences}/${result.comparedReferences}' : ''}',
          );
          final accepted = result as EnrollmentAccepted;
          expect(accepted.references, hasLength(count));
          expect(accepted.references.last, isNotNull);
        }
        final allFive =
            policy.evaluate(samples: samples, dimensions: 2)
                as EnrollmentAccepted;
        expect(allFive.sampleCount, 5);
        expect(allFive.agreeingReferences, 3);
        expect(allFive.comparedReferences, 4);
        expect(allFive.bestReferenceSimilarity, greaterThan(0.98));
        final existing = samples.sublist(0, 4);
        final candidate = samples.last;
        final oldStyleMin = existing
            .map(
              (reference) =>
                  reference[0] * candidate[0] + reference[1] * candidate[1],
            )
            .reduce(math.min);
        expect(oldStyleMin, lessThan(0.80));
      },
    );

    test('still rejects a genuinely unrelated newest shot', () {
      final result = policy.evaluate(
        samples: const <List<double>>[
          <double>[1, 0],
          <double>[1, 0],
          <double>[1, 0],
          <double>[1, 0],
          <double>[0.6, 0.8],
        ],
        dimensions: 2,
      );
      expect(result, isA<EnrollmentRejected>());
      final rejected = result as EnrollmentRejected;
      expect(rejected.issue, CaptureIssue.inconsistentCaptures);
      expect(rejected.agreeingReferences, 0);
      expect(rejected.comparedReferences, 4);
      expect(rejected.bestReferenceSimilarity, lessThan(0.8));
    });

    test('never rejects duplicate shots for being too similar', () {
      final result = policy.evaluate(
        samples: const <List<double>>[
          <double>[1, 0],
          <double>[1, 0],
          <double>[1, 0],
          <double>[1, 0],
          <double>[1, 0],
        ],
        dimensions: 2,
      );
      expect(result, isA<EnrollmentAccepted>());
      final accepted = result as EnrollmentAccepted;
      expect(accepted.sampleCount, 5);
      expect(accepted.bestReferenceSimilarity, closeTo(1.0, 1e-12));
      expect(accepted.agreeingReferences, 4);
    });

    test('honors a custom pairwise similarity threshold', () {
      const strict = EnrollmentPolicy(
        thresholds: EnrollmentThresholds(minPairwiseSimilarity: 0.95),
      );
      final rejected = strict.evaluate(
        samples: const <List<double>>[
          <double>[1, 0],
          <double>[0.8, 0.6],
        ],
        dimensions: 2,
      );
      expect(rejected, isA<EnrollmentRejected>());
    });
  });

  group('EnrollKey', () {
    test(
      'saves the accepted centroid and returns the stored profile',
      () async {
        final repository = FakeKeyProfileRepository();
        final enrollKey = EnrollKey(
          repository: repository,
          policy: const EnrollmentPolicy(),
          pipelineId: 'pipeline',
          dimensions: 2,
        );
        final result = await enrollKey.execute(
          profile: const KeyProfile(
            keywayCode: 'KW-1',
            manufacturer: 'Acme',
            notes: 'note',
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
          samples: const <List<double>>[
            <double>[1, 0],
            <double>[1, 0],
          ],
        );
        expect(result, isA<EnrollmentAccepted>());
        final accepted = result as EnrollmentAccepted;
        expect(accepted.profile, isNotNull);
        expect(accepted.profile!.id, 1);
        expect(accepted.profile!.keywayCode, 'KW-1');
        expect(repository.profiles, hasLength(1));
        final embedding = repository.embeddings[1]!['pipeline']!;
        expect(embedding.dimensions, 2);
        expect(embedding.sampleCount, 2);
        expect(embedding.vector[0], closeTo(1.0, 1e-12));
        expect(embedding.vector[1], closeTo(0.0, 1e-12));
        expect(repository.referenceSamples[1]!['pipeline'], hasLength(2));
      },
    );

    test(
      'does not write to the repository when enrollment is rejected',
      () async {
        final repository = FakeKeyProfileRepository();
        final enrollKey = EnrollKey(
          repository: repository,
          policy: const EnrollmentPolicy(),
          pipelineId: 'pipeline',
          dimensions: 2,
        );
        final result = await enrollKey.execute(
          profile: const KeyProfile(
            keywayCode: 'KW-1',
            notes: '',
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
          samples: const <List<double>>[
            <double>[1, 0],
            <double>[0, 1],
          ],
        );
        expect(result, isA<EnrollmentRejected>());
        expect(
          (result as EnrollmentRejected).issue,
          CaptureIssue.inconsistentCaptures,
        );
        expect(repository.profiles, isEmpty);
        expect(repository.embeddings, isEmpty);
      },
    );
  });
}
