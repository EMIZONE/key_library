import 'dart:typed_data';

enum CameraPermissionStatus { granted, denied, restricted, unavailable }

enum CameraPixelFormat {
  bgra8888,
  yuv420Planar,
  nv21SemiPlanar,
  nv12SemiPlanar,
  unknown,
}

class CapturedPhoto {
  const CapturedPhoto({required this.bytes});

  final Uint8List bytes;
}

class RawPreviewFrame {
  RawPreviewFrame({
    required this.width,
    required this.height,
    required this.format,
    required this.planes,
    required this.bytesPerRow,
    required this.bytesPerPixel,
    required this.timestampMs,
  });

  final int width;
  final int height;
  final CameraPixelFormat format;
  final List<Uint8List> planes;
  final List<int> bytesPerRow;
  final List<int> bytesPerPixel;
  final int timestampMs;
}

/// Optional hardware controls implemented by camera adapters that support them.
///
/// Controllers probe for this interface so fake or minimal capture adapters
/// continue to work without implementing unsupported controls.
abstract interface class CameraControls {
  Future<void> focusAt(double normalizedX, double normalizedY);

  /// Re-arms continuous auto focus at the centre of the frame (used
  /// periodically and when the preview looks blurred).
  Future<void> refocus();

  Future<void> setZoom(double zoom);

  Future<void> setTorchEnabled(bool enabled);

  double get minimumZoom;

  double get maximumZoom;
}

abstract class CameraCapture {
  CameraPermissionStatus get status;

  Future<CameraPermissionStatus> initialize();

  Stream<RawPreviewFrame> get previewFrames;

  Future<void> startPreviewFrames();

  Future<void> stopPreviewFrames();

  Future<CapturedPhoto> captureStill();

  Future<void> pause();

  Future<void> dispose();
}
