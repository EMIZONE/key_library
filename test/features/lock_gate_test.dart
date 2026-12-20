import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/settings_controller.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/features/lock/lock_screen.dart';
import 'package:offline_key_identifier/l10n/app_strings.dart';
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

class _LockHarness {
  _LockHarness() {
    repository = FakeKeyProfileRepository();
    history = FakeScanHistoryRepository();
    settings = SettingsController(repository: repository);
    lockService = AppLockService(
      store: _MemoryStore(),
      biometrics: _FakeBiometrics(),
      iterations: 10,
    );
  }

  late final FakeKeyProfileRepository repository;
  late final FakeScanHistoryRepository history;
  late final SettingsController settings;
  late final AppLockService lockService;

  Future<void> pump(WidgetTester tester) async {
    await settings.load();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('es'),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: const <LocalizationsDelegate<Object>>[
          AppStringsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: AppLockGate(
          settings: settings,
          lockService: lockService,
          repository: repository,
          historyRepository: history,
          child: const Scaffold(body: Center(child: Text('CONTENT'))),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

Future<void> _enterPin(WidgetTester tester, String pin) async {
  for (final digit in pin.split('')) {
    await tester.tap(find.byKey(ValueKey<String>('lock-key-$digit')));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('locks on startup and only accepts the configured PIN', (
    tester,
  ) async {
    final h = _LockHarness();
    await h.lockService.setPin('123456');
    await h.settings.setLockEnabled(true);
    await h.pump(tester);

    expect(find.byKey(const ValueKey<String>('lock-screen')), findsOneWidget);
    expect(find.text('CONTENT'), findsNothing);

    await _enterPin(tester, '000000');
    expect(find.byKey(const ValueKey<String>('lock-error')), findsOneWidget);
    expect(find.text('CONTENT'), findsNothing);

    await _enterPin(tester, '123456');
    expect(find.text('CONTENT'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('lock-screen')), findsNothing);
  });

  testWidgets('forgot PIN requires confirmation and erases catalog and PIN', (
    tester,
  ) async {
    final h = _LockHarness();
    await h.repository.saveProfileWithReferences(
      profile: const KeyProfile(
        keywayCode: 'CASA',
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
      pipelineId: 'p',
      dimensions: 2,
      centroid: const <double>[1, 0],
      references: const <List<double>>[
        <double>[1, 0],
        <double>[1, 0],
      ],
    );
    await h.lockService.setPin('123456');
    await h.settings.setLockEnabled(true);
    await h.pump(tester);

    await tester.tap(find.byKey(const ValueKey<String>('lock-forgot-pin')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey<String>('confirm-reset-app')));
    await tester.pumpAndSettle();

    expect(find.text('CONTENT'), findsOneWidget);
    expect(h.repository.profiles, isEmpty);
    expect(h.settings.lockEnabled, isFalse);
    expect(await h.lockService.hasPin(), isFalse);
  });
}
