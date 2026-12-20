import 'dart:typed_data';

import '../../domain/models/embedding_math.dart';

const double _maxFloat32 = 3.4028234663852886e38;

class Float32BlobCodec {
  const Float32BlobCodec._();

  static Uint8List encode(List<double> vector) {
    if (!hasOnlyFiniteValues(vector)) {
      throw ArgumentError('Cannot encode a vector with non-finite values.');
    }
    for (final value in vector) {
      if (value.abs() > _maxFloat32) {
        throw ArgumentError('Vector value exceeds the Float32 range.');
      }
    }
    final data = ByteData(vector.length * 4);
    for (var i = 0; i < vector.length; i++) {
      data.setFloat32(i * 4, vector[i], Endian.little);
    }
    return data.buffer.asUint8List();
  }

  static List<double> decode(List<int> blob, {int? expectedDimensions}) {
    if (blob.length % 4 != 0) {
      throw const FormatException(
        'Float32 blob length must be divisible by 4.',
      );
    }
    final dimensions = blob.length ~/ 4;
    if (expectedDimensions != null && dimensions != expectedDimensions) {
      throw FormatException(
        'Float32 blob has $dimensions values, expected $expectedDimensions.',
      );
    }
    final data = ByteData.sublistView(Uint8List.fromList(blob));
    final vector = List<double>.generate(
      dimensions,
      (int i) => data.getFloat32(i * 4, Endian.little),
      growable: false,
    );
    if (!hasOnlyFiniteValues(vector)) {
      throw const FormatException('Float32 blob contains a non-finite value.');
    }
    return vector;
  }
}
