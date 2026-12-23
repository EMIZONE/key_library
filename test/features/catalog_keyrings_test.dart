import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/app_dependencies.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/key_type.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/features/catalog/catalog_controller.dart';
import 'package:offline_key_identifier/features/catalog/catalog_screen.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

import '../support/fakes.dart';

List<double> _unitOf(int dimensions) => <double>[
  1.0,
  ...List<double>.filled(dimensions - 1, 0.0),
];

List<double> _unit() => _unitOf(PipelineContract.dimensions);

AppDependencies _dependencies(FakeKeyProfileRepository repository) {
  final camera = FakeCameraCapture();
  final preprocessor = FakeImagePreprocessor(
    PreprocessSuccess(testProcessedImage()),
  );
  final extractor = FakeEmbeddingExtractor(
    dimensions: PipelineContract.dimensions,
    vector: _unit(),
  );
  final scorer = FakeVectorScorer();
  return AppDependencies(
    repository: repository,
    preprocessor: preprocessor,
    extractor: extractor,
    scorer: scorer,
    identifyKey: IdentifyKey(
      repository: repository,
      scorer: scorer,
      policy: const MatchDecisionPolicy(),
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
    ),
    enrollKey: EnrollKey(
      repository: repository,
      policy: const EnrollmentPolicy(),
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
    ),
    scanHistoryRepository: FakeScanHistoryRepository(),
    createCamera: () => camera,
    dispose: () async {},
  );
}

Future<KeyProfile> _saveKey(
  FakeKeyProfileRepository repository,
  String code, {
  int? colorValue,
}) {
  return repository.saveProfileWithReferences(
    profile: KeyProfile(
      keywayCode: code,
      notes: '',
      colorValue: colorValue,
      createdAtMs: 1,
      updatedAtMs: 1,
    ),
    pipelineId: PipelineContract.pipelineId,
    dimensions: PipelineContract.dimensions,
    centroid: _unit(),
    references: <List<double>>[_unit(), _unit()],
  );
}

void main() {
  test(
    'dimple keys are checked against the dimple pipeline, not teeth',
    () async {
      final repository = FakeKeyProfileRepository();
      await repository.saveProfileWithReferences(
        profile: const KeyProfile(
          keywayCode: 'DIENTES',
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: PipelineContract.pipelineId,
        dimensions: PipelineContract.dimensions,
        centroid: _unit(),
        references: <List<double>>[_unit(), _unit()],
      );
      final dimple = await repository.saveProfileWithReferences(
        profile: const KeyProfile(
          keywayCode: 'PUNTOS',
          keyType: KeyType.dimple,
          createdAtMs: 1,
          updatedAtMs: 1,
        ),
        pipelineId: PipelineContract.dimplePipelineId,
        dimensions: PipelineContract.dimpleDimensions,
        centroid: _unitOf(PipelineContract.dimpleDimensions),
        references: <List<double>>[
          _unitOf(PipelineContract.dimpleDimensions),
          _unitOf(PipelineContract.dimpleDimensions),
        ],
      );
      final controller = CatalogController(repository: repository);
      await controller.load();
      expect(controller.missingEmbeddingCount, 0);
      expect(controller.profiles.map((p) => p.keywayCode), contains('PUNTOS'));
      expect(
        await repository.hasEmbedding(
          dimple.id!,
          pipelineId: PipelineContract.dimplePipelineId,
          dimensions: PipelineContract.dimpleDimensions,
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'groups keys under collapsible keyring sections and shows unassigned keys',
    (tester) async {
      final repository = FakeKeyProfileRepository();
      final home = await _saveKey(repository, 'CASA');
      final car = await _saveKey(repository, 'COCHE');
      final loose = await _saveKey(repository, 'SUELTA');
      final casa = await repository.createKeyring(
        name: 'Casa',
        colorValue: 0xFF1E88E5,
      );
      final trabajo = await repository.createKeyring(name: 'Trabajo');
      await repository.setProfileKeyrings(home.id!, <int>{
        casa.id!,
        trabajo.id!,
      });
      await repository.setProfileKeyrings(car.id!, <int>{casa.id!});

      await tester.pumpWidget(
        MaterialApp(
          home: CatalogScreen(dependencies: _dependencies(repository)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Catálogo de llaves'), findsOneWidget);
      expect(find.text('Casa'), findsOneWidget);
      expect(find.text('Trabajo'), findsOneWidget);
      expect(find.text('Sin llavero'), findsOneWidget);
      // Keyrings start collapsed; the unassigned section starts expanded.
      expect(find.text('CASA'), findsNothing);
      expect(find.text('COCHE'), findsNothing);
      expect(find.text('SUELTA'), findsOneWidget);
      expect(find.text('2 llaves'), findsOneWidget);
      expect(find.text('1 llave'), findsNWidgets(2));
      expect(find.byIcon(Icons.expand_more), findsNothing);

      await tester.tap(
        find.byKey(ValueKey<String>('keyring-section-${casa.id}-header')),
      );
      await tester.pumpAndSettle();
      // Expanding Casa reveals its keys; Trabajo is still collapsed.
      expect(find.text('CASA'), findsOneWidget);
      expect(find.text('COCHE'), findsOneWidget);
      expect(find.text('SUELTA'), findsOneWidget);

      await tester.tap(
        find.byKey(ValueKey<String>('keyring-section-${trabajo.id}-header')),
      );
      await tester.pumpAndSettle();
      // The home key belongs to both keyrings, so it now appears twice.
      expect(find.text('CASA'), findsNWidgets(2));

      await tester.tap(
        find.byKey(ValueKey<String>('keyring-section-${casa.id}-header')),
      );
      await tester.pumpAndSettle();
      expect(find.text('CASA'), findsOneWidget);
      expect(find.text('COCHE'), findsNothing);
      expect(find.text('SUELTA'), findsOneWidget);
      expect(loose.id, isNotNull);
    },
  );

  testWidgets(
    'plus button offers Llave and Llavero and creates a coloured llavero',
    (tester) async {
      final repository = FakeKeyProfileRepository();
      await _saveKey(repository, 'CASA');
      await tester.pumpWidget(
        MaterialApp(
          home: CatalogScreen(dependencies: _dependencies(repository)),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const ValueKey<String>('add-catalog-button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey<String>('add-key-option')),
        findsOneWidget,
      );
      expect(find.text('Llave'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('add-keyring-option')),
        findsOneWidget,
      );
      expect(find.text('Llavero'), findsOneWidget);
      expect(find.text('¿Qué quieres añadir?'), findsOneWidget);

      await tester.tap(
        find.byKey(const ValueKey<String>('add-keyring-option')),
      );
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey<String>('keyring-name-field')),
        'Casa',
      );
      await tester.tap(
        find.byKey(const ValueKey<String>('keyring-color-azul')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey<String>('keyring-edit-save')));
      await tester.pumpAndSettle();

      expect(repository.keyrings.values.single.name, 'Casa');
      expect(repository.keyrings.values.single.colorValue, 0xFF1E88E5);
      expect(find.text('Casa'), findsOneWidget);
      expect(find.text('Llavero «Casa» creado.'), findsOneWidget);
    },
  );

  testWidgets('tocar fuera del buscador le quita el foco', (tester) async {
    final repository = FakeKeyProfileRepository();
    await _saveKey(repository, 'CASA');
    await tester.pumpWidget(
      MaterialApp(home: CatalogScreen(dependencies: _dependencies(repository))),
    );
    await tester.pumpAndSettle();

    final search = find.byKey(const ValueKey<String>('catalog-search-field'));
    final editable = tester.widget<EditableText>(
      find.descendant(of: search, matching: find.byType(EditableText)),
    );
    await tester.tap(search);
    await tester.pump();
    expect(editable.focusNode.hasFocus, isTrue);

    await tester.tap(find.text('Catálogo de llaves'));
    await tester.pump();
    expect(editable.focusNode.hasFocus, isFalse);
  });

  testWidgets('search filters keys and auto-expands matching sections', (
    tester,
  ) async {
    final repository = FakeKeyProfileRepository();
    final home = await _saveKey(repository, 'CASA');
    await _saveKey(repository, 'COCHE');
    final casa = await repository.createKeyring(name: 'Hogar');
    await repository.setProfileKeyrings(home.id!, <int>{casa.id!});
    await tester.pumpWidget(
      MaterialApp(home: CatalogScreen(dependencies: _dependencies(repository))),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey<String>('catalog-search-field')),
      'coche',
    );
    await tester.pumpAndSettle();
    expect(find.text('COCHE'), findsOneWidget);
    expect(find.text('CASA'), findsNothing);
    expect(find.text('Hogar'), findsNothing);
    expect(find.text('Sin llavero'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey<String>('catalog-search-field')),
      'hogar',
    );
    await tester.pumpAndSettle();
    expect(find.text('Hogar'), findsOneWidget);
    expect(find.text('CASA'), findsOneWidget);
    expect(find.text('COCHE'), findsNothing);
  });

  testWidgets('quick key menu changes colour and keyrings', (tester) async {
    final repository = FakeKeyProfileRepository();
    final home = await _saveKey(repository, 'CASA');
    final casa = await repository.createKeyring(name: 'Casa');
    await tester.pumpWidget(
      MaterialApp(home: CatalogScreen(dependencies: _dependencies(repository))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey<String>('key-menu-${home.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Color…'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('color-choice-verde')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('color-picker-save')));
    await tester.pumpAndSettle();
    expect(repository.profiles[home.id]!.colorValue, 0xFF43A047);

    await tester.tap(find.byKey(ValueKey<String>('key-menu-${home.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Llaveros…'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey<String>('keyring-chip-${casa.id}')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey<String>('keyring-multi-save')));
    await tester.pumpAndSettle();
    expect(repository.profileKeyrings[home.id], <int>{casa.id!});
    expect(find.text('Casa'), findsOneWidget);
  });

  testWidgets(
    'long press drag moves a key between keyrings asking copy or move',
    (tester) async {
      final repository = FakeKeyProfileRepository();
      final home = await _saveKey(repository, 'CASA');
      final car = await _saveKey(repository, 'COCHE');
      final casa = await repository.createKeyring(name: 'Casa');
      final trabajo = await repository.createKeyring(name: 'Trabajo');
      await repository.setProfileKeyrings(home.id!, <int>{casa.id!});
      await repository.setProfileKeyrings(car.id!, <int>{trabajo.id!});

      await tester.pumpWidget(
        MaterialApp(
          home: CatalogScreen(dependencies: _dependencies(repository)),
        ),
      );
      await tester.pumpAndSettle();
      final trabajoHeader = find.byKey(
        ValueKey<String>('keyring-section-${trabajo.id}-header'),
      );
      final casaHeader = find.byKey(
        ValueKey<String>('keyring-section-${casa.id}-header'),
      );
      await tester.tap(casaHeader);
      await tester.pumpAndSettle();
      await tester.tap(trabajoHeader);
      await tester.pumpAndSettle();

      Future<void> dragKeyTo(Finder key, Finder target) async {
        final gesture = await tester.startGesture(tester.getCenter(key));
        await tester.pump(const Duration(milliseconds: 700));
        await gesture.moveTo(tester.getCenter(target));
        await tester.pump(const Duration(milliseconds: 120));
        await gesture.up();
        await tester.pumpAndSettle();
      }

      final homeTile = find.byKey(ValueKey<String>('catalog-key-${home.id}'));
      await dragKeyTo(homeTile, trabajoHeader);
      expect(
        find.byKey(const ValueKey<String>('key-transfer-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('key-transfer-copy')));
      await tester.pumpAndSettle();
      expect(repository.profileKeyrings[home.id], <int>{casa.id!, trabajo.id!});
      expect(find.text('CASA'), findsNWidgets(2));

      final homeInCasa = find
          .byKey(ValueKey<String>('catalog-key-${home.id}'))
          .first;
      await dragKeyTo(homeInCasa, trabajoHeader);
      expect(
        find.byKey(const ValueKey<String>('key-transfer-dialog')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('key-transfer-move')));
      await tester.pumpAndSettle();
      expect(repository.profileKeyrings[home.id], <int>{trabajo.id!});
      expect(casaHeader, findsOneWidget);
    },
  );

  testWidgets(
    'long press drag adds an unassigned key to a keyring and reorders keyrings',
    (tester) async {
      final repository = FakeKeyProfileRepository();
      final loose = await _saveKey(repository, 'SUELTA');
      final casa = await repository.createKeyring(name: 'Casa');
      final trabajo = await repository.createKeyring(name: 'Trabajo');
      await tester.pumpWidget(
        MaterialApp(
          home: CatalogScreen(dependencies: _dependencies(repository)),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> drag(Finder source, Finder target) async {
        final gesture = await tester.startGesture(tester.getCenter(source));
        await tester.pump(const Duration(milliseconds: 700));
        await gesture.moveTo(tester.getCenter(target));
        await tester.pump(const Duration(milliseconds: 120));
        await gesture.up();
        await tester.pumpAndSettle();
      }

      final looseTile = find.byKey(ValueKey<String>('catalog-key-${loose.id}'));
      final casaHeader = find.byKey(
        ValueKey<String>('keyring-section-${casa.id}-header'),
      );
      await drag(looseTile, casaHeader);
      expect(
        find.byKey(const ValueKey<String>('key-transfer-dialog')),
        findsNothing,
      );
      expect(repository.profileKeyrings[loose.id], <int>{casa.id!});
      // The keyring stays collapsed until its header is tapped.
      expect(find.text('SUELTA'), findsNothing);
      await tester.tap(casaHeader);
      await tester.pumpAndSettle();
      expect(find.text('SUELTA'), findsOneWidget);

      final trabajoHeader = find.byKey(
        ValueKey<String>('keyring-section-${trabajo.id}-header'),
      );
      await drag(trabajoHeader, casaHeader);
      final ordered = await repository.listKeyrings();
      expect(ordered.map((k) => k.name).toList(), <String>['Trabajo', 'Casa']);
      expect(ordered.first.id, trabajo.id);
    },
  );

  testWidgets('deleting a key can be undone before the timer deletes it', (
    tester,
  ) async {
    final repository = FakeKeyProfileRepository();
    final home = await _saveKey(repository, 'CASA');
    await tester.pumpWidget(
      MaterialApp(home: CatalogScreen(dependencies: _dependencies(repository))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(ValueKey<String>('key-menu-${home.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('confirm-delete-key')));
    await tester.pumpAndSettle();

    expect(find.text('CASA'), findsNothing);
    expect(repository.profiles, hasLength(1));
    expect(find.text('Deshacer'), findsOneWidget);

    await tester.tap(find.text('Deshacer'));
    await tester.pumpAndSettle();
    expect(find.text('CASA'), findsOneWidget);
    expect(repository.profiles, hasLength(1));

    // Deleting again and letting the undo window expire removes it for good.
    await tester.tap(find.byKey(ValueKey<String>('key-menu-${home.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('confirm-delete-key')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(repository.profiles, isEmpty);
    expect(find.text('CASA'), findsNothing);
  });
}
