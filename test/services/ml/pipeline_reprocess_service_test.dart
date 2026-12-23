import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/models/capture_region.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/reference_library_item.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';
import 'package:offline_key_identifier/services/ml/pipeline_reprocess_service.dart';

import '../../support/fakes.dart';

List<double> _unit(int dimensions) => <double>[
  1.0,
  for (var i = 1; i < dimensions; i++) 0.0,
];

void main() {
  const dims = PipelineContract.dimensions;
  const region = CaptureRegion(left: 0.1, top: 0.2, width: 0.7, height: 0.6);

  EnrollKey enrollKeyFor(FakeKeyProfileRepository repository) => EnrollKey(
    repository: repository,
    policy: const EnrollmentPolicy(),
    pipelineId: PipelineContract.pipelineId,
    dimensions: dims,
  );

  Future<FakeKeyProfileRepository> seedOldProfile() async {
    final repository = FakeKeyProfileRepository();
    final unit = _unit(dims);
    await repository.saveProfileWithReferences(
      profile: const KeyProfile(
        keywayCode: 'OLD-1',
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
      pipelineId: 'key-blade-geometry-v12.p1',
      dimensions: dims,
      centroid: unit,
      references: <List<double>>[unit, unit],
      referenceOriginals: <ReferenceOriginalData>[
        ReferenceOriginalData(
          sampleIndex: 0,
          jpegBytes: Uint8List.fromList(<int>[1, 2, 3]),
          width: 100,
          height: 100,
          captureRegion: region,
          createdAtMs: 10,
        ),
        ReferenceOriginalData(
          sampleIndex: 1,
          jpegBytes: Uint8List.fromList(<int>[4, 5, 6]),
          width: 100,
          height: 100,
          captureRegion: region,
          createdAtMs: 11,
        ),
      ],
    );
    return repository;
  }

  test(
    're-scans stored originals into the active pipeline and keeps them',
    () async {
      final repository = await seedOldProfile();
      final preprocessor = FakeImagePreprocessor(
        PreprocessSuccess(
          testProcessedImage(),
          thumbnailJpeg: Uint8List.fromList(<int>[7]),
          originalJpeg: Uint8List.fromList(<int>[9]),
        ),
      );
      final extractor = FakeEmbeddingExtractor(dimensions: dims);
      final service = PipelineReprocessService(
        repository: repository,
        preprocessor: preprocessor,
        extractor: extractor,
        enrollKey: enrollKeyFor(repository),
      );

      final summary = await service.runIfNeeded();
      expect(summary.scanned, 1);
      expect(summary.migrated, 1);
      expect(summary.failed, 0);
      expect(preprocessor.calls, 2);
      expect(preprocessor.lastRegion, region);
      expect(extractor.embedCalls, 2);

      final id = repository.profiles.keys.single;
      expect(
        await repository.hasEmbedding(
          id,
          pipelineId: PipelineContract.pipelineId,
          dimensions: dims,
        ),
        isTrue,
      );
      expect(
        await repository.hasEmbedding(
          id,
          pipelineId: 'key-blade-geometry-v12.p1',
          dimensions: dims,
        ),
        isFalse,
      );
      final originals = await repository.readReferenceOriginals(id);
      expect(originals, hasLength(2));
      expect(originals.first.jpegBytes, <int>[1, 2, 3]);
      expect(originals.last.jpegBytes, <int>[4, 5, 6]);

      // Already-current profiles are skipped on subsequent runs.
      final second = await service.runIfNeeded();
      expect(second.scanned, 0);
      expect(second.migrated, 0);
    },
  );

  test('keeps old data and marks failed profiles for review', () async {
    final repository = await seedOldProfile();
    final preprocessor = FakeImagePreprocessor(
      PreprocessFailure(qualityWith(CaptureIssue.blurred)),
    );
    final service = PipelineReprocessService(
      repository: repository,
      preprocessor: preprocessor,
      extractor: FakeEmbeddingExtractor(dimensions: dims),
      enrollKey: enrollKeyFor(repository),
    );

    final first = await service.runIfNeeded();
    expect(first.scanned, 1);
    expect(first.migrated, 0);
    expect(first.failed, 1);

    final id = repository.profiles.keys.single;
    expect(
      await repository.hasEmbedding(
        id,
        pipelineId: PipelineContract.pipelineId,
        dimensions: dims,
      ),
      isFalse,
    );
    expect(
      await repository.hasEmbedding(
        id,
        pipelineId: 'key-blade-geometry-v12.p1',
        dimensions: dims,
      ),
      isTrue,
    );
    expect(await repository.readReferenceOriginals(id), hasLength(2));

    // Failed attempts are not retried on every launch.
    final second = await service.runIfNeeded();
    expect(second.scanned, 0);
    expect(second.failed, 0);
  });
}
