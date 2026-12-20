import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/data/repositories/sqlite_key_profile_repository.dart';
import 'package:offline_key_identifier/data/sqlite/app_database.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/reference_library_item.dart';

void main() {
  late KeyLibraryDatabase db;
  late SqliteKeyProfileRepository repository;

  setUp(() {
    db = KeyLibraryDatabase(NativeDatabase.memory());
    repository = SqliteKeyProfileRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  List<double> axis(int index) => <double>[
    for (var i = 0; i < 3; i++) i == index ? 1.0 : 0.0,
  ];

  Future<KeyProfile> save({
    int? id,
    required List<List<double>> references,
    required List<ReferencePhotoData> photos,
  }) {
    return repository.saveProfileWithReferences(
      profile: KeyProfile(
        id: id,
        keywayCode: 'KW-PHOTO',
        notes: '',
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
      pipelineId: 'pipeline',
      dimensions: 3,
      centroid: axis(0),
      references: references,
      referencePhotos: photos,
    );
  }

  test('stores one photo per reference sample index', () async {
    final saved = await save(
      references: <List<double>>[axis(0), axis(0)],
      photos: <ReferencePhotoData>[
        ReferencePhotoData(
          sampleIndex: 0,
          createdAtMs: 100,
          thumbnailJpeg: Uint8List.fromList(<int>[1, 2, 3]),
          diagnosticJpeg: Uint8List.fromList(<int>[9, 8]),
        ),
        ReferencePhotoData(
          sampleIndex: 1,
          createdAtMs: 200,
          thumbnailJpeg: Uint8List.fromList(<int>[4, 5]),
        ),
      ],
    );
    final library = await repository.readReferenceLibrary(
      profileId: saved.id!,
      pipelineId: 'pipeline',
      dimensions: 3,
    );
    expect(library, hasLength(2));
    expect(library[0].sampleIndex, 0);
    expect(library[0].thumbnailJpeg, <int>[1, 2, 3]);
    expect(library[0].diagnosticJpeg, <int>[9, 8]);
    expect(library[0].createdAtMs, 100);
    expect(library[0].vector, axis(0));
    expect(library[1].sampleIndex, 1);
    expect(library[1].thumbnailJpeg, <int>[4, 5]);
    expect(library[1].diagnosticJpeg, isNull);
    expect(library[1].createdAtMs, 200);
  });

  test('appending references keeps old photos and adds new ones', () async {
    final saved = await save(
      references: <List<double>>[axis(0), axis(0)],
      photos: <ReferencePhotoData>[
        ReferencePhotoData(
          sampleIndex: 0,
          createdAtMs: 10,
          thumbnailJpeg: Uint8List.fromList(<int>[1]),
        ),
        ReferencePhotoData(
          sampleIndex: 1,
          createdAtMs: 20,
          thumbnailJpeg: Uint8List.fromList(<int>[2]),
        ),
      ],
    );
    await save(
      id: saved.id,
      references: <List<double>>[axis(0), axis(0), axis(0)],
      photos: <ReferencePhotoData>[
        ReferencePhotoData(
          sampleIndex: 0,
          createdAtMs: 10,
          thumbnailJpeg: Uint8List.fromList(<int>[1]),
        ),
        ReferencePhotoData(
          sampleIndex: 1,
          createdAtMs: 20,
          thumbnailJpeg: Uint8List.fromList(<int>[2]),
        ),
        ReferencePhotoData(
          sampleIndex: 2,
          createdAtMs: 30,
          thumbnailJpeg: Uint8List.fromList(<int>[3]),
        ),
      ],
    );
    final library = await repository.readReferenceLibrary(
      profileId: saved.id!,
      pipelineId: 'pipeline',
      dimensions: 3,
    );
    expect(library.map((item) => item.sampleIndex), <int>[0, 1, 2]);
    expect(library[2].thumbnailJpeg, <int>[3]);
  });

  test(
    'replacing references replaces old photos and can omit a photo',
    () async {
      final saved = await save(
        references: <List<double>>[axis(0), axis(0)],
        photos: <ReferencePhotoData>[
          ReferencePhotoData(
            sampleIndex: 0,
            createdAtMs: 10,
            thumbnailJpeg: Uint8List.fromList(<int>[1]),
          ),
          ReferencePhotoData(
            sampleIndex: 1,
            createdAtMs: 20,
            thumbnailJpeg: Uint8List.fromList(<int>[2]),
          ),
        ],
      );
      await save(
        id: saved.id,
        references: <List<double>>[axis(0), axis(0)],
        photos: <ReferencePhotoData>[
          ReferencePhotoData(
            sampleIndex: 0,
            createdAtMs: 99,
            thumbnailJpeg: Uint8List.fromList(<int>[7, 7]),
          ),
        ],
      );
      final library = await repository.readReferenceLibrary(
        profileId: saved.id!,
        pipelineId: 'pipeline',
        dimensions: 3,
      );
      expect(library, hasLength(2));
      expect(library[0].thumbnailJpeg, <int>[7, 7]);
      expect(library[1].thumbnailJpeg, isNull);
      expect(await db.select(db.keyReferencePhotos).get(), hasLength(1));
    },
  );

  test(
    'rejects out-of-range photo index without touching stored photos',
    () async {
      final saved = await save(
        references: <List<double>>[axis(0), axis(0)],
        photos: <ReferencePhotoData>[
          ReferencePhotoData(
            sampleIndex: 0,
            createdAtMs: 10,
            thumbnailJpeg: Uint8List.fromList(<int>[1]),
          ),
        ],
      );
      await expectLater(
        save(
          id: saved.id,
          references: <List<double>>[axis(0), axis(0)],
          photos: <ReferencePhotoData>[
            ReferencePhotoData(
              sampleIndex: 3,
              createdAtMs: 10,
              thumbnailJpeg: Uint8List.fromList(<int>[1]),
            ),
          ],
        ),
        throwsArgumentError,
      );
      final library = await repository.readReferenceLibrary(
        profileId: saved.id!,
        pipelineId: 'pipeline',
        dimensions: 3,
      );
      expect(library[0].thumbnailJpeg, <int>[1]);
    },
  );

  test('deleting a profile removes its persistent reference photos', () async {
    final saved = await save(
      references: <List<double>>[axis(0), axis(0)],
      photos: <ReferencePhotoData>[
        ReferencePhotoData(
          sampleIndex: 0,
          createdAtMs: 10,
          thumbnailJpeg: Uint8List.fromList(<int>[1]),
        ),
      ],
    );
    expect(await db.select(db.keyReferencePhotos).get(), hasLength(1));
    await repository.deleteProfile(saved.id!);
    expect(await db.select(db.keyReferencePhotos).get(), isEmpty);
  });
}
