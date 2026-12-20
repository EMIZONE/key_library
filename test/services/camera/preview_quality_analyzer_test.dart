import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/ports/camera_capture.dart';
import 'package:offline_key_identifier/services/camera/preview_quality_analyzer.dart';

RawPreviewFrame _bgraFrame(
  int width,
  int height,
  int Function(int x, int y) luma,
) {
  final bytes = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final value = luma(x, y).clamp(0, 255);
      final index = (y * width + x) * 4;
      bytes[index] = value;
      bytes[index + 1] = value;
      bytes[index + 2] = value;
      bytes[index + 3] = 255;
    }
  }
  return RawPreviewFrame(
    width: width,
    height: height,
    format: CameraPixelFormat.bgra8888,
    planes: <Uint8List>[bytes],
    bytesPerRow: <int>[width * 4],
    bytesPerPixel: <int>[4],
    timestampMs: 1,
  );
}

void main() {
  test('allows a bright key on a black background', () {
    final analyzer = PreviewQualityAnalyzer();
    final frame = _bgraFrame(96, 96, (x, y) {
      if (x >= 20 && x < 76 && y >= 38 && y < 58) return 240;
      return 5;
    });
    final quality = analyzer.analyze(frame);
    expect(quality.issues, isNot(contains(CaptureIssue.tooDark)));
    expect(quality.issues, isNot(contains(CaptureIssue.unsteady)));
  });

  test('still flags a nearly uniform dark frame', () {
    final analyzer = PreviewQualityAnalyzer();
    final frame = _bgraFrame(96, 96, (x, y) => 8);
    final quality = analyzer.analyze(frame);
    expect(quality.issues, contains(CaptureIssue.tooDark));
  });
}
