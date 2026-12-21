import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/app_dependencies.dart';
import 'package:offline_key_identifier/app/settings_controller.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/scan_history_entry.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/features/settings/settings_screen.dart';
import 'package:offline_key_identifier/l10n/app_strings.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';
import 'package:offline_key_identifier/services/security/app_lock_service.dart';

import '../support/fakes.dart';

class _MemoryStore implements SecureValueStore {
  final Map<String, String> values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String value) async => values[key] = value;
  @override
  Future<void> delete(String key) async => values.remove(key);
}

class _FakeBiometrics implements BiometricAuthenticator {
  bool available = false;
  bool succeeds = true;
  @override
  Future<bool> isAvailable() async => available;
  @override
  Future<bool> authenticate(String reason) async => succeeds;
}

class _Harness {
  _Harness() {
    repository = FakeKeyProfileRepository();
    history = FakeScanHistoryRepository();
    settings = SettingsController(repository: repository);
    lockService = AppLockService(
      store: store,
      biometrics: biometrics,
      iterations: 10,
    );
    final scorer = FakeVectorScorer();
    dependencies = AppDependencies(
      repository: repository,
      preprocessor: FakeImagePreprocessor(
        PreprocessSuccess(testProcessedImage()),
      ),
      extractor: FakeEmbeddingExtractor(
        dimensions: PipelineContract.dimensions,
      ),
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
      scanHistoryRepository: history,
      createCamera: () => FakeCameraCapture(),
      dispose: () async {},
      settings: settings,
      lockService: lockService,
    );
  }

  final _MemoryStore store = _MemoryStore();
  final _FakeBiometrics biometrics = _FakeBiometrics();
  late final FakeKeyProfileRepository repository;
  late final FakeScanHistoryRepository history;
  late final SettingsController settings;
  late final AppLockService lockService;
  late final AppDependencies dependencies;
  ExportBytesCallback? exportBytes;
  ImportBytesCallback? importBytes;
  int dataChanged = 0;

  Future<void> pump(
    WidgetTester tester, {
    AppDependencies? dependencies,
  }) async {
    await settings.load();
    await tester.pumpWidget(
      ListenableBuilder(
        listenable: settings,
        builder: (BuildContext context, Widget? child) => MaterialApp(
          locale: settings.locale ?? const Locale('es'),
          supportedLocales: AppStrings.supportedLocales,
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            AppStringsDelegate(),
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SettingsScreen(
            dependencies: dependencies ?? this.dependencies,
            settings: settings,
            lockService: lockService,
            exportBytes: exportBytes,
            importBytes: importBytes,
            onDataChanged: () => dataChanged++,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

AppDependencies _withDimplePipeline(_Harness h) {
  final scorer = FakeVectorScorer();
  return AppDependencies(
    repository: h.repository,
    preprocessor: FakeImagePreprocessor(
      PreprocessSuccess(testProcessedImage()),
    ),
    extractor: FakeEmbeddingExtractor(dimensions: PipelineContract.dimensions),
    scorer: scorer,
    identifyKey: IdentifyKey(
      repository: h.repository,
      scorer: scorer,
      policy: const MatchDecisionPolicy(),
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
    ),
    enrollKey: EnrollKey(
      repository: h.repository,
      policy: const EnrollmentPolicy(),
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
    ),
    scanHistoryRepository: h.history,
    createCamera: () => FakeCameraCapture(),
    dispose: () async {},
    settings: h.settings,
    lockService: h.lockService,
    dimplePreprocessor: FakeImagePreprocessor(
      PreprocessSuccess(testProcessedImage()),
    ),
    dimpleExtractor: FakeEmbeddingExtractor(
      dimensions: PipelineContract.dimpleDimensions,
    ),
    dimpleIdentifyKey: IdentifyKey(
      repository: h.repository,
      scorer: scorer,
      policy: const MatchDecisionPolicy(thresholds: MatchThresholds.dimple),
      pipelineId: PipelineContract.dimplePipelineId,
      dimensions: PipelineContract.dimpleDimensions,
    ),
    dimpleEnrollKey: EnrollKey(
      repository: h.repository,
      policy: const EnrollmentPolicy(
        thresholds: EnrollmentThresholds(minPairwiseSimilarity: 0.45),
      ),
      pipelineId: PipelineContract.dimplePipelineId,
      dimensions: PipelineContract.dimpleDimensions,
    ),
  );
}

List<double> _unit() => <double>[
  1.0,
  ...List<double>.filled(PipelineContract.dimensions - 1, 0.0),
];

Future<KeyProfile> _seedKey(FakeKeyProfileRepository repository) {
  return repository.saveProfileWithReferences(
    profile: const KeyProfile(
      keywayCode: 'CASA',
      createdAtMs: 1,
      updatedAtMs: 1,
    ),
    pipelineId: PipelineContract.pipelineId,
    dimensions: PipelineContract.dimensions,
    centroid: _unit(),
    references: <List<double>>[_unit(), _unit()],
  );
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('settings layout fits a narrow phone without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final h = _Harness();
    await h.pump(tester);
    expect(
      find.byKey(const ValueKey<String>('settings-theme-control')),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('settings-delete-all')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('enables the PIN lock and verifies before disabling it', (
    tester,
  ) async {
    final h = _Harness();
    await h.pump(tester);

    await tester.tap(
      find.byKey(const ValueKey<String>('settings-lock-switch')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey<String>('pin-setup-first')),
      findsOneWidget,
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('pin-setup-first')),
      '123456',
    );
    await tester.enterText(
      find.byKey(const ValueKey<String>('pin-setup-second')),
      '123456',
    );
    await tester.tap(find.byKey(const ValueKey<String>('pin-setup-save')));
    await tester.pumpAndSettle();
    expect(h.settings.lockEnabled, isTrue);
    expect(await h.lockService.hasPin(), isTrue);
    expect(
      find.byKey(const ValueKey<String>('settings-change-pin')),
      findsOneWidget,
    );

    // Disabling requires the current PIN.
    await tester.tap(
      find.byKey(const ValueKey<String>('settings-lock-switch')),
    );
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('pin-verify-field')),
      '000000',
    );
    await tester.tap(find.byKey(const ValueKey<String>('pin-verify-ok')));
    await tester.pumpAndSettle();
    expect(find.text('PIN incorrecto. Inténtalo de nuevo.'), findsOneWidget);
    expect(h.settings.lockEnabled, isTrue);

    await tester.enterText(
      find.byKey(const ValueKey<String>('pin-verify-field')),
      '123456',
    );
    await tester.tap(find.byKey(const ValueKey<String>('pin-verify-ok')));
    await tester.pumpAndSettle();
    expect(h.settings.lockEnabled, isFalse);
  });

  testWidgets('delete all data requires typing BORRAR and keeps settings', (
    tester,
  ) async {
    final h = _Harness();
    await _seedKey(h.repository);
    await h.history.add(
      ScanHistoryEntry(
        createdAtMs: 1100,
        kind: ScanHistoryKind.identify,
        pipelineId: 'pipeline',
        thumbnailJpeg: Uint8List.fromList(<int>[1, 2, 3]),
      ),
      nowMs: 1200,
    );
    await h.settings.setTheme(AppThemePreference.dark);
    await h.pump(tester);

    await _scrollTo(
      tester,
      find.byKey(const ValueKey<String>('settings-delete-all')),
    );
    await tester.tap(find.byKey(const ValueKey<String>('settings-delete-all')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey<String>('delete-all-confirm-field')),
      'NO',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('confirm-delete-all-data')),
    );
    await tester.pumpAndSettle();
    expect(h.repository.profiles, hasLength(1));

    await tester.enterText(
      find.byKey(const ValueKey<String>('delete-all-confirm-field')),
      'BORRAR',
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('confirm-delete-all-data')),
    );
    await tester.pumpAndSettle();
    expect(h.repository.profiles, isEmpty);
    expect(h.history.entries, isEmpty);
    expect(h.dataChanged, 1);
    expect(h.settings.theme, AppThemePreference.dark);
  });

  testWidgets('beta features toggle is off by default and persists', (
    tester,
  ) async {
    final h = _Harness();
    final dependencies = _withDimplePipeline(h);
    await h.pump(tester, dependencies: dependencies);
    final switchFinder = find.byKey(
      const ValueKey<String>('settings-beta-switch'),
    );
    await _scrollTo(tester, switchFinder);
    expect(h.settings.betaFeaturesEnabled, isFalse);
    expect(dependencies.showDimpleFeatures, isFalse);

    await tester.tap(switchFinder);
    await tester.pumpAndSettle();
    expect(h.settings.betaFeaturesEnabled, isTrue);
    expect(dependencies.showDimpleFeatures, isTrue);
    expect(
      h.repository.appSettings[SettingsController.betaFeaturesKey],
      'true',
    );
  });

  testWidgets('language switches the settings screen to English', (
    tester,
  ) async {
    final h = _Harness();
    await h.pump(tester);
    expect(find.text('Configuración'), findsOneWidget);
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();
    expect(h.settings.language, AppLanguagePreference.en);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);
  });

  testWidgets('export and import callbacks round-trip the catalog', (
    tester,
  ) async {
    final h = _Harness();
    await _seedKey(h.repository);
    Uint8List? exported;
    h.exportBytes = (String name, Uint8List bytes) async {
      exported = bytes;
      return true;
    };
    h.importBytes = () async => exported;
    await h.pump(tester);

    await _scrollTo(
      tester,
      find.byKey(const ValueKey<String>('settings-export-backup')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('settings-export-backup')),
    );
    await tester.pumpAndSettle();
    expect(exported, isNotNull);

    await h.repository.deleteAllCatalogData();
    await _scrollTo(
      tester,
      find.byKey(const ValueKey<String>('settings-import-backup')),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('settings-import-backup')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(const ValueKey<String>('confirm-import-backup')),
    );
    await tester.pumpAndSettle();
    expect(h.repository.profiles, hasLength(1));
    expect(h.dataChanged, 1);
  });
}
