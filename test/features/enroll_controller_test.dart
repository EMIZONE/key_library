import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/models/key_type.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/features/catalog/enroll_controller.dart';
import 'package:offline_key_identifier/services/matching/dimple_comparator.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

import '../support/fakes.dart';

List<double> _axis(int index, int dimensions) {
  return <double>[for (var i = 0; i < dimensions; i++) i == index ? 1.0 : 0.0];
}

List<double> _at(double degrees) {
  final radians = degrees * math.pi / 180.0;
  return <double>[math.cos(radians), math.sin(radians)];
}

void main() {
  test(
    'dimple enrollment blocks keeping a shot that barely resembles the key',
    () {
      List<double> block(
        int startRow,
        int startCol,
        int rowCount,
        int colCount,
      ) {
        final values = List<double>.filled(
          PipelineContract.dimpleDimensions,
          0.0,
        );
        final cells = rowCount * colCount;
        for (var r = startRow; r < startRow + rowCount; r++) {
          for (var c = startCol; c < startCol + colCount; c++) {
            values[r * PipelineContract.dimpleGridColumns + c] =
                1 / math.sqrt(cells);
          }
        }
        return values;
      }

      final repository = FakeKeyProfileRepository();
      final controller = EnrollController(
        enrollKey: EnrollKey(
          repository: repository,
          policy: const EnrollmentPolicy(
            thresholds: EnrollmentThresholds(minPairwiseSimilarity: 0.45),
            comparator: DimpleComparator(),
          ),
          pipelineId: PipelineContract.dimplePipelineId,
          dimensions: PipelineContract.dimpleDimensions,
        ),
        dimensions: PipelineContract.dimpleDimensions,
        keyType: KeyType.dimple,
      );
      addTearDown(controller.dispose);
      // A solid 8x8 block versus a 2x2 patch inside it: cosine 0.25.
      expect(controller.addSample(block(20, 8, 8, 8)), isTrue);
      expect(controller.addSample(block(22, 10, 2, 2)), isFalse);
      expect(controller.sampleCount, 1);
      expect(controller.lastRejectionIssue, CaptureIssue.inconsistentCaptures);
      expect(controller.lastRejectionSimilarity, lessThan(0.30));
      // The UI must not offer "Keep shot" for such a weak candidate.
      expect(controller.canForceLastRejection, isFalse);
      // A 2x5 patch gives cosine 0.395: above the old 0.30 guard, but still
      // below the dimple enrollment threshold (0.45), so forcing stays blocked.
      expect(controller.addSample(block(22, 10, 2, 5)), isFalse);
      expect(controller.lastRejectionSimilarity, greaterThan(0.30));
      expect(controller.lastRejectionSimilarity, lessThan(0.45));
      expect(controller.canForceLastRejection, isFalse);
    },
  );

  test('keeps accepted shots when a new candidate is inconsistent', () async {
    final repository = FakeKeyProfileRepository();
    final controller = EnrollController(
      enrollKey: EnrollKey(
        repository: repository,
        policy: const EnrollmentPolicy(),
        pipelineId: 'pipeline',
        dimensions: 4,
      ),
      dimensions: 4,
    );
    addTearDown(controller.dispose);

    expect(controller.addSample(_axis(0, 4)), isTrue);
    expect(controller.sampleCount, 1);

    // Orthogonal sample is declined, but the first shot stays.
    expect(controller.addSample(_axis(1, 4)), isFalse);
    expect(controller.sampleCount, 1);
    expect(controller.message, contains('se conservaron'));

    expect(controller.addSample(_axis(0, 4)), isTrue);
    expect(controller.sampleCount, 2);
    expect(controller.canSave, isTrue);

    final saved = await controller.save(keywayCode: 'KW-1', notes: '');
    expect(saved, isNotNull);
    expect(repository.profiles, hasLength(1));
  });

  test('a rejected third shot does not erase the first two', () {
    final repository = FakeKeyProfileRepository();
    final controller = EnrollController(
      enrollKey: EnrollKey(
        repository: repository,
        policy: const EnrollmentPolicy(),
        pipelineId: 'pipeline',
        dimensions: 4,
      ),
      dimensions: 4,
    );
    addTearDown(controller.dispose);

    expect(controller.addSample(_axis(0, 4)), isTrue);
    expect(controller.addSample(_axis(0, 4)), isTrue);
    expect(controller.sampleCount, 2);
    expect(controller.addSample(_axis(3, 4)), isFalse);
    expect(controller.sampleCount, 2);
    expect(controller.canSave, isTrue);
  });

  test('appends new shots to saved references up to the maximum of five', () {
    final repository = FakeKeyProfileRepository();
    final controller = EnrollController(
      enrollKey: EnrollKey(
        repository: repository,
        policy: const EnrollmentPolicy(),
        pipelineId: 'pipeline',
        dimensions: 4,
      ),
      dimensions: 4,
      initialSamples: <List<double>>[_axis(0, 4), _axis(0, 4), _axis(0, 4)],
    );
    addTearDown(controller.dispose);
    expect(controller.sampleCount, 3);
    expect(controller.initialSampleCount, 3);
    expect(controller.canCaptureMore, isTrue);

    expect(controller.addSample(_axis(0, 4)), isTrue);
    expect(controller.addSample(_axis(0, 4)), isTrue);
    expect(controller.sampleCount, 5);
    expect(controller.canCaptureMore, isFalse);
    expect(controller.addSample(_axis(0, 4)), isFalse);
    expect(controller.sampleCount, 5);

    // Discarding this session's shots never touches loaded references.
    controller.clearNewSamples();
    expect(controller.sampleCount, 3);
    expect(controller.initialSampleCount, 3);
    controller.removeLast();
    expect(controller.sampleCount, 3);
    expect(controller.addSample(_axis(0, 4)), isTrue);
    expect(controller.sampleCount, 4);
    controller.removeLast();
    expect(controller.sampleCount, 3);
  });

  test('accepts a varied fifth shot and saves all five references', () async {
    final repository = FakeKeyProfileRepository();
    final controller = EnrollController(
      enrollKey: EnrollKey(
        repository: repository,
        policy: const EnrollmentPolicy(),
        pipelineId: 'pipeline',
        dimensions: 2,
      ),
      dimensions: 2,
    );
    addTearDown(controller.dispose);

    // Shot 5 is ~0.59 to shot 2 but consistent with the other references and
    // the centroid, which the old all-pairs rule wrongly rejected.
    final samples = <List<double>>[
      _at(0),
      _at(34),
      _at(-10),
      _at(10),
      _at(-20),
    ];
    for (var i = 0; i < samples.length; i++) {
      expect(
        controller.addSample(samples[i]),
        isTrue,
        reason: 'shot ${i + 1}: ${controller.message}',
      );
      expect(controller.sampleCount, i + 1);
    }
    expect(controller.canCaptureMore, isFalse);
    expect(controller.lastAcceptanceNote, isNull);
    expect(controller.addSample(_at(-20)), isFalse);
    expect(controller.sampleCount, 5);

    final saved = await controller.save(keywayCode: 'KW-FIVE', notes: '');
    expect(saved, isNotNull);
    expect(repository.profiles, hasLength(1));
    final embedding = repository.embeddings[1]!['pipeline']!;
    expect(embedding.sampleCount, 5);
    final refs = repository.referenceSamples[1]!['pipeline']!;
    expect(refs, hasLength(5));

    await controller.save(keywayCode: 'KW-FIVE', notes: '');
    // A duplicate save while not busy is allowed, but should remain five.
    expect(repository.referenceSamples[1]!['pipeline'], hasLength(5));
  });

  test(
    'duplicate shots are accepted with a non-blocking similar-angle note',
    () {
      final repository = FakeKeyProfileRepository();
      final controller = EnrollController(
        enrollKey: EnrollKey(
          repository: repository,
          policy: const EnrollmentPolicy(),
          pipelineId: 'pipeline',
          dimensions: 4,
        ),
        dimensions: 4,
      );
      addTearDown(controller.dispose);

      expect(controller.addSample(_axis(0, 4)), isTrue);
      expect(controller.lastAcceptanceNote, isNull);
      expect(controller.addSample(_axis(0, 4)), isTrue);
      expect(controller.sampleCount, 2);
      expect(controller.lastAcceptanceNote, 'Capturada ✓ · Ángulo similar');
      expect(controller.message, isNull);
    },
  );

  test('rejects an unrelated fifth shot and reports the enrollment issue', () {
    final repository = FakeKeyProfileRepository();
    final controller = EnrollController(
      enrollKey: EnrollKey(
        repository: repository,
        policy: const EnrollmentPolicy(),
        pipelineId: 'pipeline',
        dimensions: 2,
      ),
      dimensions: 2,
    );
    addTearDown(controller.dispose);

    for (final sample in <List<double>>[_at(0), _at(34), _at(-10), _at(10)]) {
      expect(controller.addSample(sample), isTrue);
    }
    expect(controller.addSample(_at(120)), isFalse);
    expect(controller.sampleCount, 4);
    expect(controller.lastRejectionIssue, CaptureIssue.inconsistentCaptures);
    expect(controller.message, contains('se conservaron'));
  });

  test(
    'user can keep a lower-similarity shot and still save the key',
    () async {
      final repository = FakeKeyProfileRepository();
      final controller = EnrollController(
        enrollKey: EnrollKey(
          repository: repository,
          policy: const EnrollmentPolicy(),
          pipelineId: 'pipeline',
          dimensions: 4,
        ),
        dimensions: 4,
      );
      addTearDown(controller.dispose);

      expect(controller.addSample(_axis(0, 4)), isTrue);
      // A clearly different direction is normally refused.
      expect(controller.addSample(_axis(1, 4)), isFalse);
      expect(controller.sampleCount, 1);
      // Teeth keys keep the unrestricted "keep shot" override.
      expect(controller.canForceLastRejection, isTrue);
      // The explicit user override keeps it as the second reference.
      expect(controller.addSample(_axis(1, 4), force: true), isTrue);
      expect(controller.sampleCount, 2);
      expect(controller.lastAcceptanceNote, 'Capturada ✓ · Conservada');

      final saved = await controller.save(keywayCode: 'KW-KEPT', notes: '');
      expect(saved, isNotNull);
      expect(repository.referenceSamples[1]!['pipeline'], hasLength(2));
    },
  );

  test('reports unreadable descriptors separately from mismatched shots', () {
    final repository = FakeKeyProfileRepository();
    final controller = EnrollController(
      enrollKey: EnrollKey(
        repository: repository,
        policy: const EnrollmentPolicy(),
        pipelineId: 'pipeline',
        dimensions: 2,
      ),
      dimensions: 2,
    );
    addTearDown(controller.dispose);

    expect(controller.addSample(const <double>[1, 0, 0]), isFalse);
    expect(controller.sampleCount, 0);
    expect(controller.lastRejectionIssue, CaptureIssue.degenerateEmbedding);
    expect(controller.message, contains('tamaño inesperado'));
  });

  test('saves a reference photo for each captured sample', () async {
    final repository = FakeKeyProfileRepository();
    final controller = EnrollController(
      enrollKey: EnrollKey(
        repository: repository,
        policy: const EnrollmentPolicy(),
        pipelineId: 'pipeline',
        dimensions: 4,
      ),
      dimensions: 4,
    );
    addTearDown(controller.dispose);

    expect(
      controller.addSample(
        _axis(0, 4),
        thumbnailJpeg: Uint8List.fromList(<int>[1, 2]),
        diagnosticJpeg: Uint8List.fromList(<int>[9]),
      ),
      isTrue,
    );
    expect(
      controller.addSample(
        _axis(0, 4),
        thumbnailJpeg: Uint8List.fromList(<int>[3, 4]),
      ),
      isTrue,
    );
    final saved = await controller.save(keywayCode: 'KW-PHOTO', notes: '');
    expect(saved, isNotNull);
    final photos = repository.referencePhotos[saved!.id]!['pipeline']!;
    expect(photos, hasLength(2));
    expect(photos[0].sampleIndex, 0);
    expect(photos[0].thumbnailJpeg, <int>[1, 2]);
    expect(photos[0].diagnosticJpeg, <int>[9]);
    expect(photos[1].sampleIndex, 1);
    expect(photos[1].thumbnailJpeg, <int>[3, 4]);
  });
}
