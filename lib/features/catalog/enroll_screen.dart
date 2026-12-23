import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../app/motion.dart';
import '../../domain/models/capture_quality.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/keyring.dart';
import '../../domain/models/reference_library_item.dart';
import '../../domain/ports/camera_capture.dart';
import '../../services/diagnostics.dart';
import '../../services/matching/enrollment_policy.dart';
import '../capture/camera_feedback.dart';
import '../../l10n/app_strings.dart';
import '../../services/ml/pipeline_config.dart';
import '../capture/capture_controller.dart';
import '../capture/capture_view.dart';
import 'enroll_controller.dart';
import 'enrollment_details_view.dart';
import 'key_organization.dart';

class EnrollScreen extends StatefulWidget {
  const EnrollScreen({
    super.key,
    required this.dependencies,
    this.existingProfile,
    this.appendReferences = false,
    this.initialSamples = const <List<double>>[],
    this.initialReferencePhotos = const <ReferencePhotoData>[],
    this.initialKeyringIds = const <int>{},
    this.keyType = KeyType.teeth,
  });

  final AppDependencies dependencies;
  final KeyProfile? existingProfile;

  /// Geometry selected for a brand new key; existing profiles keep their type.
  final KeyType keyType;

  /// Keyrings preselected for a new key (for example when enrolling from a
  /// keyring section).
  final Set<int> initialKeyringIds;

  /// When true, existing accepted references are loaded into the controller
  /// and new shots are added to them instead of replacing the profile's
  /// references from scratch.
  final bool appendReferences;
  final List<List<double>> initialSamples;

  /// Saved reference photos for [initialSamples], passed through on append so
  /// existing samples keep their library photos.
  final List<ReferencePhotoData> initialReferencePhotos;

  @override
  State<EnrollScreen> createState() => _EnrollScreenState();
}

class _EnrollScreenState extends State<EnrollScreen> {
  late CameraCapture _camera;
  late EnrollController _controller;
  late final TextEditingController _keyway;
  late final TextEditingController _manufacturer;
  late final TextEditingController _notes;
  bool _showDetails = false;
  late int _initialSampleCount;
  late KeyType _keyType;

  bool get _isDimple =>
      _keyType == KeyType.dimple && widget.dependencies.hasDimplePipeline;

  EnrollController _buildController() {
    final dimple = _isDimple;
    return EnrollController(
      enrollKey: dimple
          ? widget.dependencies.dimpleEnrollKey!
          : widget.dependencies.enrollKey,
      dimensions: dimple
          ? PipelineContract.dimpleDimensions
          : widget.dependencies.dimensions,
      existingProfile: widget.existingProfile,
      keyType: _keyType,
      initialSamples: widget.appendReferences
          ? widget.initialSamples
          : const <List<double>>[],
      initialReferencePhotos: widget.appendReferences
          ? widget.initialReferencePhotos
          : const <ReferencePhotoData>[],
    );
  }

  bool get _canSwitchType =>
      widget.existingProfile == null &&
      !widget.appendReferences &&
      _controller.sampleCount == 0 &&
      widget.dependencies.showDimpleFeatures;

  void _setKeyType(KeyType type) {
    if (type == _keyType || !_canSwitchType) return;
    if (type == KeyType.dimple && !widget.dependencies.showDimpleFeatures) {
      return;
    }
    final old = _controller;
    setState(() {
      _keyType = type;
      _controller = _buildController();
      _initialSampleCount = _controller.sampleCount;
      _camera = widget.dependencies.createCamera();
    });
    old.dispose();
  }

  List<Keyring> _keyrings = const <Keyring>[];
  Set<int> _selectedKeyringIds = <int>{};
  int? _colorValue;

  Future<void> _loadOrganization() async {
    try {
      final keyrings = await widget.dependencies.repository.listKeyrings();
      var selected = <int>{...widget.initialKeyringIds};
      final existingId = widget.existingProfile?.id;
      if (existingId != null && selected.isEmpty) {
        selected = <int>{
          ...await widget.dependencies.repository.readProfileKeyrings(
            existingId,
          ),
        };
      }
      if (!mounted) return;
      setState(() {
        _keyrings = keyrings;
        _selectedKeyringIds = selected;
      });
    } on Object {
      // Organization metadata is optional; enrollment must keep working.
    }
  }

  Future<void> _createKeyringInline() async {
    final draft = await showKeyringEditDialog(context);
    if (draft == null) return;
    try {
      final created = await widget.dependencies.repository.createKeyring(
        name: draft.name,
        colorValue: draft.colorValue,
      );
      if (!mounted) return;
      setState(() {
        _keyrings = <Keyring>[..._keyrings, created];
        if (created.id != null) {
          _selectedKeyringIds = <int>{..._selectedKeyringIds, created.id!};
        }
      });
    } on Object {
      if (!mounted) return;
      final s = AppStrings.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('No se pudo crear el llavero.'))),
      );
    }
  }

  @override
  void initState() {
    super.initState();
    _selectedKeyringIds = <int>{...widget.initialKeyringIds};
    _colorValue = widget.existingProfile?.colorValue;
    _keyType = widget.existingProfile?.keyType ?? widget.keyType;
    if (_keyType == KeyType.dimple && !widget.dependencies.hasDimplePipeline) {
      _keyType = KeyType.teeth;
    }
    unawaited(_loadOrganization());
    _camera = widget.dependencies.createCamera();
    _controller = _buildController();
    _initialSampleCount = _controller.sampleCount;
    _keyway = TextEditingController(
      text: widget.existingProfile?.keywayCode ?? '',
    );
    _manufacturer = TextEditingController(
      text: widget.existingProfile?.manufacturer ?? '',
    );
    _notes = TextEditingController(text: widget.existingProfile?.notes ?? '');
  }

  @override
  void dispose() {
    _keyway.dispose();
    _manufacturer.dispose();
    _notes.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _log(String message) {
    if (kKeyDiagnostics) debugPrint('[KeyEnroll] $message');
  }

  Future<CaptureDisposition> _handleCaptured(CapturedKeyResult capture) async {
    if (!mounted) {
      return const CaptureRejected(
        issue: CaptureIssue.inconsistentCaptures,
        message: 'La pantalla de captura se cerró antes de añadir esta toma.',
      );
    }
    final s = AppStrings.of(context);
    final before = _controller.sampleCount;
    final added = _controller.addSample(
      capture.embedding,
      thumbnailJpeg: capture.thumbnailJpeg,
      diagnosticJpeg: capture.diagnosticJpeg,
      originalJpeg: capture.originalJpeg,
      originalWidth: capture.originalWidth,
      originalHeight: capture.originalHeight,
      captureRegion: capture.captureRegion,
    );
    final count = _controller.sampleCount;
    _log(
      'descriptor extracted: embeddingLength=${capture.embedding.length} '
      'samplesBefore=$before added=$added samplesAfter=$count '
      'saving=${_controller.isSaving}',
    );
    if (added) {
      final note = _controller.lastAcceptanceNote;
      _log(
        count >= EnrollmentConfig.suggestedSamples
            ? 'capture accepted: $count shots ready; user can continue to details'
            : 'capture accepted: $count shots; suggest shot ${count + 1}',
      );
      return CaptureAccepted(shortMessage: note);
    }
    if (!_controller.isSaving &&
        count > 0 &&
        count < EnrollmentConfig.maximumSamples &&
        _controller.lastRejectionIssue == CaptureIssue.inconsistentCaptures &&
        _controller.message != null) {
      final canForce = _controller.canForceLastRejection;
      final keep = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: Text(
            canForce
                ? s.t('¿Conservar esta toma?')
                : s.t('Esta toma no coincide'),
          ),
          content: Text(
            canForce
                ? s.t(
                    'Esta toma se parece menos que de costumbre a las demás de la misma llave. ¿Guardarla igualmente como referencia? Puedes deshacerla antes de guardar.',
                  )
                : s.t(
                    'Esta toma difiere demasiado de las referencias de esta llave, así que no se guardará. Repítela con buena luz y la llave centrada.',
                  ),
          ),
          actions: <Widget>[
            if (canForce)
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(s.t('Repetir')),
              ),
            if (canForce)
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: Text(s.t('Conservar toma')),
              )
            else
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(s.t('Repetir')),
              ),
          ],
        ),
      );
      if (!mounted) {
        return const CaptureRejected(
          issue: CaptureIssue.inconsistentCaptures,
          message: 'La pantalla de captura se cerró antes de añadir esta toma.',
        );
      }
      if (keep == true) {
        final forced = _controller.addSample(
          capture.embedding,
          thumbnailJpeg: capture.thumbnailJpeg,
          diagnosticJpeg: capture.diagnosticJpeg,
          originalJpeg: capture.originalJpeg,
          originalWidth: capture.originalWidth,
          originalHeight: capture.originalHeight,
          captureRegion: capture.captureRegion,
          force: true,
        );
        if (forced) {
          _log(
            'capture force-accepted: ${_controller.sampleCount} shots; '
            'user chose to keep a lower-similarity shot',
          );
          return const CaptureAccepted(
            shortMessage: 'Capturada ✓ · Conservada',
          );
        }
      }
    }
    final String message;
    CaptureIssue issue = _controller.lastRejectionIssue;
    String? shortMessage;
    if (_controller.isSaving) {
      message = 'Espera a que termine el guardado actual.';
      issue = CaptureIssue.inconsistentCaptures;
      shortMessage = 'Espera al guardado';
    } else if (count >= EnrollmentConfig.maximumSamples) {
      message = s.tf(
        'Ya tienes {count} tomas. Pulsa ✓ para revisar y guardar, o deshaz la última toma.',
        <String, Object?>{'count': EnrollmentConfig.maximumSamples},
      );
      issue = CaptureIssue.inconsistentCaptures;
      shortMessage = 'Cinco tomas listas · Pulsa ✓ para guardar';
    } else if (_controller.message != null) {
      message = s.localizeMessage(_controller.message!);
    } else {
      issue = CaptureIssue.degenerateEmbedding;
      message = s.t(
        'No se pudo añadir esta toma porque el descriptor tuvo un tamaño inesperado. Repite la foto.',
      );
    }
    return CaptureRejected(
      issue: issue,
      message: message,
      shortMessage: shortMessage,
    );
  }

  Future<void> _save() async {
    final saved = await _controller.save(
      keywayCode: _keyway.text,
      manufacturer: _manufacturer.text,
      notes: _notes.text,
      colorValue: _colorValue,
      keyringIds: _selectedKeyringIds,
    );
    if (!mounted || saved == null) return;
    Navigator.of(context).pop(saved);
  }

  Future<void> _clearAll() async {
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(
            widget.appendReferences
                ? s.t('¿Descartar las tomas nuevas?')
                : s.t('¿Borrar las tomas de referencia?'),
          ),
          content: Text(
            widget.appendReferences
                ? s.t(
                    'Solo se descartan las tomas capturadas en esta sesión. Las referencias ya guardadas de esta llave se conservan.',
                  )
                : s.t(
                    'Se eliminan las tomas capturadas en esta sesión para empezar de nuevo. Las llaves guardadas del catálogo no cambian.',
                  ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('Cancelar')),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                widget.appendReferences
                    ? s.t('Descartar tomas nuevas')
                    : s.t('Borrar tomas'),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    if (widget.appendReferences) {
      _controller.clearNewSamples();
    } else {
      _controller.clearSamples();
    }
    setState(() => _showDetails = false);
  }

  void _exit() {
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final isExisting = widget.existingProfile != null;
    return PopScope(
      canPop: !_showDetails,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (!didPop && _showDetails) {
          setState(() => _showDetails = false);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Offstage(
            offstage: _showDetails,
            child: ListenableBuilder(
              listenable: _controller,
              builder: (BuildContext context, Widget? child) {
                final hasNewShot =
                    !widget.appendReferences ||
                    _controller.sampleCount > _initialSampleCount;
                final dimple = _isDimple;
                final s = AppStrings.of(context);
                return KeyCaptureView(
                  key: ValueKey<String>('enroll-capture-${_keyType.name}'),
                  header: widget.appendReferences
                      ? s.tf('Añadir referencia a {name}', <String, Object?>{
                          'name': widget.existingProfile!.keywayCode,
                        })
                      : isExisting
                      ? s.tf('Volver a enrolar {name}', <String, Object?>{
                          'name': widget.existingProfile!.keywayCode,
                        })
                      : s.t(
                          dimple
                              ? 'Capturar llave de puntos'
                              : 'Capturar llave de referencia',
                        ),
                  camera: _camera,
                  preprocessor: dimple
                      ? widget.dependencies.dimplePreprocessor!
                      : widget.dependencies.preprocessor,
                  extractor: dimple
                      ? widget.dependencies.dimpleExtractor!
                      : widget.dependencies.extractor,
                  headerAccessory: _canSwitchType
                      ? _EnrollTypeSelector(
                          selected: _keyType,
                          onChanged: _setKeyType,
                        )
                      : null,
                  onCaptured: _handleCaptured,
                  allowAutoCapture: true,
                  autoCaptureEnabled:
                      widget.dependencies.settings?.autoCaptureEnabled ?? true,
                  onAutoCaptureChanged: (bool value) {
                    final settings = widget.dependencies.settings;
                    if (settings != null) {
                      unawaited(settings.setAutoCaptureEnabled(value));
                    }
                  },
                  captureAllowed: _controller.canCaptureMore,
                  active: !_showDetails,
                  sampleCount: _controller.sampleCount,
                  maxSamples: EnrollmentConfig.maximumSamples,
                  onUndo:
                      _controller.sampleCount > _controller.initialSampleCount
                      ? _controller.removeLast
                      : null,
                  onContinue: () => setState(() => _showDetails = true),
                  continueEnabled:
                      _controller.hasEnoughSamples &&
                      hasNewShot &&
                      !_controller.isSaving,
                  onExit: _exit,
                );
              },
            ),
          ),
          if (_showDetails)
            Positioned.fill(
              child: _DetailsReveal(
                child: EnrollmentDetailsView(
                  controller: _controller,
                  keyway: _keyway,
                  manufacturer: _manufacturer,
                  notes: _notes,
                  isExisting: isExisting,
                  appendReferences: widget.appendReferences,
                  keyrings: _keyrings,
                  selectedKeyringIds: _selectedKeyringIds,
                  colorValue: _colorValue,
                  onKeyringsChanged: (Set<int> next) =>
                      setState(() => _selectedKeyringIds = next),
                  onColorChanged: (int? value) =>
                      setState(() => _colorValue = value),
                  onCreateKeyring: _createKeyringInline,
                  onBackToCamera: () => setState(() => _showDetails = false),
                  onSave: () => unawaited(_save()),
                  onClearAll: () => unawaited(_clearAll()),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Slides and fades the metadata stage in over the paused camera.
class _DetailsReveal extends StatelessWidget {
  const _DetailsReveal({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = motionDuration(context, AppMotion.slow);
    if (duration == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: duration,
      curve: AppMotion.standard,
      builder: (BuildContext context, double value, Widget? child) {
        return FadeTransition(
          opacity: AlwaysStoppedAnimation<double>(value),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0.06, 0),
              end: Offset.zero,
            ).animate(AlwaysStoppedAnimation<double>(value)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _EnrollTypeSelector extends StatelessWidget {
  const _EnrollTypeSelector({required this.selected, required this.onChanged});

  final KeyType selected;
  final ValueChanged<KeyType> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    Widget chip(KeyType type, String key) {
      final active = selected == type;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        child: GestureDetector(
          key: ValueKey<String>(key),
          onTap: () => onChanged(type),
          child: AnimatedContainer(
            duration: motionDuration(context, AppMotion.fast),
            curve: AppMotion.standard,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: active ? Colors.white : Colors.black.withAlpha(130),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white54),
            ),
            child: Text(
              s.t(type == KeyType.dimple ? 'Puntos · Beta' : 'Dientes'),
              style: TextStyle(
                color: active ? Colors.black : Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ),
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          chip(KeyType.teeth, 'enroll-mode-teeth'),
          chip(KeyType.dimple, 'enroll-mode-dimple'),
        ],
      ),
    );
  }
}
