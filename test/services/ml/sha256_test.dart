import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/ml/sha256.dart';

void main() {
  group('sha256Hex', () {
    test('matches known empty-input vector', () {
      expect(
        sha256Hex(const <int>[]),
        'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855',
      );
    });

    test('matches known abc vector', () {
      expect(
        sha256Hex('abc'.codeUnits),
        'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad',
      );
    });

    test('matches quick brown fox vector', () {
      expect(
        sha256Hex('The quick brown fox jumps over the lazy dog'.codeUnits),
        'd7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592',
      );
    });
  });
}
