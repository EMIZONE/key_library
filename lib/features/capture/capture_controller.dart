import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/models/capture_quality.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/models/processed_key_image.dart';
import '../../domain/ports/camera_capture.dart';
import '../../domain/ports/embedding_extractor.dart';
import '../../domain/ports/image_preprocessor.dart';
import '../../services/camera/preview_quality_analyzer.dart';
import '../../services/diagnostics.dart';
import 'camera_feedback.dart';

class CapturedKeyResult {
  const CapturedKeyResult({
    required this.image,
    required this.embedding,
    this.thumbnailJpeg,
    this.diagnosticJpeg,
    this.originalJpeg,
    this.originalWidth,
    this.originalHeight,
    this.captureRegion,
  });

  final ProcessedKeyImage image;
  final List<double> embedding;

  /// Low-resolution review photo for app-private scan history.
  final Uint8List? thumbnailJpeg;

  /// Debug overlay with the detected mask, blade window, and edge points.
  final Uint8List? diagnosticJpeg;

  /// High-quality reference copy kept for future pipeline re-scans.
  final Uint8List? originalJpeg;
  final int? originalWidth;
  final int? originalHeight;

  /// Guide region used when the original was processed.
  final CaptureRegion? captureRegion;
}

enum CaptureLifecycleStage { idle, starting, ready, paused, unavailable }

enum ModelLoadState { loading, available, unavailable }

class CaptureController extends ChangeNotifier {
  CaptureController({
    required CameraCapture capture,
    required ImagePreprocessor preprocessor,
    required EmbeddingExtractor extractor,
    required Future<CaptureDisposition> Function(CapturedKeyResult result)
    onCaptured,
    this.autoStableFrames = 14,
    this.analysisFrameInterval = 6,
    this.autoCooldown = const Duration(milliseconds: 4500),
    this.minimumAnalysisInterval = const Duration(milliseconds: 300),
    this.autoRefocusInterval = const Duration(seconds: 8),
    this.autoRefocusBlurCooldown = const Duration(milliseconds: 2500),
    this.defaultZoom = 2.0,
    bool autoCaptureEnabled = true,
    bool captureAllowed = true,
    bool active = true,
  }) : _capture = capture,
       _preprocessor = preprocessor,
       _extractor = extractor,
       _onCaptured = onCaptured,
       _autoCaptureEnabled = autoCaptureEnabled,
       _captureAllowed = captureAllowed,
       _active = active;

  final CameraCapture _capture;
  final ImagePreprocessor _preprocessor;
  final EmbeddingExtractor _extractor;
  final Future<CaptureDisposition> Function(CapturedKeyResult result)
  _onCaptured;
  final int autoStableFrames;
  final int analysisFrameInterval;
  final Duration autoCooldown;
  final Duration minimumAnalysisInterval;

  /// How often continuous auto focus is re-armed while the preview is open.
  final Duration autoRefocusInterval;

  /// Minimum delay between blur-triggered re-focus attempts.
  final Duration autoRefocusBlurCooldown;
  final double defaultZoom;

  final PreviewQualityAnalyzer _analyzer = PreviewQualityAnalyzer();

  CaptureLifecycleStage _stage = CaptureLifecycleStage.idle;
  ModelLoadState _modelState = ModelLoadState.loading;
  String? _modelError;
  CameraPermissionStatus? _permissionStatus;
  CaptureQuality _quality = const CaptureQuality(<CaptureIssue>[
    CaptureIssue.frameNotReady,
  ]);
  bool _processing = false;
  bool _autoCaptureEnabled;
  bool _captureAllowed;
  bool _active;
  bool _disposed = false;
  int _stableFrames = 0;
  int _frameCounter = 0;
  int _lifecycleGeneration = 0;
  int _captureGeneration = 0;
  int _captureAttempt = 0;
  CaptureQuality? _shotFailure;
  String? _shotMessage;
  String? _shotShortMessage;
  bool _acceptedNotice = false;
  String? _acceptedMessage;
  Timer? _acceptedTimer;
  double _zoom = 2.0;
  bool _torchOn = false;
  CaptureRegion? _captureRegion;
  DateTime _lastAnalysisAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _cooldownUntil = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _nextPeriodicFocusAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _nextBlurFocusAt = DateTime.fromMillisecondsSinceEpoch(0);
  // Cancelled in start(), suspend() and dispose().
  // ignore: cancel_subscriptions
  StreamSubscription<RawPreviewFrame>? _frameSubscription;
  Future<void>? _modelFuture;

  CaptureLifecycleStage get stage => _stage;

  CaptureQuality get quality => _quality;

  /// The rejection from the most recent shutter press, kept separate from the
  /// live preview hints until the next shot is taken.
  CaptureQuality? get shotFailure => _shotFailure;

  /// Specific explanation returned by the capture consumer (for example an
  /// inconsistent enrollment candidate) when it is more useful than the
  /// generic hint for the issue.
  String? get shotMessage => _shotMessage;

  bool get isProcessing => _processing;

  bool get isBusy => _stage == CaptureLifecycleStage.starting;

  bool get active => _active;

  bool get showPreview =>
      _active &&
      _stage == CaptureLifecycleStage.ready &&
      _permissionStatus == CameraPermissionStatus.granted;

  bool get modelAvailable => _modelState == ModelLoadState.available;

  bool get modelLoading => _modelState == ModelLoadState.loading;

  String? get modelError => _modelError;

  bool get autoCaptureEnabled => _autoCaptureEnabled;

  bool get captureAllowed => _captureAllowed;

  /// Current zoom level. Once camera controls are ready it starts at
  /// [defaultZoom] (2x unless the device clamps it lower).
  double get zoom => _zoom;

  bool get torchOn => _torchOn;

  bool get hasManualControls => _capture is CameraControls;

  CameraControls? get _controls {
    final capture = _capture;
    if (capture is CameraControls) return capture as CameraControls;
    return null;
  }

  bool get canCapture =>
      _active &&
      _stage == CaptureLifecycleStage.ready &&
      _permissionStatus == CameraPermissionStatus.granted &&
      _modelState == ModelLoadState.available &&
      !_processing &&
      _captureAllowed;

  /// Single prioritized status shown as one compact pill over the preview.
  CameraFeedback get feedback {
    if (_disposed) {
      return const CameraFeedback(
        state: CameraFeedbackState.searching,
        shortMessage: '',
      );
    }
    switch (_stage) {
      case CaptureLifecycleStage.idle:
      case CaptureLifecycleStage.starting:
        return const CameraFeedback(
          state: CameraFeedbackState.processing,
          shortMessage: 'Abriendo cámara…',
        );
      case CaptureLifecycleStage.paused:
        return const CameraFeedback(
          state: CameraFeedbackState.searching,
          shortMessage: 'Cámara en pausa',
        );
      case CaptureLifecycleStage.unavailable:
        final issue = _quality.primaryIssue ?? CaptureIssue.cameraUnavailable;
        return feedbackForIssue(issue);
      case CaptureLifecycleStage.ready:
        if (_modelState == ModelLoadState.loading) {
          return const CameraFeedback(
            state: CameraFeedbackState.processing,
            shortMessage: 'Preparando escáner…',
          );
        }
        if (_modelState == ModelLoadState.unavailable) {
          return feedbackForIssue(CaptureIssue.modelUnavailable);
        }
        if (_processing) {
          return const CameraFeedback(
            state: CameraFeedbackState.processing,
            shortMessage: 'Comprobando…',
          );
        }
        final rejection = _shotFailure;
        if (rejection != null) {
          final issue = rejection.primaryIssue ?? CaptureIssue.decodeFailed;
          final message = _shotMessage;
          final base = feedbackForIssue(issue, details: message);
          return CameraFeedback(
            state: base.state,
            shortMessage: _shotShortMessage ?? base.shortMessage,
            details: base.details,
            persistent: true,
          );
        }
        if (_acceptedNotice) {
          return CameraFeedback(
            state: CameraFeedbackState.accepted,
            shortMessage: _acceptedMessage ?? 'Capturada ✓',
          );
        }
        final issue = _quality.primaryIssue;
        if (issue != null) return feedbackForIssue(issue);
        return const CameraFeedback(
          state: CameraFeedbackState.ready,
          shortMessage: 'Encuadre listo',
          details:
              'La pala y los dientes están dentro de la guía. Pulsa el obturador o activa la captura automática para que dispare cuando estés quieto.',
        );
    }
  }

  /// Longer text used by accessibility and detail sheets.
  String get hint {
    final current = feedback;
    return current.details ?? current.shortMessage;
  }

  void _log(String message) {
    if (kKeyDiagnostics) debugPrint('[KeyCapture] $message');
  }

  void setActive(bool active) {
    if (_active == active) return;
    _log('setActive $active');
    _active = active;
    if (active) {
      unawaited(start());
    } else {
      unawaited(suspend());
    }
  }

  void setCaptureRegion(CaptureRegion? region) {
    _captureRegion = region != null && region.isUsable ? region : null;
  }

  Future<void> start() async {
    if (_disposed || !_active) return;
    final startGeneration = ++_lifecycleGeneration;
    _log('camera start requested');
    final staleSubscription = _frameSubscription;
    _frameSubscription = null;
    if (staleSubscription != null) await staleSubscription.cancel();
    if (_disposed || startGeneration != _lifecycleGeneration || !_active) {
      return;
    }

    _stage = CaptureLifecycleStage.starting;
    _permissionStatus = null;
    _processing = false;
    _stableFrames = 0;
    _frameCounter = 0;
    _zoom = 1.0;
    _torchOn = false;
    _acceptedNotice = false;
    _acceptedMessage = null;
    _acceptedTimer?.cancel();
    _quality = const CaptureQuality(<CaptureIssue>[CaptureIssue.frameNotReady]);
    notifyListeners();

    unawaited(_ensureModelInitialized());

    CameraPermissionStatus status;
    try {
      status = await _capture.initialize();
    } on Object {
      status = CameraPermissionStatus.unavailable;
    }
    if (_disposed || startGeneration != _lifecycleGeneration || !_active) {
      return;
    }

    _permissionStatus = status;
    _log('camera initialized: permission=${status.name}');
    if (status != CameraPermissionStatus.granted) {
      _stage = CaptureLifecycleStage.unavailable;
      _quality = CaptureQuality(<CaptureIssue>[_issueForPermission(status)]);
      notifyListeners();
      return;
    }

    final controls = _controls;
    if (controls != null) {
      final target = defaultZoom
          .clamp(controls.minimumZoom, controls.maximumZoom)
          .toDouble();
      try {
        await controls.setZoom(target);
        _zoom = target;
      } on Object {
        _zoom = controls.minimumZoom.isFinite ? controls.minimumZoom : 1.0;
      }
      if (_disposed || startGeneration != _lifecycleGeneration || !_active) {
        return;
      }
    } else {
      _zoom = 1.0;
    }
    _stage = CaptureLifecycleStage.ready;
    _quality = const CaptureQuality(<CaptureIssue>[CaptureIssue.frameNotReady]);
    _analyzer.reset();
    _lastAnalysisAt = DateTime.fromMillisecondsSinceEpoch(0);
    _nextPeriodicFocusAt = DateTime.now().add(autoRefocusInterval);
    _nextBlurFocusAt = DateTime.fromMillisecondsSinceEpoch(0);
    _frameSubscription = _capture.previewFrames.listen(
      _onPreviewFrame,
      onError: (Object _) {},
    );
    notifyListeners();
    try {
      await _capture.startPreviewFrames();
    } on Object {}
  }

  CaptureIssue _issueForPermission(CameraPermissionStatus status) {
    switch (status) {
      case CameraPermissionStatus.denied:
        return CaptureIssue.permissionDenied;
      case CameraPermissionStatus.restricted:
        return CaptureIssue.permissionRestricted;
      case CameraPermissionStatus.unavailable:
      case CameraPermissionStatus.granted:
        return CaptureIssue.cameraUnavailable;
    }
  }

  Future<void> _ensureModelInitialized() {
    if (_modelState == ModelLoadState.available) return Future<void>.value();
    return _modelFuture ??= _initializeModel();
  }

  Future<void> _initializeModel() async {
    _modelState = ModelLoadState.loading;
    _modelError = null;
    _log('model initialization start');
    try {
      await _extractor.initialize();
      if (_disposed) return;
      _modelState = ModelLoadState.available;
      _log('scanner initialization ready');
    } on Object catch (error) {
      if (_disposed) return;
      _modelState = ModelLoadState.unavailable;
      _modelError = error.toString();
      _log('scanner initialization failed: $error');
    }
    notifyListeners();
  }

  void _onPreviewFrame(RawPreviewFrame frame) {
    if (_disposed ||
        !_active ||
        _stage != CaptureLifecycleStage.ready ||
        _processing) {
      return;
    }
    _frameCounter++;
    if (analysisFrameInterval > 1 &&
        (_frameCounter - 1) % analysisFrameInterval != 0) {
      return;
    }
    final now = DateTime.now();
    if (now.difference(_lastAnalysisAt) < minimumAnalysisInterval) return;
    _lastAnalysisAt = now;
    final quality = _analyzer.analyze(frame);
    var changed = false;
    if (quality != _quality) {
      _quality = quality;
      changed = true;
    }
    if (_stage == CaptureLifecycleStage.ready &&
        _modelState == ModelLoadState.available &&
        _controls != null) {
      final blurred = quality.issues.contains(CaptureIssue.blurred);
      // Only blur-trigger AF when the scene has enough contrast to focus on;
      // a flat/dark preview would otherwise hunt the lens repeatedly.
      final focusable = _analyzer.lastContrastRange >= 45;
      final periodicDue = !now.isBefore(_nextPeriodicFocusAt);
      final blurDue = blurred && focusable && !now.isBefore(_nextBlurFocusAt);
      if (periodicDue || blurDue) {
        if (periodicDue) {
          _nextPeriodicFocusAt = now.add(autoRefocusInterval);
        }
        if (blurDue) {
          _nextBlurFocusAt = now.add(autoRefocusBlurCooldown);
        }
        _log('autofocus requested (${blurDue ? 'blurred' : 'periodic'})');
        unawaited(_refocusControls());
      }
    }
    if (!_autoCaptureEnabled ||
        !_captureAllowed ||
        _modelState != ModelLoadState.available ||
        !quality.isAcceptable ||
        now.isBefore(_cooldownUntil)) {
      _stableFrames = 0;
      if (changed) notifyListeners();
      return;
    }
    _stableFrames++;
    if (_stableFrames >= autoStableFrames) {
      _stableFrames = 0;
      unawaited(captureNow(automatic: true));
      return;
    }
    if (changed) notifyListeners();
  }

  Future<void> focusAt(double normalizedX, double normalizedY) async {
    final controls = _controls;
    if (controls == null) return;
    try {
      await controls.focusAt(normalizedX, normalizedY);
      _nextPeriodicFocusAt = DateTime.now().add(autoRefocusInterval);
      _nextBlurFocusAt = DateTime.now().add(autoRefocusBlurCooldown);
    } on Object {}
  }

  Future<void> _refocusControls() async {
    final controls = _controls;
    if (controls == null) return;
    try {
      await controls.refocus();
    } on Object {}
  }

  /// Public hook for an explicit auto-focus re-arm.
  Future<void> refocus() => _refocusControls();

  Future<void> setZoom(double zoom) async {
    final controls = _controls;
    if (controls == null) return;
    final clamped = zoom
        .clamp(controls.minimumZoom, controls.maximumZoom)
        .toDouble();
    if (!clamped.isFinite || (clamped - _zoom).abs() < 0.01) return;
    try {
      await controls.setZoom(clamped);
      if (_disposed) return;
      _zoom = clamped;
      _nextPeriodicFocusAt = DateTime.now().add(autoRefocusInterval);
      notifyListeners();
      unawaited(_refocusControls());
    } on Object {}
  }

  void zoomByFactor(double factor) {
    unawaited(setZoom(_zoom * factor));
  }

  Future<void> toggleTorch() async {
    final controls = _controls;
    if (controls == null) return;
    final next = !_torchOn;
    try {
      await controls.setTorchEnabled(next);
      if (_disposed) return;
      _torchOn = next;
      notifyListeners();
    } on Object {}
  }

  Future<void> captureNow({bool automatic = false}) async {
    if (!canCapture) {
      _log(
        'capture ignored: canCapture=false stage=${_stage.name} '
        'permission=${_permissionStatus?.name} model=${_modelState.name} '
        'processing=$_processing allowed=$_captureAllowed active=$_active',
      );
      return;
    }
    final attempt = ++_captureAttempt;
    final trigger = automatic ? 'auto' : 'manual';
    final total = Stopwatch()..start();
    final generation = _captureGeneration;
    int mark = total.elapsedMilliseconds;
    _acceptedTimer?.cancel();
    _acceptedNotice = false;
    _acceptedMessage = null;
    _shotFailure = null;
    _shotMessage = null;
    _shotShortMessage = null;
    _processing = true;
    _stableFrames = 0;
    notifyListeners();
    _log('shot $attempt ($trigger) start');
    var disposition = false;
    String outcomeLabel = 'rejected';
    try {
      CapturedPhoto photo;
      try {
        photo = await _capture.captureStill();
      } on Object catch (error) {
        _log(
          'shot $attempt camera capture failed at ${total.elapsedMilliseconds}ms: '
          '$error',
        );
        if (generation == _captureGeneration && !_disposed) {
          _quality = const CaptureQuality(<CaptureIssue>[
            CaptureIssue.cameraUnavailable,
          ]);
          _shotFailure = _quality;
        }
        outcomeLabel = 'cameraFailed';
        return;
      }
      if (generation != _captureGeneration || _disposed) {
        _log('shot $attempt discarded after camera capture (stale request)');
        outcomeLabel = 'stale';
        return;
      }
      _log(
        'shot $attempt camera captured bytes=${photo.bytes.length} '
        'captureMs=${total.elapsedMilliseconds - mark}',
      );
      mark = total.elapsedMilliseconds;

      PreprocessOutcome outcome;
      try {
        outcome = await _preprocessor.process(
          photo.bytes,
          region: _captureRegion,
        );
      } on Object catch (error) {
        _log(
          'shot $attempt preprocess threw at ${total.elapsedMilliseconds}ms: '
          '$error',
        );
        if (generation == _captureGeneration && !_disposed) {
          _quality = const CaptureQuality(<CaptureIssue>[
            CaptureIssue.decodeFailed,
          ]);
          _shotFailure = _quality;
        }
        outcomeLabel = 'preprocessError';
        return;
      }
      if (generation != _captureGeneration || _disposed) {
        _log('shot $attempt discarded after preprocess (stale request)');
        outcomeLabel = 'stale';
        return;
      }
      if (outcome is PreprocessFailure) {
        final issues = outcome.quality.issues
            .map((issue) => issue.name)
            .join(',');
        _log(
          'shot $attempt rejected during image checks at '
          '${total.elapsedMilliseconds}ms issues=[$issues] '
          'preprocessMs=${total.elapsedMilliseconds - mark}',
        );
        _quality = outcome.quality;
        _shotFailure = outcome.quality;
        outcomeLabel = 'imageChecks';
        return;
      }
      if (outcome is! PreprocessSuccess) {
        _log('shot $attempt preprocess returned an unexpected outcome');
        _quality = const CaptureQuality(<CaptureIssue>[
          CaptureIssue.decodeFailed,
        ]);
        _shotFailure = _quality;
        outcomeLabel = 'unexpectedOutcome';
        return;
      }
      _log(
        'shot $attempt preprocess accepted image=${outcome.image.width}x'
        '${outcome.image.height} foreground=${outcome.image.foregroundPixels} '
        'preprocessMs=${total.elapsedMilliseconds - mark}',
      );
      mark = total.elapsedMilliseconds;

      List<double> embedding;
      try {
        embedding = await _extractor.embed(outcome.image);
      } on Object catch (error) {
        _log(
          'shot $attempt embedding failed at ${total.elapsedMilliseconds}ms: '
          '$error',
        );
        if (generation == _captureGeneration && !_disposed) {
          _quality = const CaptureQuality(<CaptureIssue>[
            CaptureIssue.degenerateEmbedding,
          ]);
          _shotFailure = _quality;
        }
        outcomeLabel = 'embeddingFailed';
        return;
      }
      if (generation != _captureGeneration || _disposed) {
        _log('shot $attempt discarded after embedding (stale request)');
        outcomeLabel = 'stale';
        return;
      }
      _log(
        'shot $attempt descriptor extracted dimensions=${embedding.length} '
        'embedMs=${total.elapsedMilliseconds - mark}',
      );

      CaptureDisposition result;
      try {
        result = await _onCaptured(
          CapturedKeyResult(
            image: outcome.image,
            embedding: embedding,
            thumbnailJpeg: outcome.thumbnailJpeg,
            diagnosticJpeg: outcome.diagnosticJpeg,
            originalJpeg: outcome.originalJpeg,
            originalWidth: outcome.originalWidth,
            originalHeight: outcome.originalHeight,
            captureRegion: _captureRegion,
          ),
        );
      } on Object catch (error) {
        _log('shot $attempt onCaptured callback failed: $error');
        result = const CaptureRejected(
          issue: CaptureIssue.degenerateEmbedding,
          message: 'No se pudo procesar esta toma. Repite la foto.',
        );
      }
      if (generation != _captureGeneration || _disposed) {
        _log('shot $attempt discarded after consumer callback (stale)');
        outcomeLabel = 'stale';
        return;
      }
      switch (result) {
        case CaptureAccepted(:final shortMessage):
          disposition = true;
          outcomeLabel = 'accepted';
          _shotFailure = null;
          _shotMessage = null;
          _shotShortMessage = null;
          _quality = const CaptureQuality.acceptable();
          _acceptedNotice = true;
          _acceptedMessage = shortMessage;
          _acceptedTimer?.cancel();
          _acceptedTimer = Timer(const Duration(milliseconds: 1600), () {
            if (_disposed) return;
            _acceptedNotice = false;
            _acceptedMessage = null;
            notifyListeners();
          });
        case CaptureRejected(:final issue, :final message, :final shortMessage):
          outcomeLabel = 'rejectedByConsumer';
          _quality = CaptureQuality(<CaptureIssue>[issue]);
          _shotFailure = _quality;
          _shotMessage = message;
          _shotShortMessage = shortMessage;
      }
      _log(
        'shot $attempt consumer result=$outcomeLabel details=${result is CaptureRejected ? result.message : ''}',
      );
    } finally {
      if (!_disposed && generation == _captureGeneration) {
        _processing = false;
        _stableFrames = 0;
        _frameCounter = 0;
        _analyzer.reset();
        _cooldownUntil = DateTime.now().add(autoCooldown);
        _nextPeriodicFocusAt = DateTime.now().add(autoRefocusInterval);
        _nextBlurFocusAt = DateTime.now().add(autoRefocusBlurCooldown);
        notifyListeners();
        _log(
          'shot $attempt finished in ${total.elapsedMilliseconds}ms '
          'accepted=$disposition outcome=$outcomeLabel',
        );
      }
    }
  }

  void setAutoCaptureEnabled(bool enabled) {
    if (_autoCaptureEnabled == enabled) return;
    _autoCaptureEnabled = enabled;
    _stableFrames = 0;
    notifyListeners();
  }

  void setCaptureAllowed(bool allowed) {
    if (_captureAllowed == allowed) return;
    _captureAllowed = allowed;
    if (!allowed) _stableFrames = 0;
    notifyListeners();
  }

  Future<void> suspend() async {
    if (_disposed) return;
    _log('suspend start');
    _lifecycleGeneration++;
    _captureGeneration++;
    _stage = CaptureLifecycleStage.paused;
    _processing = false;
    _stableFrames = 0;
    _torchOn = false;
    _acceptedNotice = false;
    _acceptedMessage = null;
    _acceptedTimer?.cancel();
    final subscription = _frameSubscription;
    _frameSubscription = null;
    // Begin cancelling frame delivery without blocking camera shutdown.
    // Preview events are already ignored because the stage is paused.
    final cancellation = subscription?.cancel();
    if (_disposed) return;
    notifyListeners();
    _log('suspend pausing camera');
    try {
      await _capture.pause();
    } on Object {}
    if (cancellation != null) {
      try {
        await cancellation;
      } on Object {}
    }
    _log('suspend done');
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _lifecycleGeneration++;
    _captureGeneration++;
    _acceptedTimer?.cancel();
    final subscription = _frameSubscription;
    _frameSubscription = null;
    unawaited(subscription?.cancel());
    unawaited(_capture.dispose());
    super.dispose();
  }
}
