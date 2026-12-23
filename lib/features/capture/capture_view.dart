import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_version.dart';
import '../../app/motion.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/ports/camera_capture.dart';
import '../../domain/ports/embedding_extractor.dart';
import '../../domain/ports/image_preprocessor.dart';
import '../../l10n/app_strings.dart';
import '../../services/camera/camera_preview_source.dart';
import '../../services/camera/capture_geometry.dart';
import 'camera_feedback.dart';
import 'capture_controller.dart';
import 'key_guide_painter.dart';

class KeyCaptureView extends StatefulWidget {
  const KeyCaptureView({
    super.key,
    required this.camera,
    required this.preprocessor,
    required this.extractor,
    required this.onCaptured,
    this.header,
    this.allowAutoCapture = true,
    this.autoCaptureEnabled = true,
    this.onAutoCaptureChanged,
    this.captureAllowed = true,
    this.active = true,
    this.sampleCount = 0,
    this.maxSamples = 0,
    this.onUndo,
    this.onContinue,
    this.continueEnabled = true,
    this.onExit,
    this.onOpenCatalog,
    this.onOpenSettings,
    this.headerAccessory,
  });

  final CameraCapture camera;
  final ImagePreprocessor preprocessor;
  final EmbeddingExtractor extractor;
  final Future<CaptureDisposition> Function(CapturedKeyResult result)
  onCaptured;
  final String? header;
  final bool allowAutoCapture;
  final bool autoCaptureEnabled;
  final ValueChanged<bool>? onAutoCaptureChanged;
  final bool captureAllowed;

  /// When false the camera is paused but its state is kept so capture can
  /// resume without losing accepted references.
  final bool active;

  /// Accepted reference count shown in the top bar.
  final int sampleCount;

  /// Maximum reference count; zero hides progress.
  final int maxSamples;
  final VoidCallback? onUndo;
  final VoidCallback? onContinue;
  final bool continueEnabled;
  final VoidCallback? onExit;

  /// Optional shortcut shown in the top bar (for example opening the catalog
  /// while the bottom navigation is hidden during full-screen identify).
  final VoidCallback? onOpenCatalog;

  /// Optional settings shortcut shown in the top bar.
  final VoidCallback? onOpenSettings;

  /// Optional widget under the header (for example a key-type selector).
  final Widget? headerAccessory;

  @override
  State<KeyCaptureView> createState() => _KeyCaptureViewState();
}

class _KeyCaptureViewState extends State<KeyCaptureView>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final CaptureController _controller;
  late final AnimationController _flashController;
  bool _wasProcessing = false;
  Offset? _focusPoint;
  Timer? _focusTimer;
  double _scaleStartZoom = 1.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _flashController = AnimationController(
      vsync: this,
      duration: AppMotion.slow,
    );
    _controller = CaptureController(
      capture: widget.camera,
      preprocessor: widget.preprocessor,
      extractor: widget.extractor,
      onCaptured: (CapturedKeyResult result) => widget.onCaptured(result),
      autoCaptureEnabled: widget.allowAutoCapture && widget.autoCaptureEnabled,
      captureAllowed: widget.captureAllowed,
      active: widget.active,
    );
    _controller.addListener(_handleControllerState);
    if (widget.active) unawaited(_controller.start());
  }

  void _handleControllerState() {
    final processing = _controller.isProcessing;
    if (processing && !_wasProcessing) _triggerFlash();
    _wasProcessing = processing;
  }

  void _triggerFlash() {
    if (!mounted || reduceMotionOf(context)) return;
    _flashController.forward(from: 0);
  }

  @override
  void didUpdateWidget(covariant KeyCaptureView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.captureAllowed != widget.captureAllowed) {
      _controller.setCaptureAllowed(widget.captureAllowed);
    }
    if (oldWidget.allowAutoCapture != widget.allowAutoCapture ||
        oldWidget.autoCaptureEnabled != widget.autoCaptureEnabled) {
      _controller.setAutoCaptureEnabled(
        widget.allowAutoCapture && widget.autoCaptureEnabled,
      );
    }
    if (oldWidget.active != widget.active) {
      _controller.setActive(widget.active);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.active) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(_controller.start());
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      unawaited(_controller.suspend());
    }
  }

  @override
  void dispose() {
    _focusTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _controller.removeListener(_handleControllerState);
    _controller.dispose();
    _flashController.dispose();
    super.dispose();
  }

  void _handlePreviewTap(TapDownDetails details, CaptureGeometry? geometry) {
    if (!_controller.showPreview) return;
    final displayed = geometry?.displayedImageRect;
    if (displayed == null || displayed.isEmpty) return;
    final nx = ((details.localPosition.dx - displayed.left) / displayed.width)
        .clamp(0.0, 1.0);
    final ny = ((details.localPosition.dy - displayed.top) / displayed.height)
        .clamp(0.0, 1.0);
    unawaited(_controller.focusAt(nx, ny));
    _focusTimer?.cancel();
    setState(() {
      _focusPoint = details.localPosition;
    });
    _focusTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      setState(() => _focusPoint = null);
    });
  }

  void _handleScaleStart(ScaleStartDetails details) {
    _scaleStartZoom = _controller.zoom;
  }

  void _handleScaleUpdate(ScaleUpdateDetails details) {
    if (!_controller.hasManualControls || details.scale == 1.0) return;
    if ((details.scale - 1.0).abs() < 0.04) return;
    unawaited(_controller.setZoom(_scaleStartZoom * details.scale));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (BuildContext context, Widget? child) {
        final previewSource = widget.camera is CameraPreviewSource
            ? widget.camera as CameraPreviewSource
            : null;
        final showPreview = _controller.showPreview && previewSource != null;
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final viewport = constraints.biggest;
            final geometry = CaptureGeometry.resolve(
              viewportSize: viewport,
              previewAspectRatio: previewSource?.previewAspectRatio,
            );
            final region =
                geometry?.normalizedGuide ??
                const CaptureRegion.centeredSquare(0.86);
            _controller.setCaptureRegion(region);
            final feedback = _controller.feedback;
            final guideColor = _guideColor(feedback, _controller.showPreview);
            final exit =
                widget.onExit ??
                (Navigator.of(context).canPop()
                    ? () => Navigator.of(context).pop()
                    : null);
            return Material(
              color: Colors.black,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (showPreview)
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (TapDownDetails d) =>
                          _handlePreviewTap(d, geometry),
                      onScaleStart: _handleScaleStart,
                      onScaleUpdate: _handleScaleUpdate,
                      child: _PreviewLayer(source: previewSource),
                    )
                  else if (_controller.showPreview)
                    const SizedBox.expand()
                  else
                    _PreviewPlaceholder(controller: _controller),
                  if (_controller.showPreview)
                    IgnorePointer(
                      child: RepaintBoundary(
                        child: TweenAnimationBuilder<Color?>(
                          tween: ColorTween(end: guideColor),
                          duration: motionDuration(context, AppMotion.medium),
                          curve: AppMotion.standard,
                          builder:
                              (
                                BuildContext context,
                                Color? color,
                                Widget? child,
                              ) {
                                return CustomPaint(
                                  painter: KeyGuidePainter(
                                    color: color ?? guideColor,
                                    guideRect: geometry?.guideRect,
                                  ),
                                );
                              },
                        ),
                      ),
                    ),
                  if (_focusPoint != null)
                    Positioned(
                      left: _focusPoint!.dx - 22,
                      top: _focusPoint!.dy - 22,
                      child: IgnorePointer(
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: const Color(0xFFFFD54F),
                              width: 2,
                            ),
                          ),
                        ),
                      ),
                    ),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _TopBar(
                            header: widget.header,
                            controller: _controller,
                            sampleCount: widget.sampleCount,
                            maxSamples: widget.maxSamples,
                            allowAutoCapture: widget.allowAutoCapture,
                            onAutoCaptureChanged: widget.onAutoCaptureChanged,
                            onExit: exit,
                            onOpenSettings: widget.onOpenSettings,
                            headerAccessory: widget.headerAccessory,
                            onHelp: () =>
                                _showHelp(context, _controller.feedback),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                            child: _StatusPill(
                              feedback: feedback,
                              onTap: () =>
                                  _showHelp(context, _controller.feedback),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SafeArea(
                    top: false,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (_controller.hasManualControls &&
                              _controller.showPreview)
                            _ZoomChips(controller: _controller),
                          _CaptureControls(
                            controller: _controller,
                            onUndo: widget.onUndo,
                            onContinue: widget.onContinue,
                            continueEnabled: widget.continueEnabled,
                            onOpenCatalog: widget.onOpenCatalog,
                          ),
                        ],
                      ),
                    ),
                  ),
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _flashController,
                      builder: (BuildContext context, Widget? child) {
                        final t = _flashController.value;
                        if (t == 0) return const SizedBox.shrink();
                        return ColoredBox(
                          color: Colors.white.withAlpha(
                            (110 * (1 - t)).round(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

Color _guideColor(CameraFeedback feedback, bool previewVisible) {
  if (!previewVisible) return Colors.white38;
  switch (feedback.state) {
    case CameraFeedbackState.ready:
    case CameraFeedbackState.accepted:
      return const Color(0xFF7BE495);
    case CameraFeedbackState.searching:
    case CameraFeedbackState.processing:
      return Colors.white70;
    case CameraFeedbackState.inconsistent:
    case CameraFeedbackState.error:
      return const Color(0xFFFF8A80);
    case CameraFeedbackState.tooFar:
    case CameraFeedbackState.blurry:
    case CameraFeedbackState.lowContrast:
    case CameraFeedbackState.glare:
    case CameraFeedbackState.clipped:
    case CameraFeedbackState.moving:
      return const Color(0xFFFFD54F);
  }
}

class _PreviewLayer extends StatelessWidget {
  const _PreviewLayer({required this.source});

  final CameraPreviewSource source;

  @override
  Widget build(BuildContext context) {
    final ratio = source.previewAspectRatio;
    final aspect = ratio != null && ratio.isFinite && ratio > 0 ? ratio : 0.75;
    return RepaintBoundary(
      child: ClipRect(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: aspect * 1000,
            height: 1000,
            child: source.buildPreview(context),
          ),
        ),
      ),
    );
  }
}

class _PreviewPlaceholder extends StatelessWidget {
  const _PreviewPlaceholder({required this.controller});

  final CaptureController controller;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final starting =
        controller.stage == CaptureLifecycleStage.starting ||
        controller.stage == CaptureLifecycleStage.idle;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (starting)
            const CircularProgressIndicator(color: Colors.white70)
          else
            const Icon(
              Icons.camera_alt_outlined,
              size: 64,
              color: Colors.white38,
            ),
          const SizedBox(height: 16),
          Text(
            s.t(
              starting
                  ? 'Abriendo cámara'
                  : 'Vista previa de cámara no disponible',
            ),
            style: const TextStyle(color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.header,
    required this.controller,
    required this.sampleCount,
    required this.maxSamples,
    required this.allowAutoCapture,
    required this.onExit,
    required this.onHelp,
    this.onAutoCaptureChanged,
    this.onOpenSettings,
    this.headerAccessory,
  });

  final String? header;
  final CaptureController controller;
  final int sampleCount;
  final int maxSamples;
  final bool allowAutoCapture;
  final ValueChanged<bool>? onAutoCaptureChanged;
  final VoidCallback? onExit;
  final VoidCallback onHelp;
  final VoidCallback? onOpenSettings;
  final Widget? headerAccessory;

  @override
  Widget build(BuildContext context) {
    final ready =
        controller.modelAvailable &&
        controller.stage == CaptureLifecycleStage.ready;
    final s = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
      child: Row(
        children: <Widget>[
          if (onExit != null)
            _RoundIconButton(
              key: const ValueKey<String>('exit-button'),
              icon: Icons.close,
              tooltip: s.t('Cerrar cámara'),
              onTap: onExit,
            )
          else
            const SizedBox(width: 44),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (header != null)
                  Text(
                    header!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                      shadows: <Shadow>[
                        Shadow(blurRadius: 8, color: Colors.black87),
                      ],
                    ),
                  ),
                if (headerAccessory != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: headerAccessory!,
                  ),
                if (maxSamples > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: _ProgressDots(
                      count: sampleCount,
                      maxSamples: maxSamples,
                    ),
                  ),
              ],
            ),
          ),
          if (allowAutoCapture)
            _RoundIconButton(
              key: const ValueKey<String>('auto-toggle'),
              icon: controller.autoCaptureEnabled
                  ? Icons.auto_awesome
                  : Icons.auto_awesome_outlined,
              tooltip: s.t(
                controller.autoCaptureEnabled
                    ? 'Captura automática activada'
                    : 'Captura automática desactivada',
              ),
              active: controller.autoCaptureEnabled,
              onTap: ready
                  ? () {
                      final next = !controller.autoCaptureEnabled;
                      controller.setAutoCaptureEnabled(next);
                      onAutoCaptureChanged?.call(next);
                    }
                  : null,
            ),
          // Enrollment keeps flash in the top bar because its bottom row is
          // reserved for Undo / Continue. Identify moves it next to the shutter.
          if (controller.hasManualControls && !allowAutoCapture)
            _RoundIconButton(
              key: const ValueKey<String>('torch-button'),
              icon: controller.torchOn
                  ? Icons.flashlight_on
                  : Icons.flashlight_off,
              tooltip: s.t(
                controller.torchOn ? 'Linterna encendida' : 'Linterna apagada',
              ),
              active: controller.torchOn,
              onTap: ready ? () => unawaited(controller.toggleTorch()) : null,
            ),
          _RoundIconButton(
            key: const ValueKey<String>('help-button'),
            icon: Icons.help_outline,
            tooltip: s.t('Cómo capturar'),
            onTap: onHelp,
          ),
          if (onOpenSettings != null)
            _RoundIconButton(
              key: const ValueKey<String>('settings-button'),
              icon: Icons.settings_outlined,
              tooltip: s.t('Configuración'),
              onTap: onOpenSettings,
            ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.active = false,
    this.size = 42,
    this.iconSize = 22,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool active;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkResponse(
          onTap: onTap,
          radius: size * 0.57,
          child: AnimatedContainer(
            duration: motionDuration(context, AppMotion.fast),
            curve: AppMotion.standard,
            width: size,
            height: size,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: active
                  ? const Color(0xCC1F6F43)
                  : Colors.black.withAlpha(120),
            ),
            child: Icon(
              icon,
              size: iconSize,
              color: onTap == null ? Colors.white38 : Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.count, required this.maxSamples});

  final int count;
  final int maxSamples;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Semantics(
      label: s.tf(
        'Tomas de referencia {count} de {maxSamples}',
        <String, Object?>{'count': count, 'maxSamples': maxSamples},
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (var i = 0; i < maxSamples; i++)
            AnimatedContainer(
              duration: motionDuration(context, AppMotion.medium),
              curve: AppMotion.standard,
              width: i < count ? 14 : 8,
              height: 8,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i < count ? const Color(0xFF7BE495) : Colors.white54,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          const SizedBox(width: 6),
          Text(
            '$count / $maxSamples',
            key: const ValueKey<String>('reference-counter'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
              shadows: <Shadow>[Shadow(blurRadius: 6, color: Colors.black87)],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.feedback, required this.onTap});

  final CameraFeedback feedback;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final message = s.localizeMessage(feedback.shortMessage);
    final isRejection = feedback.persistent;
    final color =
        isRejection &&
            (feedback.state == CameraFeedbackState.searching ||
                feedback.state == CameraFeedbackState.processing)
        ? const Color(0xDD7A5200)
        : _feedbackColor(feedback.state);
    final Widget pill = Semantics(
      button: true,
      label: message,
      child: GestureDetector(
        key: const ValueKey<String>('camera-feedback'),
        onTap: onTap,
        child: AnimatedContainer(
          duration: motionDuration(context, AppMotion.medium),
          curve: AppMotion.standard,
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x55000000),
                blurRadius: 10,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                _feedbackIcon(feedback.state),
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (isRejection) {
      return KeyedSubtree(
        key: const ValueKey<String>('shot-rejected-banner'),
        child: pill,
      );
    }
    return pill;
  }
}

Color _feedbackColor(CameraFeedbackState state) {
  switch (state) {
    case CameraFeedbackState.ready:
    case CameraFeedbackState.accepted:
      return const Color(0xDD1F6F43);
    case CameraFeedbackState.inconsistent:
    case CameraFeedbackState.error:
      return const Color(0xE6B3261E);
    case CameraFeedbackState.tooFar:
    case CameraFeedbackState.blurry:
    case CameraFeedbackState.lowContrast:
    case CameraFeedbackState.glare:
    case CameraFeedbackState.clipped:
    case CameraFeedbackState.moving:
      return const Color(0xDD7A5200);
    case CameraFeedbackState.searching:
    case CameraFeedbackState.processing:
      return const Color(0xCC161616);
  }
}

IconData _feedbackIcon(CameraFeedbackState state) {
  switch (state) {
    case CameraFeedbackState.ready:
      return Icons.check_circle_outline;
    case CameraFeedbackState.accepted:
      return Icons.check_circle;
    case CameraFeedbackState.processing:
      return Icons.hourglass_top;
    case CameraFeedbackState.inconsistent:
      return Icons.error_outline;
    case CameraFeedbackState.error:
      return Icons.warning_amber_outlined;
    case CameraFeedbackState.blurry:
    case CameraFeedbackState.moving:
      return Icons.blur_on;
    case CameraFeedbackState.lowContrast:
      return Icons.contrast;
    case CameraFeedbackState.glare:
      return Icons.wb_sunny_outlined;
    case CameraFeedbackState.clipped:
      return Icons.crop_free;
    case CameraFeedbackState.tooFar:
    case CameraFeedbackState.searching:
      return Icons.center_focus_weak;
  }
}

class _ZoomChips extends StatelessWidget {
  const _ZoomChips({required this.controller});

  final CaptureController controller;

  @override
  Widget build(BuildContext context) {
    Widget chip(double value, String label) {
      final selected = (controller.zoom - value).abs() < 0.15;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: GestureDetector(
          key: ValueKey<String>('zoom-${value.round()}x'),
          onTap: () => unawaited(controller.setZoom(value)),
          child: AnimatedContainer(
            duration: motionDuration(context, AppMotion.fast),
            curve: AppMotion.standard,
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected ? Colors.white : Colors.black.withAlpha(120),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.black : Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[chip(1.0, '1×'), chip(2.0, '2×')],
      ),
    );
  }
}

class _CaptureControls extends StatelessWidget {
  const _CaptureControls({
    required this.controller,
    required this.onUndo,
    required this.onContinue,
    required this.continueEnabled,
    required this.onOpenCatalog,
  });

  final CaptureController controller;
  final VoidCallback? onUndo;
  final VoidCallback? onContinue;
  final bool continueEnabled;
  final VoidCallback? onOpenCatalog;

  @override
  Widget build(BuildContext context) {
    final canCapture = controller.canCapture;
    final processing = controller.isProcessing;
    final ready =
        controller.modelAvailable &&
        controller.stage == CaptureLifecycleStage.ready;
    final s = AppStrings.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          SizedBox(
            width: 72,
            child: onUndo != null
                ? _SideControl(
                    buttonKey: const ValueKey<String>('undo-button'),
                    icon: Icons.undo,
                    tooltip: s.t('Repetir última toma'),
                    label: s.t('Deshacer'),
                    onTap: controller.isProcessing ? null : onUndo,
                  )
                : controller.hasManualControls
                ? _SideControl(
                    buttonKey: const ValueKey<String>('torch-button'),
                    icon: controller.torchOn
                        ? Icons.flashlight_on
                        : Icons.flashlight_off,
                    tooltip: s.t(
                      controller.torchOn
                          ? 'Linterna encendida'
                          : 'Linterna apagada',
                    ),
                    label: s.t('Flash'),
                    active: controller.torchOn,
                    onTap: ready
                        ? () => unawaited(controller.toggleTorch())
                        : null,
                  )
                : null,
          ),
          Semantics(
            button: true,
            enabled: canCapture,
            label: s.t('Tomar foto de la llave'),
            child: GestureDetector(
              key: const ValueKey<String>('capture-button'),
              onTap: canCapture
                  ? () => unawaited(controller.captureNow())
                  : null,
              child: AnimatedScale(
                scale: processing ? 0.9 : 1.0,
                duration: motionDuration(context, AppMotion.fast),
                curve: AppMotion.standard,
                child: AnimatedContainer(
                  duration: motionDuration(context, AppMotion.fast),
                  curve: AppMotion.standard,
                  width: 82,
                  height: 82,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: canCapture ? Colors.white : Colors.white38,
                      width: 4,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: AnimatedContainer(
                      duration: motionDuration(context, AppMotion.fast),
                      curve: AppMotion.standard,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: canCapture ? Colors.white : Colors.white24,
                      ),
                      child: processing
                          ? const Padding(
                              padding: EdgeInsets.all(12),
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: Colors.black54,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(
            width: 72,
            child: onContinue != null
                ? _SideControl(
                    buttonKey: const ValueKey<String>('continue-button'),
                    icon: Icons.check,
                    tooltip: s.t('Continuar'),
                    label: s.t('Continuar'),
                    active: continueEnabled,
                    onTap: continueEnabled && !controller.isProcessing
                        ? onContinue
                        : null,
                  )
                : onOpenCatalog != null
                ? _SideControl(
                    buttonKey: const ValueKey<String>('catalog-button'),
                    icon: Icons.key_outlined,
                    tooltip: s.t('Catálogo de llaves'),
                    label: s.t('Catálogo'),
                    onTap: onOpenCatalog,
                  )
                : null,
          ),
        ],
      ),
    );
  }
}

class _SideControl extends StatelessWidget {
  const _SideControl({
    required this.buttonKey,
    required this.icon,
    required this.tooltip,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String tooltip;
  final String label;
  final VoidCallback? onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _RoundIconButton(
          key: buttonKey,
          icon: icon,
          tooltip: tooltip,
          active: active,
          onTap: onTap,
          size: 58,
          iconSize: 29,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

void _showHelp(BuildContext context, CameraFeedback feedback) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    sheetAnimationStyle: kAppSheetAnimationStyle,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (BuildContext sheetContext) {
      final theme = Theme.of(sheetContext);
      final s = AppStrings.of(sheetContext);
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                s.localizeMessage(feedback.shortMessage),
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (feedback.details != null &&
                  feedback.details!.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  s.localizeMessage(feedback.details!),
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 18),
              Text(
                s.t('Cómo capturar una llave'),
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                s.t(
                  '• Sujeta la llave por la cabeza o el llavero, o colócala sobre una superficie que contraste con ella.\n'
                  '• Pon la pala y los dientes dentro de la guía en cualquier ángulo. No tapes los dientes con los dedos.\n'
                  '• Coloca la pala de la llave bajo la cruz del centro de la guía: ese punto toma su color para recortar la llave.\n'
                  '• Sujeta el teléfono aproximadamente encima de la pala. No hace falta un tapete impreso.\n'
                  '• Toma dos o tres fotos cambiando el ángulo o girando la llave entre tomas. Las llaves giradas o al revés se reconocen automáticamente.\n'
                  '• Toca la vista previa para enfocar, pellizca para acercar o usa los botones 1× y 2×.',
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Key Library ${AppVersion.display}',
                key: const ValueKey<String>('help-app-version'),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: Text(s.t('Entendido')),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
