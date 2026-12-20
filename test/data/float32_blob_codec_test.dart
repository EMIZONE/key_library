import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/data/repositories/float32_blob_codec.dart';

void main() {
  group('Float32BlobCodec', () {
    test('round-trips a vector as little-endian Float32', () {
      final vector = <double>[0.5, -0.25, 0.75, 0.0];
      final blob = Float32BlobCodec.encode(vector);
      expect(blob.length, 16);
      expect(blob[0], 0x00);
      expect(blob[1], 0x00);
      expect(blob[2], 0x00);
      expect(blob[3], 0x3f);
      final decoded = Float32BlobCodec.decode(blob, expectedDimensions: 4);
      for (var i = 0; i < vector.length; i++) {
        expect(decoded[i], closeTo(vector[i], 1e-7));
      }
    });

    test('rejects non-finite input', () {
      expect(
        () => Float32BlobCodec.encode(<double>[double.nan]),
        throwsArgumentError,
      );
      expect(
        () => Float32BlobCodec.encode(<double>[double.infinity]),
        throwsArgumentError,
      );
    });

    test('rejects malformed blobs', () {
      expect(
        () => Float32BlobCodec.decode(<int>[1, 2, 3]),
        throwsFormatException,
      );
      expect(
        () => Float32BlobCodec.decode(Uint8List(8), expectedDimensions: 3),
        throwsFormatException,
      );
      final infinityBytes = Float32BlobCodec.encode(<double>[1.0]);
      infinityBytes[3] = 0x7f;
      infinityBytes[2] = 0x80;
      expect(
        () => Float32BlobCodec.decode(infinityBytes),
        throwsFormatException,
      );
    });
  });
}
