import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/app_dependencies.dart';
import '../../app/app_version.dart';
import '../../app/keyboard_dismiss.dart';
import '../../app/settings_controller.dart';
import '../../l10n/app_strings.dart';
import '../../services/backup/backup_service.dart';
import '../../services/debug_log.dart';
import '../../services/diagnostics.dart';
import '../../services/security/app_lock_service.dart';
import '../lock/lock_screen.dart';

typedef ExportBytesCallback =
    Future<bool> Function(String fileName, Uint8List bytes);
typedef ImportBytesCallback = Future<Uint8List?> Function();

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.dependencies,
    required this.settings,
    required this.lockService,
    this.onDataChanged,
    this.exportBytes,
    this.importBytes,
  });

  final AppDependencies dependencies;
  final SettingsController settings;
  final AppLockService lockService;
  final VoidCallback? onDataChanged;

  /// Test seams; by default the system file picker is used.
  final ExportBytesCallback? exportBytes;
  final ImportBytesCallback? importBytes;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _biometricAvailable = false;
  bool _hasPin = false;
  bool _busy = false;
  int _versionTaps = 0;

  /// Hidden diagnostics switch: seven taps on the version entry toggle the
  /// rotating diagnostic log in release builds.
  void _onVersionTap() {
    final s = AppStrings.of(context);
    if (kKeyDiagnostics) {
      _showMessage(s.t('Diagnóstico activo en desarrollo'));
      return;
    }
    _versionTaps++;
    if (_versionTaps < 7) return;
    _versionTaps = 0;
    final enabled = DebugLog.togglePersistent();
    _showMessage(
      s.t(enabled ? 'Diagnóstico activado' : 'Diagnóstico desactivado'),
    );
  }

  BackupService get _backup => BackupService(
    repository: widget.dependencies.repository,
    historyRepository: widget.dependencies.scanHistoryRepository,
  );

  @override
  void initState() {
    super.initState();
    unawaited(_loadCapabilities());
  }

  Future<void> _loadCapabilities() async {
    final available = await widget.lockService.isBiometricAvailable();
    final hasPin = await widget.lockService.hasPin();
    if (!mounted) return;
    setState(() {
      _biometricAvailable = available;
      _hasPin = hasPin;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleLock(bool enable) async {
    final s = AppStrings.of(context);
    if (enable) {
      var hasPin = await widget.lockService.hasPin();
      if (!hasPin) {
        final pin = await showPinSetupDialog(context);
        if (pin == null || !mounted) return;
        await widget.lockService.setPin(pin);
        hasPin = true;
      }
      await widget.settings.setLockEnabled(true);
      if (!mounted) return;
      setState(() => _hasPin = hasPin);
      _showMessage(s.t('Bloqueo activado. Se pedirá el PIN al abrir la app.'));
    } else {
      final verified = await showPinVerifyDialog(
        context,
        widget.lockService,
        allowBiometric: widget.settings.biometricEnabled,
      );
      if (!verified || !mounted) return;
      await widget.settings.setLockEnabled(false);
      _showMessage(s.t('Bloqueo desactivado.'));
    }
  }

  Future<void> _toggleBiometric(bool enable) async {
    final s = AppStrings.of(context);
    if (enable) {
      final ok = await widget.lockService.authenticateBiometric(
        s.t('Confirma tu huella o rostro'),
      );
      if (!ok || !mounted) {
        _showMessage(s.t('No se pudo verificar la biometría.'));
        return;
      }
      await widget.settings.setBiometricEnabled(true);
      _showMessage(s.t('Desbloqueo biométrico activado.'));
    } else {
      await widget.settings.setBiometricEnabled(false);
      _showMessage(s.t('Desbloqueo biométrico desactivado.'));
    }
  }

  Future<void> _changePin() async {
    final s = AppStrings.of(context);
    final verified = await showPinVerifyDialog(
      context,
      widget.lockService,
      allowBiometric: widget.settings.biometricEnabled,
    );
    if (!verified || !mounted) return;
    final pin = await showPinSetupDialog(context, title: s.t('Cambiar PIN'));
    if (pin == null || !mounted) return;
    await widget.lockService.setPin(pin);
    if (!mounted) return;
    setState(() => _hasPin = true);
    _showMessage(s.t('PIN actualizado.'));
  }

  Future<bool> _defaultExport(String fileName, Uint8List bytes) async {
    final uri = await FilePicker.saveFile(
      dialogTitle: AppStrings.of(context).t('Exportar copia de seguridad'),
      fileName: fileName,
      mimeType: 'application/gzip',
      bytes: bytes,
    );
    return uri != null;
  }

  Future<Uint8List?> _defaultImport() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const <String>['klbak'],
    );
    if (file == null) return null;
    return file.readAsBytes();
  }

  Future<void> _exportBackup() async {
    if (_busy) return;
    final s = AppStrings.of(context);
    setState(() => _busy = true);
    try {
      final bytes = await _backup.exportBackupBytes();
      final now = DateTime.now();
      String two(int value) => value.toString().padLeft(2, '0');
      final name =
          'key_library_${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}${two(now.minute)}.klbak';
      final exporter = widget.exportBytes ?? _defaultExport;
      final saved = await exporter(name, bytes);
      if (!mounted) return;
      if (saved) _showMessage(s.t('Copia de seguridad exportada.'));
    } on Object {
      if (mounted)
        _showMessage(s.t('No se pudo exportar la copia de seguridad.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importBackup() async {
    if (_busy) return;
    final s = AppStrings.of(context);
    setState(() => _busy = true);
    try {
      final importer = widget.importBytes ?? _defaultImport;
      final bytes = await importer();
      if (bytes == null || !mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: Text(s.t('¿Importar copia de seguridad?')),
          content: Text(
            s.t(
              'Se reemplazará todo el catálogo actual (llaves, llaveros, referencias, fotos e historial) por el contenido del archivo.',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('Cancelar')),
            ),
            FilledButton(
              key: const ValueKey<String>('confirm-import-backup'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(s.t('Importar y reemplazar')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      await _backup.importBackupBytes(bytes);
      widget.onDataChanged?.call();
      if (!mounted) return;
      _showMessage(s.t('Copia de seguridad importada.'));
    } on FormatException {
      if (mounted)
        _showMessage(s.t('El archivo de copia de seguridad no es válido.'));
    } on Object {
      if (mounted)
        _showMessage(s.t('No se pudo importar la copia de seguridad.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _deleteAllData() async {
    final s = AppStrings.of(context);
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        String? error;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            Future<void> submit() async {
              if (controller.text.trim().toUpperCase() != 'BORRAR') {
                setState(() => error = s.t('Escribe BORRAR para confirmar.'));
                return;
              }
              Navigator.of(dialogContext).pop(true);
            }

            return AlertDialog(
              title: Text(s.t('¿Borrar todos los datos?')),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      s.t(
                        'Esta acción elimina todas las llaves, llaveros, referencias, fotos e historial. No se puede deshacer. Escribe BORRAR para confirmar.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      key: const ValueKey<String>('delete-all-confirm-field'),
                      controller: controller,
                      onTapOutside: dismissKeyboardOnTapOutside,
                      textCapitalization: TextCapitalization.characters,
                      onChanged: (_) {
                        if (error != null) setState(() => error = null);
                      },
                      decoration: InputDecoration(
                        labelText: s.t('Escribe BORRAR'),
                        errorText: error,
                      ),
                    ),
                  ],
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(s.t('Cancelar')),
                ),
                FilledButton(
                  key: const ValueKey<String>('confirm-delete-all-data'),
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.error,
                    foregroundColor: Theme.of(context).colorScheme.onError,
                  ),
                  onPressed: submit,
                  child: Text(s.t('Borrar todo')),
                ),
              ],
            );
          },
        );
      },
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.dependencies.repository.deleteAllCatalogData();
      await widget.dependencies.scanHistoryRepository.clear();
      widget.onDataChanged?.call();
      if (mounted) _showMessage(s.t('Todos los datos fueron eliminados.'));
    } on Object {
      if (mounted) _showMessage(s.t('No se pudieron borrar los datos.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.settings,
      builder: (BuildContext context, Widget? child) {
        final s = AppStrings.of(context);
        final theme = Theme.of(context);
        final settings = widget.settings;
        return Scaffold(
          appBar: AppBar(title: Text(s.t('Configuración'))),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: <Widget>[
              _SectionTitle(title: s.t('Apariencia')),
              Card(
                child: Column(
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          s.t('Tema'),
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          key: const ValueKey<String>('settings-theme-control'),
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final entry
                                in <(AppThemePreference, IconData)>[
                                  (
                                    AppThemePreference.light,
                                    Icons.light_mode_outlined,
                                  ),
                                  (
                                    AppThemePreference.dark,
                                    Icons.dark_mode_outlined,
                                  ),
                                  (
                                    AppThemePreference.system,
                                    Icons.brightness_auto_outlined,
                                  ),
                                ])
                              ChoiceChip(
                                key: ValueKey<String>(
                                  'settings-theme-${entry.$1.name}',
                                ),
                                avatar: Icon(entry.$2, size: 18),
                                label: Text(
                                  s.t(switch (entry.$1) {
                                    AppThemePreference.light => 'Claro',
                                    AppThemePreference.dark => 'Oscuro',
                                    AppThemePreference.system => 'Automático',
                                  }),
                                ),
                                selected: settings.theme == entry.$1,
                                onSelected: (_) =>
                                    unawaited(settings.setTheme(entry.$1)),
                              ),
                          ],
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          s.t('Idioma'),
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Wrap(
                          key: const ValueKey<String>(
                            'settings-language-control',
                          ),
                          spacing: 8,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final entry
                                in <(AppLanguagePreference, String)>[
                                  (
                                    AppLanguagePreference.system,
                                    s.t('Automático'),
                                  ),
                                  (AppLanguagePreference.es, s.t('Español')),
                                  (AppLanguagePreference.en, 'English'),
                                ])
                              ChoiceChip(
                                key: ValueKey<String>(
                                  'settings-language-${entry.$1.name}',
                                ),
                                label: Text(entry.$2),
                                selected: settings.language == entry.$1,
                                onSelected: (_) =>
                                    unawaited(settings.setLanguage(entry.$1)),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              _SectionTitle(title: s.t('Seguridad')),
              Card(
                child: Column(
                  children: <Widget>[
                    SwitchListTile(
                      key: const ValueKey<String>('settings-lock-switch'),
                      secondary: const Icon(Icons.lock_outline),
                      title: Text(s.t('Bloqueo al abrir la app')),
                      subtitle: Text(
                        s.t(
                          'Pide un PIN de 6 dígitos o biometría cada vez que abres la aplicación.',
                        ),
                      ),
                      value: settings.lockEnabled,
                      onChanged: (bool value) => unawaited(_toggleLock(value)),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const ValueKey<String>('settings-biometric-switch'),
                      secondary: const Icon(Icons.fingerprint),
                      title: Text(s.t('Desbloqueo con huella o rostro')),
                      subtitle: Text(
                        _biometricAvailable
                            ? s.t(
                                'Usa la biometría del dispositivo como método rápido.',
                              )
                            : s.t(
                                'No disponible: configura una huella o rostro en el sistema.',
                              ),
                      ),
                      value:
                          settings.lockEnabled &&
                          settings.biometricEnabled &&
                          _biometricAvailable,
                      onChanged: settings.lockEnabled && _biometricAvailable
                          ? (bool value) => unawaited(_toggleBiometric(value))
                          : null,
                    ),
                    if (_hasPin) ...<Widget>[
                      const Divider(height: 1),
                      ListTile(
                        key: const ValueKey<String>('settings-change-pin'),
                        leading: const Icon(Icons.password_outlined),
                        title: Text(s.t('Cambiar PIN')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => unawaited(_changePin()),
                      ),
                    ],
                  ],
                ),
              ),
              _SectionTitle(title: s.t('Copia de seguridad')),
              Card(
                child: Column(
                  children: <Widget>[
                    ListTile(
                      key: const ValueKey<String>('settings-export-backup'),
                      leading: const Icon(Icons.upload_file_outlined),
                      title: Text(s.t('Exportar copia de seguridad')),
                      subtitle: Text(
                        s.t(
                          'Guarda llaves, llaveros, fotos e historial en un archivo .klbak.',
                        ),
                      ),
                      onTap: _busy ? null : () => unawaited(_exportBackup()),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      key: const ValueKey<String>('settings-import-backup'),
                      leading: const Icon(Icons.download_outlined),
                      title: Text(s.t('Importar copia de seguridad')),
                      subtitle: Text(
                        s.t(
                          'Reemplaza el catálogo actual por el archivo elegido.',
                        ),
                      ),
                      onTap: _busy ? null : () => unawaited(_importBackup()),
                    ),
                  ],
                ),
              ),
              _SectionTitle(title: s.t('Datos')),
              Card(
                child: ListTile(
                  key: const ValueKey<String>('settings-delete-all'),
                  leading: Icon(
                    Icons.delete_forever_outlined,
                    color: theme.colorScheme.error,
                  ),
                  title: Text(
                    s.t('Borrar todos los datos'),
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                  subtitle: Text(
                    s.t(
                      'Elimina catálogo, llaveros, fotos e historial. Conserva tema, idioma y bloqueo.',
                    ),
                  ),
                  onTap: () => unawaited(_deleteAllData()),
                ),
              ),
              if (widget.dependencies.hasDimplePipeline) ...<Widget>[
                _SectionTitle(title: s.t('Beta')),
                Card(
                  child: SwitchListTile(
                    key: const ValueKey<String>('settings-beta-switch'),
                    secondary: const Icon(Icons.science_outlined),
                    title: Text(s.t('Funciones beta')),
                    subtitle: Text(
                      s.t(
                        'Muestra las opciones experimentales, como las llaves de puntos (Beta).',
                      ),
                    ),
                    value: settings.betaFeaturesEnabled,
                    onChanged: (bool value) =>
                        unawaited(settings.setBetaFeaturesEnabled(value)),
                  ),
                ),
              ],
              _SectionTitle(title: s.t('Acerca de')),
              Card(
                child: ListTile(
                  key: const ValueKey<String>('settings-version'),
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Key Library'),
                  subtitle: Text(
                    s.tf(
                      'Versión {version} · Funciona sin conexión y guarda todo en este dispositivo.',
                      <String, Object?>{'version': AppVersion.display},
                    ),
                  ),
                  onTap: _onVersionTap,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 6),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
