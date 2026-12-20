import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:offline_key_identifier/domain/models/processed_key_image.dart';
import 'package:offline_key_identifier/services/ml/ml_worker_client.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

/// Small synthetic JPEG that passes the dimple pipeline (bright blade with a
/// column of dark dimples on a dark background).
Uint8List _syntheticDimpleJpeg() {
  final image = img.Image(width: 640, height: 640, numChannels: 3);
  const circles = <(int, int, double)>[
    (320, 190, 8),
    (320, 250, 9),
    (320, 320, 8),
    (320, 380, 10),
    (320, 440, 7),
  ];
  for (var y = 0; y < 640; y++) {
    for (var x = 0; x < 640; x++) {
      var luma = 18;
      if (x >= 250 && x < 390 && y >= 150 && y < 500) luma = 150;
      for (final c in circles) {
        final dx = x - c.$1;
        final dy = y - c.$2;
        if (dx * dx + dy * dy <= (c.$3 * 1.9) * (c.$3 * 1.9)) {
          luma = 55;
        }
      }
      image.setPixelRgb(x, y, luma, luma, luma);
    }
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 92));
}

void main() {
  test(
    'worker reuses the cached preprocessed image for the descriptor',
    () async {
      final client = MlWorkerClient();
      addTearDown(client.dispose);
      await client.initialize();

      final jpeg = _syntheticDimpleJpeg();
      final first = await client.preprocessDimple(jpeg);
      expect(first.image, isNotNull, reason: '${first.issues}');
      final image = first.image!;
      expect(image.cacheToken, isNotNull);

      // Cached path: only the token travels back to the worker.
      final cachedVector = await client.embedDimple(image);
      expect(cachedVector, hasLength(PipelineContract.dimpleDimensions));

      // Fallback path: the same rgb/mask are sent again without a token.
      final uncached = ProcessedKeyImage(
        width: image.width,
        height: image.height,
        rgb: image.rgb,
        mask: image.mask,
      );
      final uncachedVector = await client.embedDimple(uncached);
      expect(uncachedVector, hasLength(cachedVector.length));
      for (var i = 0; i < cachedVector.length; i++) {
        expect(uncachedVector[i], closeTo(cachedVector[i], 1e-12));
      }

      // A second capture gets a new token and evicts nothing needed.
      final second = await client.preprocessDimple(jpeg);
      expect(second.image, isNotNull, reason: '${second.issues}');
      expect(second.image!.cacheToken, isNot(image.cacheToken));
      final secondVector = await client.embedDimple(second.image!);
      expect(secondVector, hasLength(cachedVector.length));
    },
  );
}
