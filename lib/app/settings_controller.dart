import 'package:material_ui/material_ui.dart';

import '../domain/ports/key_profile_repository.dart';

enum AppThemePreference { system, light, dark }

enum AppLanguagePreference { system, es, en }

/// Applies and persists non-sensitive preferences: theme, language and the
/// lock flags. PIN material never lives here (see AppLockService).
class SettingsController extends ChangeNotifier {
  SettingsController({required KeyProfileRepository repository})
    : _repository = repository;

  static const String themeKey = 'theme_mode';
  static const String languageKey = 'language';
  static const String lockEnabledKey = 'lock_enabled';
  static const String biometricEnabledKey = 'biometric_enabled';
  static const String betaFeaturesKey = 'beta_features_enabled';
  static const String autoCaptureEnabledKey = 'auto_capture_enabled';

  final KeyProfileRepository _repository;

  AppThemePreference _theme = AppThemePreference.system;
  // Spanish is the default interface language; "Automático" is opt-in so the
  // app does not switch to English just because the phone system is en-US.
  AppLanguagePreference _language = AppLanguagePreference.es;
  bool _lockEnabled = false;
  bool _biometricEnabled = false;
  bool _betaFeaturesEnabled = false;
  bool _autoCaptureEnabled = true;
  bool _loaded = false;

  AppThemePreference get theme => _theme;

  AppLanguagePreference get language => _language;

  bool get lockEnabled => _lockEnabled;

  bool get biometricEnabled => _biometricEnabled;

  /// Whether experimental features such as dimple keys are exposed in the
  /// capture UI. Off by default so the beta mode is not so prominent.
  bool get betaFeaturesEnabled => _betaFeaturesEnabled;

  /// Whether the capture screen fires automatically when the frame is stable.
  /// Enabled by default and remembered across restarts.
  bool get autoCaptureEnabled => _autoCaptureEnabled;

  bool get loaded => _loaded;

  ThemeMode get themeMode => switch (_theme) {
    AppThemePreference.system => ThemeMode.system,
    AppThemePreference.light => ThemeMode.light,
    AppThemePreference.dark => ThemeMode.dark,
  };

  Locale? get locale => switch (_language) {
    AppLanguagePreference.system => null,
    AppLanguagePreference.es => const Locale('es'),
    AppLanguagePreference.en => const Locale('en'),
  };

  Future<void> load() async {
    try {
      final values = await _repository.readAppSettings();
      _theme = AppThemePreference.values.firstWhere(
        (value) => value.name == values[themeKey],
        orElse: () => AppThemePreference.system,
      );
      _language = AppLanguagePreference.values.firstWhere(
        (value) => value.name == values[languageKey],
        orElse: () => AppLanguagePreference.es,
      );
      _lockEnabled = values[lockEnabledKey] == 'true';
      _biometricEnabled = values[biometricEnabledKey] == 'true';
      _betaFeaturesEnabled = values[betaFeaturesKey] == 'true';
      _autoCaptureEnabled = values[autoCaptureEnabledKey] != 'false';
    } on Object {
      // Keep defaults when settings cannot be read.
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setTheme(AppThemePreference value) async {
    if (_theme == value) return;
    _theme = value;
    notifyListeners();
    await _save(themeKey, value.name);
  }

  Future<void> setLanguage(AppLanguagePreference value) async {
    if (_language == value) return;
    _language = value;
    notifyListeners();
    await _save(languageKey, value.name);
  }

  Future<void> setLockEnabled(bool value) async {
    if (_lockEnabled == value) return;
    _lockEnabled = value;
    if (!value) _biometricEnabled = false;
    notifyListeners();
    await _save(lockEnabledKey, '$value');
    if (!value) await _save(biometricEnabledKey, 'false');
  }

  Future<void> setBiometricEnabled(bool value) async {
    if (_biometricEnabled == value) return;
    _biometricEnabled = value;
    notifyListeners();
    await _save(biometricEnabledKey, '$value');
  }

  Future<void> setBetaFeaturesEnabled(bool value) async {
    if (_betaFeaturesEnabled == value) return;
    _betaFeaturesEnabled = value;
    notifyListeners();
    await _save(betaFeaturesKey, '$value');
  }

  Future<void> setAutoCaptureEnabled(bool value) async {
    if (_autoCaptureEnabled == value) return;
    _autoCaptureEnabled = value;
    notifyListeners();
    await _save(autoCaptureEnabledKey, '$value');
  }

  Future<void> _save(String key, String value) async {
    try {
      await _repository.writeAppSetting(key, value);
    } on Object {
      // Preference persistence is best-effort; the UI already reflects it.
    }
  }
}
