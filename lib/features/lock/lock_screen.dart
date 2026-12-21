import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/keyboard_dismiss.dart';
import '../../app/motion.dart';
import '../../app/settings_controller.dart';
import '../../domain/ports/key_profile_repository.dart';
import '../../domain/ports/scan_history_repository.dart';
import '../../l10n/app_strings.dart';
import '../../services/security/app_lock_service.dart';

/// Wraps the app and asks for the PIN (or biometrics) once when the app is
/// opened, only when the user enabled the lock in Settings.
class AppLockGate extends StatefulWidget {
  const AppLockGate({
    super.key,
    required this.settings,
    required this.lockService,
    required this.repository,
    required this.historyRepository,
    required this.child,
  });

  final SettingsController settings;
  final AppLockService lockService;
  final KeyProfileRepository repository;
  final ScanHistoryRepository historyRepository;
  final Widget child;

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> {
  bool _checking = true;
  bool _locked = false;

  @override
  void initState() {
    super.initState();
    unawaited(_checkLock());
  }

  Future<void> _checkLock() async {
    var locked = false;
    try {
      if (widget.settings.lockEnabled) {
        locked = await widget.lockService.hasPin();
      }
    } on Object {
      locked = false;
    }
    if (!mounted) return;
    setState(() {
      _locked = locked;
      _checking = false;
    });
  }

  Future<void> _resetPinAndEraseData() async {
    try {
      await widget.repository.deleteAllCatalogData();
      await widget.historyRepository.clear();
    } on Object {
      // Data wipe is best effort; the PIN is cleared regardless.
    }
    await widget.lockService.clearPin();
    await widget.settings.setLockEnabled(false);
    if (!mounted) return;
    setState(() => _locked = false);
  }

  @override
  Widget build(BuildContext context) {
    final Widget child;
    if (_checking) {
      child = const Scaffold(
        key: ValueKey<String>('lock-checking'),
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (_locked) {
      child = LockScreen(
        key: const ValueKey<String>('lock-surface'),
        lockService: widget.lockService,
        biometricEnabled: widget.settings.biometricEnabled,
        onUnlocked: () => setState(() => _locked = false),
        onForgotPin: _resetPinAndEraseData,
      );
    } else {
      child = KeyedSubtree(
        key: const ValueKey<String>('app-content'),
        child: widget.child,
      );
    }
    return AnimatedSwitcher(
      duration: motionDuration(context, AppMotion.slow),
      switchInCurve: AppMotion.standard,
      switchOutCurve: AppMotion.exit,
      child: child,
    );
  }
}

class LockScreen extends StatefulWidget {
  const LockScreen({
    super.key,
    required this.lockService,
    required this.biometricEnabled,
    required this.onUnlocked,
    required this.onForgotPin,
  });

  final AppLockService lockService;
  final bool biometricEnabled;
  final VoidCallback onUnlocked;
  final Future<void> Function() onForgotPin;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen>
    with SingleTickerProviderStateMixin {
  String _digits = '';
  String? _error;
  bool _verifying = false;
  int _failedAttempts = 0;
  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: AppMotion.shake,
    );
    if (widget.biometricEnabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_biometric());
      });
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _biometric() async {
    if (_verifying) return;
    final ok = await widget.lockService.authenticateBiometric(
      AppStrings.of(context).t('Desbloquea Key Library'),
    );
    if (!mounted) return;
    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() {
        _error = 'No se pudo verificar la huella o el rostro. Usa tu PIN.';
      });
    }
  }

  Future<void> _append(String digit) async {
    if (_verifying || _digits.length >= 6) return;
    unawaited(HapticFeedback.selectionClick());
    final next = _digits + digit;
    setState(() {
      _digits = next;
      _error = null;
    });
    if (next.length == 6) {
      setState(() => _verifying = true);
      final ok = await widget.lockService.verifyPin(next);
      if (!mounted) return;
      if (ok) {
        widget.onUnlocked();
      } else {
        unawaited(HapticFeedback.heavyImpact());
        if (!reduceMotionOf(context)) _shakeController.forward(from: 0);
        _failedAttempts++;
        setState(() {
          _verifying = false;
          _digits = '';
          _error = _failedAttempts >= 5
              ? 'Demasiados intentos. Espera un momento antes de reintentar.'
              : 'PIN incorrecto. Inténtalo de nuevo.';
        });
        if (_failedAttempts >= 5) {
          await Future<void>.delayed(const Duration(seconds: 2));
          if (mounted) _failedAttempts = 0;
        }
      }
    }
  }

  void _backspace() {
    if (_verifying || _digits.isEmpty) return;
    setState(() => _digits = _digits.substring(0, _digits.length - 1));
  }

  Future<void> _forgotPin() async {
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(s.t('¿Olvidaste tu PIN?')),
        content: Text(
          s.t(
            'Por seguridad no se puede recuperar el PIN. Puedes restablecer la app borrando todos los datos del catálogo, las fotos y el historial. Esta acción no se puede deshacer.',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(s.t('Cancelar')),
          ),
          FilledButton(
            key: const ValueKey<String>('confirm-reset-app'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(s.t('Borrar datos y restablecer')),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.onForgotPin();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      key: const ValueKey<String>('lock-screen'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CircleAvatar(
                    radius: 34,
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      Icons.lock_outline,
                      size: 34,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    s.t('Introduce tu PIN'),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),
                  AnimatedBuilder(
                    animation: _shakeController,
                    builder: (BuildContext context, Widget? child) {
                      final t = _shakeController.value;
                      final dx = t == 0
                          ? 0.0
                          : math.sin(t * math.pi * 4) * 9 * (1 - t);
                      return Transform.translate(
                        offset: Offset(dx, 0),
                        child: child,
                      );
                    },
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        for (var i = 0; i < 6; i++)
                          AnimatedContainer(
                            duration: motionDuration(context, AppMotion.fast),
                            curve: AppMotion.standard,
                            margin: const EdgeInsets.symmetric(horizontal: 5),
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < _digits.length
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.surfaceContainerHighest,
                              border: Border.all(
                                color: theme.colorScheme.outlineVariant,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 36,
                    child: _error == null
                        ? null
                        : Center(
                            child: Text(
                              s.t(_error!),
                              key: const ValueKey<String>('lock-error'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                  ),
                  _PinKeypad(
                    onDigit: _append,
                    onBackspace: _backspace,
                    onBiometric: widget.biometricEnabled ? _biometric : null,
                    enabled: !_verifying,
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    key: const ValueKey<String>('lock-forgot-pin'),
                    onPressed: _forgotPin,
                    child: Text(s.t('¿Olvidaste tu PIN?')),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onBiometric,
    required this.enabled,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback? onBiometric;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, {VoidCallback? onTap, bool icon = false}) {
      return Padding(
        padding: const EdgeInsets.all(6),
        child: SizedBox(
          width: 76,
          height: 62,
          child: OutlinedButton(
            key: ValueKey<String>('lock-key-$label'),
            onPressed: enabled ? onTap : null,
            style: OutlinedButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              padding: EdgeInsets.zero,
            ),
            child: icon
                ? Icon(_backspaceIcon(label))
                : Text(
                    label,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            key('1', onTap: () => onDigit('1')),
            key('2', onTap: () => onDigit('2')),
            key('3', onTap: () => onDigit('3')),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            key('4', onTap: () => onDigit('4')),
            key('5', onTap: () => onDigit('5')),
            key('6', onTap: () => onDigit('6')),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            key('7', onTap: () => onDigit('7')),
            key('8', onTap: () => onDigit('8')),
            key('9', onTap: () => onDigit('9')),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (onBiometric != null)
              key('biometric', onTap: onBiometric, icon: true)
            else
              const SizedBox(width: 88, height: 74),
            key('0', onTap: () => onDigit('0')),
            key('backspace', onTap: onBackspace, icon: true),
          ],
        ),
      ],
    );
  }

  static IconData _backspaceIcon(String label) => switch (label) {
    'biometric' => Icons.fingerprint,
    _ => Icons.backspace_outlined,
  };
}

/// Two-step 6-digit PIN setup dialog. Returns null when cancelled.
Future<String?> showPinSetupDialog(BuildContext context, {String? title}) {
  final s = AppStrings.of(context);
  final first = TextEditingController();
  final second = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) {
      String? error;
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          void submit() {
            final a = first.text.trim();
            final b = second.text.trim();
            if (!AppLockService.isValidPin(a)) {
              setState(
                () => error = 'El PIN debe tener exactamente 6 dígitos.',
              );
              return;
            }
            if (a != b) {
              setState(() => error = 'Los dos PIN no coinciden.');
              return;
            }
            Navigator.of(dialogContext).pop(a);
          }

          return AlertDialog(
            title: Text(title ?? s.t('Crear PIN de 6 dígitos')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    key: const ValueKey<String>('pin-setup-first'),
                    controller: first,
                    onTapOutside: dismissKeyboardOnTapOutside,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: InputDecoration(labelText: s.t('Nuevo PIN')),
                  ),
                  TextField(
                    key: const ValueKey<String>('pin-setup-second'),
                    controller: second,
                    onTapOutside: dismissKeyboardOnTapOutside,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onSubmitted: (_) => submit(),
                    decoration: InputDecoration(
                      labelText: s.t('Repite el PIN'),
                    ),
                  ),
                  if (error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        s.t(error!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(s.t('Cancelar')),
              ),
              FilledButton(
                key: const ValueKey<String>('pin-setup-save'),
                onPressed: submit,
                child: Text(s.t('Guardar')),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Verifies the current PIN (or biometrics when allowed). Returns true when
/// the user proves identity.
Future<bool> showPinVerifyDialog(
  BuildContext context,
  AppLockService lockService, {
  bool allowBiometric = true,
}) async {
  final s = AppStrings.of(context);
  final controller = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      String? error;
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          Future<void> verify() async {
            final value = controller.text.trim();
            final valid = await lockService.verifyPin(value);
            if (!context.mounted) return;
            if (valid) {
              Navigator.of(dialogContext).pop(true);
            } else {
              setState(() => error = 'PIN incorrecto. Inténtalo de nuevo.');
            }
          }

          return AlertDialog(
            title: Text(s.t('Introduce tu PIN actual')),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  TextField(
                    key: const ValueKey<String>('pin-verify-field'),
                    controller: controller,
                    onTapOutside: dismissKeyboardOnTapOutside,
                    keyboardType: TextInputType.number,
                    obscureText: true,
                    maxLength: 6,
                    autofocus: true,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    onSubmitted: (_) => verify(),
                    decoration: InputDecoration(labelText: s.t('PIN actual')),
                  ),
                  if (error != null)
                    Text(
                      s.t(error!),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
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
              if (allowBiometric)
                TextButton.icon(
                  key: const ValueKey<String>('pin-verify-biometric'),
                  onPressed: () async {
                    final authed = await lockService.authenticateBiometric(
                      s.t('Confirma tu identidad'),
                    );
                    if (authed && context.mounted) {
                      Navigator.of(dialogContext).pop(true);
                    }
                  },
                  icon: const Icon(Icons.fingerprint),
                  label: Text(s.t('Huella o rostro')),
                ),
              FilledButton(
                key: const ValueKey<String>('pin-verify-ok'),
                onPressed: verify,
                child: Text(s.t('Comprobar')),
              ),
            ],
          );
        },
      );
    },
  );
  return ok == true;
}
