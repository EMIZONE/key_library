import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/ports/camera_capture.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/features/capture/camera_feedback.dart';
import 'package:offline_key_identifier/features/capture/capture_controller.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

import '../support/fakes.dart';

class _ControlsCamera extends FakeCameraCapture implements CameraControls {
  double lastZoom = 1.0;
  bool zoomFailed = false;

  @override
  double get minimumZoom => 1.0;

  @override
  double get maximumZoom => 5.0;

  int refocusCalls = 0;

  @override
  Future<void> focusAt(double normalizedX, double normalizedY) async {}

  @override
  Future<void> refocus() async {
    refocusCalls++;
  }

  @override
  Future<void> setZoom(double zoom) async {
    if (zoomFailed) throw StateError('no zoom');
    lastZoom = zoom;
  }

  @override
  Future<void> setTorchEnabled(bool enabled) async {}
}

void main() {
  test(
    'capture starts at 2x zoom and auto capture enabled by default',
    () async {
      final camera = _ControlsCamera();
      final controller = CaptureController(
        capture: camera,
        preprocessor: FakeImagePreprocessor(
          PreprocessSuccess(testProcessedImage()),
        ),
        extractor: FakeEmbeddingExtractor(
          dimensions: PipelineContract.dimensions,
        ),
        onCaptured: (_) async => const CaptureAccepted(),
      );
      addTearDown(controller.dispose);
      expect(controller.autoCaptureEnabled, isTrue);

      await controller.start();
      expect(camera.lastZoom, closeTo(2.0, 1e-6));
      expect(controller.zoom, closeTo(2.0, 1e-6));
      await controller.refocus();
      expect(camera.refocusCalls, 1);
    },
  );

  test(
    'capture falls back to the minimum zoom when 2x is unsupported',
    () async {
      final camera = _ControlsCamera()..zoomFailed = true;
      final controller = CaptureController(
        capture: camera,
        preprocessor: FakeImagePreprocessor(
          PreprocessSuccess(testProcessedImage()),
        ),
        extractor: FakeEmbeddingExtractor(
          dimensions: PipelineContract.dimensions,
        ),
        onCaptured: (_) async => const CaptureAccepted(),
      );
      addTearDown(controller.dispose);
      await controller.start();
      expect(controller.zoom, 1.0);
    },
  );
}
