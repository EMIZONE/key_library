import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/models/capture_region.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/services/ml/ml_worker_client.dart';
import 'package:offline_key_identifier/services/ml/worker_image_preprocessor.dart';
import 'package:offline_key_identifier/services/ml/worker_protocol.dart';

import '../../support/fakes.dart';

class _FakeWorkerClient extends MlWorkerClient {
  _FakeWorkerClient(this.result);

  final PreprocessWorkerResult result;

  @override
  Future<PreprocessWorkerResult> preprocess(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    return result;
  }
}

void main() {
  test(
    'forwards worker thumbnail and detection bytes to the capture flow',
    () async {
      final image = testProcessedImage();
      final thumbnail = Uint8List.fromList(<int>[1, 2, 3, 4]);
      final diagnostic = Uint8List.fromList(<int>[5, 6, 7, 8, 9]);
      final preprocessor = WorkerImagePreprocessor(
        _FakeWorkerClient(
          PreprocessWorkerResult.success(
            image,
            thumbnailJpeg: thumbnail,
            diagnosticJpeg: diagnostic,
          ),
        ),
      );

      final outcome = await preprocessor.process(Uint8List(0));
      expect(outcome, isA<PreprocessSuccess>());
      final success = outcome as PreprocessSuccess;
      expect(success.image, same(image));
      expect(success.thumbnailJpeg, same(thumbnail));
      expect(success.diagnosticJpeg, same(diagnostic));
    },
  );

  test('forwards worker failures without images', () async {
    final preprocessor = WorkerImagePreprocessor(
      _FakeWorkerClient(
        const PreprocessWorkerResult.failure(<CaptureIssue>[
          CaptureIssue.keyClipped,
        ]),
      ),
    );
    final outcome = await preprocessor.process(Uint8List(0));
    expect(outcome, isA<PreprocessFailure>());
    expect(
      (outcome as PreprocessFailure).quality.issues,
      contains(CaptureIssue.keyClipped),
    );
  });
}
