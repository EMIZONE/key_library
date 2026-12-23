import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_region.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/key_type.dart';
import 'package:offline_key_identifier/domain/models/reference_library_item.dart';
import 'package:offline_key_identifier/domain/models/scan_history_entry.dart';
import 'package:offline_key_identifier/services/backup/backup_service.dart';

import '../../support/fakes.dart';

List<double> _unit(int index, [int dims = 4]) => <double>[
  for (var i = 0; i < dims; i++) i == index ? 1.0 : 0.0,
];

void main() {
  test(
    'export and import restore keys, keyrings, photos and history',
    () async {
      final source = FakeKeyProfileRepository();
      final sourceHistory = FakeScanHistoryRepository();
      final saved = await source.saveProfileWithReferences(
        profile: const KeyProfile(
          keywayCode: 'CASA',
          manufacturer: 'Marca',
          notes: 'puerta',
          colorValue: 0xFFE53935,
          keyType: KeyType.dimple,
          createdAtMs: 100,
          updatedAtMs: 100,
        ),
        pipelineId: 'pipeline',
        dimensions: 4,
        centroid: _unit(0),
        references: <List<double>>[_unit(0), _unit(1)],
        referencePhotos: <ReferencePhotoData>[
          ReferencePhotoData(
            sampleIndex: 0,
            createdAtMs: 50,
            thumbnailJpeg: Uint8List.fromList(<int>[1, 2, 3]),
            diagnosticJpeg: Uint8List.fromList(<int>[9, 8]),
          ),
        ],
      );
      final ring = await source.createKeyring(
        name: 'Hogar',
        colorValue: 0xFF1E88E5,
      );
      await source.setProfileKeyrings(saved.id!, <int>{ring.id!});
      await sourceHistory.add(
        ScanHistoryEntry(
          createdAtMs: 500,
          kind: ScanHistoryKind.identify,
          profileId: saved.id,
          keywayCode: 'CASA',
          resultLabel: 'Mejor coincidencia',
          similarity: 0.9,
          pipelineId: 'pipeline',
          thumbnailJpeg: Uint8List.fromList(<int>[4, 5, 6]),
          diagnosticJpeg: Uint8List.fromList(<int>[7, 8]),
        ),
        nowMs: 500,
      );

      final service = BackupService(
        repository: source,
        historyRepository: sourceHistory,
      );
      final bytes = await service.exportBackupBytes();
      expect(bytes.sublist(0, 2), <int>[0x1f, 0x8b], reason: 'gzip header');

      final target = FakeKeyProfileRepository();
      final targetHistory = FakeScanHistoryRepository();
      final restored = await BackupService(
        repository: target,
        historyRepository: targetHistory,
      ).importBackupBytes(bytes);

      expect(restored.profiles, 1);
      expect(restored.keyrings, 1);
      expect(restored.history, 1);
      final profile = target.profiles[saved.id!]!;
      expect(profile.keywayCode, 'CASA');
      expect(profile.manufacturer, 'Marca');
      expect(profile.notes, 'puerta');
      expect(profile.colorValue, 0xFFE53935);
      expect(profile.keyType, KeyType.dimple);
      expect(target.keyrings[ring.id!]!.name, 'Hogar');
      expect(target.keyrings[ring.id!]!.colorValue, 0xFF1E88E5);
      expect(target.profileKeyrings[saved.id], <int>{ring.id!});
      expect(target.embeddings[saved.id]!['pipeline']!.vector, _unit(0));
      expect(target.embeddings[saved.id]!['pipeline']!.sampleCount, 2);
      expect(target.referenceSamples[saved.id]!['pipeline'], <List<double>>[
        _unit(0),
        _unit(1),
      ]);
      expect(
        target.referencePhotos[saved.id]!['pipeline']!.single.thumbnailJpeg,
        <int>[1, 2, 3],
      );
      expect(targetHistory.entries.single.keywayCode, 'CASA');
      expect(targetHistory.entries.single.thumbnailJpeg, <int>[4, 5, 6]);
      expect(targetHistory.entries.single.similarity, 0.9);
    },
  );

  test('export and import round-trip high-quality originals', () async {
    final source = FakeKeyProfileRepository();
    final saved = await source.saveProfileWithReferences(
      profile: const KeyProfile(
        keywayCode: 'ORIG',
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
      pipelineId: 'pipeline',
      dimensions: 4,
      centroid: _unit(0),
      references: <List<double>>[_unit(0), _unit(0)],
      referenceOriginals: <ReferenceOriginalData>[
        ReferenceOriginalData(
          sampleIndex: 0,
          jpegBytes: Uint8List.fromList(<int>[10, 20, 30, 40]),
          width: 1920,
          height: 1080,
          captureRegion: const CaptureRegion.centeredSquare(0.86),
          createdAtMs: 20,
        ),
      ],
    );
    final service = BackupService(
      repository: source,
      historyRepository: FakeScanHistoryRepository(),
    );
    final bytes = await service.exportBackupBytes();
    final target = FakeKeyProfileRepository();
    await BackupService(
      repository: target,
      historyRepository: FakeScanHistoryRepository(),
    ).importBackupBytes(bytes);
    final originals = await target.readReferenceOriginals(saved.id!);
    expect(originals, hasLength(1));
    expect(originals.single.jpegBytes, <int>[10, 20, 30, 40]);
    expect(originals.single.width, 1920);
    expect(originals.single.height, 1080);
    expect(originals.single.captureRegion?.width, closeTo(0.86, 1e-9));
  });

  test(
    'rejects corrupt or unrelated files without touching existing data',
    () async {
      final repository = FakeKeyProfileRepository();
      final history = FakeScanHistoryRepository();
      await repository.saveProfileWithReferences(
        profile: const KeyProfile(
          keywayCode: 'CASA',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: 'pipeline',
        dimensions: 4,
        centroid: _unit(0),
        references: <List<double>>[_unit(0), _unit(0)],
      );
      final service = BackupService(
        repository: repository,
        historyRepository: history,
      );
      await expectLater(
        service.importBackupBytes(Uint8List.fromList(<int>[1, 2, 3])),
        throwsA(isA<FormatException>()),
      );
      expect(repository.profiles, hasLength(1));

      final wrong = gzip.encode('{"format":"other","version":1}'.codeUnits);
      await expectLater(
        service.importBackupBytes(Uint8List.fromList(wrong)),
        throwsA(isA<FormatException>()),
      );
      expect(repository.profiles, hasLength(1));
    },
  );
}
