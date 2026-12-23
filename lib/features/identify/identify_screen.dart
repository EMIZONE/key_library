import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../app/app_page_route.dart';
import '../../app/motion.dart';
import '../../domain/models/capture_quality.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/keyring.dart';
import '../../domain/models/match_result.dart';
import '../../domain/models/scan_history_entry.dart';
import '../../domain/ports/camera_capture.dart';
import '../capture/camera_feedback.dart';
import '../catalog/profile_detail_screen.dart';
import '../../l10n/app_strings.dart';
import '../../services/ml/pipeline_config.dart';
import '../capture/capture_controller.dart';
import '../capture/capture_view.dart';
import '../settings/settings_screen.dart';
import 'identify_controller.dart';
import 'match_results_sheet.dart';

class IdentifyScreen extends StatefulWidget {
  const IdentifyScreen({
    super.key,
    required this.dependencies,
    required this.onOpenCatalog,
  });

  final AppDependencies dependencies;
  final VoidCallback onOpenCatalog;

  @override
  State<IdentifyScreen> createState() => _IdentifyScreenState();
}

class _IdentifyScreenState extends State<IdentifyScreen> {
  late CameraCapture _camera;
  late IdentifyController _identifyController;
  KeyType _keyType = KeyType.teeth;
  bool _resultOpen = false;

  IdentifyController _buildController(KeyType type) {
    final identifyKey = type == KeyType.dimple
        ? (widget.dependencies.dimpleIdentifyKey ??
              widget.dependencies.identifyKey)
        : widget.dependencies.identifyKey;
    return IdentifyController(identifyKey: identifyKey);
  }

  @override
  void initState() {
    super.initState();
    _camera = widget.dependencies.createCamera();
    _identifyController = _buildController(_keyType);
  }

  void _setKeyType(KeyType type) {
    if (type == _keyType) return;
    if (type == KeyType.dimple && !widget.dependencies.showDimpleFeatures) {
      return;
    }
    final old = _identifyController;
    setState(() {
      _keyType = type;
      _identifyController = _buildController(type);
      _camera = widget.dependencies.createCamera();
      _resultOpen = false;
    });
    old.dispose();
  }

  @override
  void dispose() {
    _identifyController.dispose();
    super.dispose();
  }

  Future<CaptureDisposition> _handleCaptured(CapturedKeyResult capture) async {
    final s = AppStrings.of(context);
    final result = await _identifyController.identify(capture.embedding);
    if (!mounted) {
      return CaptureRejected(
        issue: CaptureIssue.frameNotReady,
        message: s.t(
          'La pantalla de captura se cerró antes de comparar la llave.',
        ),
      );
    }
    if (result == null) {
      return CaptureRejected(
        issue: CaptureIssue.degenerateEmbedding,
        message: s.localizeMessage(
          _identifyController.error ??
              'No se pudo comparar esta llave con el catálogo local. Inténtalo de nuevo.',
        ),
      );
    }
    await _saveScanHistory(result, capture);
    final keyringsByProfile = await _loadKeyringsForResult(result);
    if (!mounted) return const CaptureAccepted();
    setState(() => _resultOpen = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        sheetAnimationStyle: kAppSheetAnimationStyle,
        builder: (BuildContext sheetContext) {
          return MatchResultsSheet(
            result: result,
            queryProfile: _identifyController.queryProfile,
            keyringsByProfile: keyringsByProfile,
            onViewKey: (KeyProfile profile) async {
              final profileId = profile.id;
              if (profileId == null) return;
              await Navigator.of(context).push<void>(
                AppPageRoute<void>(
                  builder: (BuildContext context) => ProfileDetailScreen(
                    dependencies: widget.dependencies,
                    profileId: profileId,
                    initialProfile: profile,
                  ),
                ),
              );
            },
            onAddReference: () {
              Navigator.of(sheetContext).pop();
              widget.onOpenCatalog();
            },
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() => _resultOpen = false);
      }
    }
    // The scanned profile is only needed while its result sheet is visible.
    _identifyController.clear();
    return const CaptureAccepted();
  }

  Future<Map<int, List<Keyring>>> _loadKeyringsForResult(
    MatchResult result,
  ) async {
    try {
      final keyrings = await widget.dependencies.repository.listKeyrings();
      final memberships = await widget.dependencies.repository
          .readAllProfileKeyrings();
      final byProfile = <int, List<Keyring>>{};
      for (final candidate in result.candidates) {
        final profileId = candidate.profile.id;
        if (profileId == null) continue;
        final ids = memberships[profileId] ?? const <int>{};
        final matching = keyrings
            .where((keyring) => ids.contains(keyring.id))
            .toList(growable: false);
        if (matching.isNotEmpty) byProfile[profileId] = matching;
      }
      return byProfile;
    } on Object {
      return const <int, List<Keyring>>{};
    }
  }

  String _resultLabel(MatchResult result) {
    switch (result.status) {
      case MatchStatus.emptyCatalog:
        return 'Aún no hay llaves de referencia';
      case MatchStatus.reEnrollmentRequired:
        return 'Hay que volver a enrolar';
      case MatchStatus.matched:
        return 'Mejor coincidencia';
      case MatchStatus.noConfidentMatch:
        if (result.candidates.isEmpty) return 'Sin coincidencia';
        if (result.isAmbiguous) return 'Coincidencias posibles';
        return 'Sugerencias ordenadas';
    }
  }

  /// Best-effort history save; identification results still work if storage
  /// for the review thumbnail fails.
  Future<void> _saveScanHistory(
    MatchResult result,
    CapturedKeyResult capture,
  ) async {
    final thumbnail = capture.thumbnailJpeg;
    if (thumbnail == null) return;
    final top = result.topCandidate;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    try {
      await widget.dependencies.scanHistoryRepository.add(
        ScanHistoryEntry(
          createdAtMs: now,
          kind: ScanHistoryKind.identify,
          profileId: top?.profile.id,
          keywayCode: top?.profile.keywayCode,
          resultLabel: _resultLabel(result),
          similarity: top?.score,
          pipelineId: _keyType == KeyType.dimple
              ? PipelineContract.dimplePipelineId
              : widget.dependencies.pipelineId,
          thumbnailJpeg: thumbnail,
          diagnosticJpeg: capture.diagnosticJpeg,
        ),
        nowMs: now,
      );
    } on Object {
      // Review history is optional and must never block scanning.
    }
  }

  Future<void> _openSettings() async {
    final settings = widget.dependencies.settings;
    final lockService = widget.dependencies.lockService;
    if (settings == null || lockService == null) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (BuildContext context) => SettingsScreen(
          dependencies: widget.dependencies,
          settings: settings,
          lockService: lockService,
          onDataChanged: _identifyController.clear,
        ),
      ),
    );
    if (!mounted) return;
    if (_keyType == KeyType.dimple && !widget.dependencies.showDimpleFeatures) {
      _setKeyType(KeyType.teeth);
    } else {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final hasSettings =
        widget.dependencies.settings != null &&
        widget.dependencies.lockService != null;
    final dimpleMode =
        _keyType == KeyType.dimple && widget.dependencies.hasDimplePipeline;
    return KeyCaptureView(
      key: ValueKey<String>('identify-${_keyType.name}'),
      header: s.t('Identificar'),
      camera: _camera,
      preprocessor: dimpleMode
          ? widget.dependencies.dimplePreprocessor!
          : widget.dependencies.preprocessor,
      extractor: dimpleMode
          ? widget.dependencies.dimpleExtractor!
          : widget.dependencies.extractor,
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
      active: !_resultOpen,
      onOpenCatalog: widget.onOpenCatalog,
      onOpenSettings: hasSettings ? _openSettings : null,
      headerAccessory: widget.dependencies.showDimpleFeatures
          ? _KeyTypeSelector(selected: _keyType, onChanged: _setKeyType)
          : null,
    );
  }
}

class _KeyTypeSelector extends StatelessWidget {
  const _KeyTypeSelector({required this.selected, required this.onChanged});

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
          chip(KeyType.teeth, 'identify-mode-teeth'),
          chip(KeyType.dimple, 'identify-mode-dimple'),
        ],
      ),
    );
  }
}
