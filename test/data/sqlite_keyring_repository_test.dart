import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/data/repositories/sqlite_key_profile_repository.dart';
import 'package:offline_key_identifier/data/sqlite/app_database.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';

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

  Future<KeyProfile> saveKey(String code, {int? colorValue}) {
    return repository.saveProfileWithReferences(
      profile: KeyProfile(
        keywayCode: code,
        notes: '',
        colorValue: colorValue,
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
      pipelineId: 'pipeline',
      dimensions: 3,
      centroid: axis(0),
      references: <List<double>>[axis(0), axis(0)],
    );
  }

  test(
    'creates, renames, recolours and deletes keyrings without deleting keys',
    () async {
      final home = await saveKey('CASA', colorValue: 0xFFE53935);
      final car = await saveKey('COCHE');
      final casa = await repository.createKeyring(
        name: '  Casa  ',
        colorValue: 0xFF1E88E5,
      );
      final trabajo = await repository.createKeyring(name: 'Trabajo');
      expect(casa.name, 'Casa');
      expect(casa.colorValue, 0xFF1E88E5);
      expect((await repository.listKeyrings()).map((k) => k.name), <String>[
        'Casa',
        'Trabajo',
      ]);

      final renamed = await repository.updateKeyring(
        casa.copyWith(name: 'Hogar', colorValue: 0xFF43A047),
      );
      expect(renamed.name, 'Hogar');
      expect(renamed.colorValue, 0xFF43A047);

      await repository.setProfileKeyrings(home.id!, <int>{
        casa.id!,
        trabajo.id!,
      });
      await repository.setProfileKeyrings(car.id!, <int>{casa.id!});
      final all = await repository.readAllProfileKeyrings();
      expect(all[home.id], <int>{casa.id!, trabajo.id!});
      expect(all[car.id], <int>{casa.id!});
      expect(await repository.readProfileKeyrings(home.id!), <int>{
        casa.id!,
        trabajo.id!,
      });

      // Key colour persists through metadata updates.
      final updated = await repository.updateProfileMetadata(
        home.copyWith(colorValue: 0xFF8E24AA),
      );
      expect(updated.colorValue, 0xFF8E24AA);
      expect((await repository.getProfile(home.id!))!.colorValue, 0xFF8E24AA);

      await repository.deleteKeyring(casa.id!);
      expect((await repository.listKeyrings()).map((k) => k.id), <int?>[
        trabajo.id,
      ]);
      expect(await repository.readProfileKeyrings(home.id!), <int>{
        trabajo.id!,
      });
      expect(await repository.readProfileKeyrings(car.id!), isEmpty);
      // Keys survive deleting a keyring and also lose stale memberships.
      expect(await repository.getProfile(home.id!), isNotNull);
      expect(await repository.getProfile(car.id!), isNotNull);

      await repository.setProfileKeyrings(car.id!, <int>{trabajo.id!});
      await repository.deleteProfile(car.id!);
      expect(await repository.readProfileKeyrings(home.id!), <int>{
        trabajo.id!,
      });
      expect(await repository.readAllProfileKeyrings(), <int, Set<int>>{
        home.id!: <int>{trabajo.id!},
      });
    },
  );

  test('rejects empty keyring names and updates empty memberships', () async {
    await expectLater(
      repository.createKeyring(name: '   '),
      throwsA(isA<ArgumentError>()),
    );
    final key = await saveKey('KW');
    expect(await repository.readProfileKeyrings(key.id!), isEmpty);
    final ring = await repository.createKeyring(name: 'Anillo');
    await repository.setProfileKeyrings(key.id!, <int>{ring.id!});
    await repository.setProfileKeyrings(key.id!, const <int>{});
    expect(await repository.readProfileKeyrings(key.id!), isEmpty);
    expect(await repository.readAllProfileKeyrings(), isEmpty);
    expect(await repository.listKeyrings(), hasLength(1));
  });
}
