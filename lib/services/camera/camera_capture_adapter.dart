import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../domain/ports/camera_capture.dart';
import 'camera_preview_source.dart';

class CameraCaptureAdapter
    implements CameraCapture, CameraPreviewSource, CameraControls {
  CameraCaptureAdapter();

  final StreamController<RawPreviewFrame> _frames =
      StreamController<RawPreviewFrame>.broadcast();

  CameraController? _controller;
  CameraPermissionStatus _status = CameraPermissionStatus.unavailable;
  bool _streaming = false;
  bool _permanentlyDisposed = false;
  double _minZoom = 1.0;
  double _maxZoom = 1.0;
  Future<void> _tail = Future<void>.value();

  @override
  CameraPermissionStatus get status => _status;

  @override
  Stream<RawPreviewFrame> get previewFrames => _frames.stream;

  Future<T> _serialize<T>(Future<T> Function() operation) {
    final completer = Completer<T>();
    _tail = _tail.then((_) async {
      try {
        completer.complete(await operation());
      } on Object catch (error, stackTrace) {
        completer.completeError(error, stackTrace);
      }
    });
    return completer.future;
  }

  @override
  Future<CameraPermissionStatus> initialize() {
    return _serialize(() async {
      if (_permanentlyDisposed) {
        _status = CameraPermissionStatus.unavailable;
        return _status;
      }
      final existing = _controller;
      if (existing != null && existing.value.isInitialized) {
        _status = CameraPermissionStatus.granted;
        return _status;
      }

      CameraController? created;
      try {
        final cameras = await availableCameras();
        if (cameras.isEmpty) {
          _status = CameraPermissionStatus.unavailable;
          return _status;
        }
        CameraDescription? selected;
        for (final camera in cameras) {
          if (camera.lensDirection == CameraLensDirection.back) {
            selected = camera;
            break;
          }
        }
        selected ??= cameras.first;
        final imageFormat = defaultTargetPlatform == TargetPlatform.android
            ? ImageFormatGroup.yuv420
            : ImageFormatGroup.bgra8888;
        created = CameraController(
          selected,
          ResolutionPreset.veryHigh,
          enableAudio: false,
          imageFormatGroup: imageFormat,
        );
        await created.initialize();
        await _configureAutoFocus(created);
        try {
          _minZoom = await created.getMinZoomLevel();
          _maxZoom = await created.getMaxZoomLevel();
        } on Object {
          _minZoom = 1.0;
          _maxZoom = 1.0;
        }
        if (!_minZoom.isFinite || _minZoom <= 0) _minZoom = 1.0;
        if (!_maxZoom.isFinite || _maxZoom < _minZoom) _maxZoom = _minZoom;
        if (_permanentlyDisposed) {
          await created.dispose();
          _status = CameraPermissionStatus.unavailable;
          return _status;
        }
        _controller = created;
        _status = CameraPermissionStatus.granted;
      } on CameraException catch (error) {
        _status = _mapCameraError(error);
        if (created != null) {
          try {
            await created.dispose();
          } on Object {
            _status = _status;
          }
        }
        _controller = null;
      } on Object {
        _status = CameraPermissionStatus.unavailable;
        if (created != null) {
          try {
            await created.dispose();
          } on Object {
            _status = _status;
          }
        }
        _controller = null;
      }
      return _status;
    });
  }

  Future<void> _configureAutoFocus(CameraController controller) async {
    try {
      await controller.setFocusMode(FocusMode.auto);
    } on Object {}
    try {
      await controller.setExposureMode(ExposureMode.auto);
    } on Object {}
  }

  CameraPermissionStatus _mapCameraError(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
        return CameraPermissionStatus.denied;
      case 'CameraAccessRestricted':
        return CameraPermissionStatus.restricted;
      default:
        return CameraPermissionStatus.unavailable;
    }
  }

  @override
  Future<void> startPreviewFrames() {
    return _serialize(() async {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) return;
      await _configureAutoFocus(controller);
      await _startStreamingOn(controller);
    });
  }

  Future<void> _startStreamingOn(CameraController controller) async {
    if (_streaming || _permanentlyDisposed) return;
    bool supported = false;
    try {
      supported = controller.supportsImageStreaming();
    } on Object {
      supported = false;
    }
    if (!supported) return;
    try {
      await controller.startImageStream(_handlePlatformImage);
      _streaming = true;
    } on Object {
      _streaming = false;
    }
  }

  void _handlePlatformImage(CameraImage image) {
    if (_frames.isClosed) return;
    final format = switch (image.format.group) {
      ImageFormatGroup.bgra8888 => CameraPixelFormat.bgra8888,
      ImageFormatGroup.yuv420 => CameraPixelFormat.yuv420Planar,
      ImageFormatGroup.nv21 => CameraPixelFormat.nv21SemiPlanar,
      ImageFormatGroup.jpeg => CameraPixelFormat.unknown,
      ImageFormatGroup.unknown => CameraPixelFormat.unknown,
    };
    if (image.planes.isEmpty) return;
    final frame = RawPreviewFrame(
      width: image.width,
      height: image.height,
      format: format,
      planes: image.planes.map((plane) => plane.bytes).toList(growable: false),
      bytesPerRow: image.planes
          .map((plane) => plane.bytesPerRow)
          .toList(growable: false),
      bytesPerPixel: image.planes
          .map((plane) => plane.bytesPerPixel ?? 0)
          .toList(growable: false),
      timestampMs: DateTime.now().millisecondsSinceEpoch,
    );
    _frames.add(frame);
  }

  @override
  Future<void> stopPreviewFrames() {
    return _serialize(() async {
      final controller = _controller;
      if (controller == null) return;
      await _stopStreamingOn(controller);
    });
  }

  Future<void> _stopStreamingOn(CameraController controller) async {
    if (!_streaming) return;
    _streaming = false;
    try {
      if (controller.value.isInitialized &&
          controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
    } on Object {
      _streaming = false;
    }
  }

  @override
  Future<CapturedPhoto> captureStill() {
    return _serialize(() async {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) {
        throw StateError('Camera is not initialized.');
      }
      final wasStreaming = _streaming;
      if (wasStreaming) await _stopStreamingOn(controller);
      XFile? capturedFile;
      try {
        capturedFile = await controller.takePicture();
        final bytes = await capturedFile.readAsBytes();
        if (bytes.isEmpty) {
          throw StateError('Camera returned an empty image.');
        }
        return CapturedPhoto(bytes: bytes);
      } finally {
        if (capturedFile != null) {
          try {
            final file = File(capturedFile.path);
            if (await file.exists()) await file.delete();
          } on Object {
            capturedFile = capturedFile;
          }
        }
        if (identical(_controller, controller) &&
            !_permanentlyDisposed &&
            controller.value.isInitialized) {
          // Re-arm continuous AF after the still capture so the preview does
          // not stay locked on the previous focus distance.
          await _configureAutoFocus(controller);
          if (wasStreaming) await _startStreamingOn(controller);
        }
      }
    });
  }

  @override
  Future<void> pause() {
    return _serialize(() async {
      final controller = _controller;
      _controller = null;
      if (controller == null) return;
      await _stopStreamingOn(controller);
      try {
        await controller.dispose();
      } on Object {
        _controller = null;
      }
    });
  }

  @override
  Future<void> dispose() {
    return _serialize(() async {
      _permanentlyDisposed = true;
      final controller = _controller;
      _controller = null;
      if (controller != null) {
        await _stopStreamingOn(controller);
        try {
          await controller.dispose();
        } on Object {
          _controller = null;
        }
      }
      if (!_frames.isClosed) await _frames.close();
    });
  }

  @override
  double? get previewAspectRatio {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return null;
    final orientation = controller.value.deviceOrientation.name;
    final landscape =
        orientation == 'landscapeLeft' || orientation == 'landscapeRight';
    final sensorAspect = controller.value.aspectRatio;
    if (!sensorAspect.isFinite || sensorAspect <= 0) return null;
    return landscape ? sensorAspect : 1 / sensorAspect;
  }

  @override
  double get minimumZoom => _minZoom;

  @override
  double get maximumZoom => _maxZoom;

  @override
  Future<void> focusAt(double normalizedX, double normalizedY) {
    return _serialize(() async {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) return;
      final point = Offset(
        normalizedX.clamp(0.0, 1.0),
        normalizedY.clamp(0.0, 1.0),
      );
      try {
        await controller.setFocusMode(FocusMode.auto);
        await controller.setFocusPoint(point);
        await controller.setExposurePoint(point);
        await controller.setFocusMode(FocusMode.auto);
      } on Object {
        // Some devices or camera modes do not expose tap-to-focus.
      }
    });
  }

  @override
  Future<void> refocus() {
    return _serialize(() async {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) return;
      try {
        await controller.setFocusMode(FocusMode.auto);
        await controller.setFocusPoint(const Offset(0.5, 0.5));
        await controller.setExposurePoint(const Offset(0.5, 0.5));
        await controller.setFocusMode(FocusMode.auto);
      } on Object {
        // Auto focus is best-effort; some lenses are fixed-focus.
      }
    });
  }

  @override
  Future<void> setZoom(double zoom) {
    return _serialize(() async {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) return;
      final target = zoom.clamp(_minZoom, _maxZoom).toDouble();
      try {
        await controller.setZoomLevel(target);
      } on Object {
        // Zoom is optional; ignore unsupported requests.
      }
    });
  }

  @override
  Future<void> setTorchEnabled(bool enabled) {
    return _serialize(() async {
      final controller = _controller;
      if (controller == null || !controller.value.isInitialized) return;
      try {
        await controller.setFlashMode(
          enabled ? FlashMode.torch : FlashMode.off,
        );
      } on Object {
        // Torches are optional and unavailable on some devices.
      }
    });
  }

  @override
  Widget buildPreview(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.expand();
    }
    return CameraPreview(controller);
  }
}
