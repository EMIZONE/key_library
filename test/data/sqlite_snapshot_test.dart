import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/data/repositories/sqlite_key_profile_repository.dart';
import 'package:offline_key_identifier/data/sqlite/app_database.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/reference_library_item.dart';

void main() {
  late KeyLibraryDatabaseHolder holder;
  late SqliteKeyProfileRepository repository;

  setUp(() {
    holder = KeyLibraryDatabaseHolder();
    repository = SqliteKeyProfileRepository(holder.db);
  });

  tearDown(() async {
    await holder.close();
  });

  test(
    'export, replace and clear preserve settings while wiping catalog',
    () async {
      final saved = await repository.saveProfileWithReferences(
        profile: const KeyProfile(
          keywayCode: 'CASA',
          notes: 'puerta',
          colorValue: 0xFF43A047,
          createdAtMs: 10,
          updatedAtMs: 20,
        ),
        pipelineId: 'pipeline',
        dimensions: 3,
        centroid: const <double>[1, 0, 0],
        references: const <List<double>>[
          <double>[1, 0, 0],
          <double>[0, 1, 0],
        ],
        referencePhotos: <ReferencePhotoData>[
          ReferencePhotoData(
            sampleIndex: 0,
            createdAtMs: 30,
            thumbnailJpeg: Uint8List.fromList(<int>[1, 2, 3]),
          ),
        ],
      );
      final ring = await repository.createKeyring(
        name: 'Hogar',
        colorValue: 0xFF1E88E5,
      );
      await repository.setProfileKeyrings(saved.id!, <int>{ring.id!});
      await repository.writeAppSetting('theme_mode', 'dark');

      final snapshot = await repository.exportCatalogSnapshot();
      expect(snapshot.profiles, hasLength(1));
      expect(snapshot.keyrings, hasLength(1));
      expect(snapshot.memberships[saved.id], <int>{ring.id!});
      expect(snapshot.embeddings.single.vector, <double>[1, 0, 0]);
      expect(snapshot.samples, hasLength(2));
      expect(snapshot.photos.single.thumbnailJpeg, <int>[1, 2, 3]);

      await repository.deleteAllCatalogData();
      expect(await repository.listProfiles(), isEmpty);
      expect(await repository.listKeyrings(), isEmpty);
      expect(
        await repository.readReferenceLibrary(
          profileId: saved.id!,
          pipelineId: 'pipeline',
          dimensions: 3,
        ),
        isEmpty,
      );
      // Settings survive a catalog wipe.
      expect((await repository.readAppSettings())['theme_mode'], 'dark');

      await repository.replaceCatalogSnapshot(snapshot);
      final restored = await repository.getProfile(saved.id!);
      expect(restored, isNotNull);
      expect(restored!.keywayCode, 'CASA');
      expect(restored.colorValue, 0xFF43A047);
      expect((await repository.listKeyrings()).single.name, 'Hogar');
      expect(await repository.readProfileKeyrings(saved.id!), <int>{ring.id!});
      final library = await repository.readReferenceLibrary(
        profileId: saved.id!,
        pipelineId: 'pipeline',
        dimensions: 3,
      );
      expect(library, hasLength(2));
      expect(library.first.thumbnailJpeg, <int>[1, 2, 3]);
    },
  );
}

class KeyLibraryDatabaseHolder {
  KeyLibraryDatabaseHolder() : db = _open();
  final KeyLibraryDatabase db;
  static KeyLibraryDatabase _open() =>
      KeyLibraryDatabase(NativeDatabase.memory());
  Future<void> close() => db.close();
}
