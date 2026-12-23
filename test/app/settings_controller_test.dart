import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/settings_controller.dart';

import '../support/fakes.dart';

void main() {
  test(
    'settings default to system theme/language and persist changes',
    () async {
      final repository = FakeKeyProfileRepository();
      final controller = SettingsController(repository: repository);
      await controller.load();
      expect(controller.themeMode, ThemeMode.system);
      expect(controller.locale, const Locale('es'));
      expect(controller.language, AppLanguagePreference.es);
      expect(controller.lockEnabled, isFalse);
      expect(controller.biometricEnabled, isFalse);
      expect(controller.betaFeaturesEnabled, isFalse);
      expect(controller.autoCaptureEnabled, isTrue);

      await controller.setTheme(AppThemePreference.dark);
      await controller.setLanguage(AppLanguagePreference.en);
      await controller.setLockEnabled(true);
      await controller.setBiometricEnabled(true);
      await controller.setBetaFeaturesEnabled(true);
      await controller.setAutoCaptureEnabled(false);
      expect(controller.themeMode, ThemeMode.dark);
      expect(controller.locale, const Locale('en'));
      expect(controller.lockEnabled, isTrue);
      expect(controller.biometricEnabled, isTrue);
      expect(controller.betaFeaturesEnabled, isTrue);
      expect(controller.autoCaptureEnabled, isFalse);

      // Disabling the lock also disables biometrics.
      await controller.setLockEnabled(false);
      expect(controller.lockEnabled, isFalse);
      expect(controller.biometricEnabled, isFalse);

      final reloaded = SettingsController(repository: repository);
      await reloaded.load();
      expect(reloaded.theme, AppThemePreference.dark);
      expect(reloaded.language, AppLanguagePreference.en);
      expect(reloaded.lockEnabled, isFalse);
      expect(reloaded.biometricEnabled, isFalse);
      expect(reloaded.betaFeaturesEnabled, isTrue);
      expect(reloaded.autoCaptureEnabled, isFalse);
    },
  );
}
