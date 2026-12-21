import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/processed_key_image.dart';
import 'package:offline_key_identifier/domain/models/vector_math.dart';
import 'package:offline_key_identifier/services/ml/teeth_profile_extractor.dart';

ProcessedKeyImage _bladeImage({
  required List<bool> topTeeth,
  required List<bool> bottomTeeth,
  int topBase = 96,
  int bottomBase = 128,
  int toothDepth = 7,
}) {
  const width = 224;
  const height = 224;
  final mask = Uint8List(width * height);
  for (var x = 0; x < width; x++) {
    final top = topBase - (topTeeth[x] ? toothDepth : 0);
    final bottom = bottomBase + (bottomTeeth[x] ? toothDepth : 0);
    for (var y = top; y <= bottom; y++) {
      mask[y * width + x] = 255;
    }
  }
  return ProcessedKeyImage(
    width: width,
    height: height,
    rgb: Uint8List(width * height * 3),
    mask: mask,
  );
}

List<bool> _teeth(List<(int, int)> ranges) {
  final result = List<bool>.filled(224, false);
  for (final (start, end) in ranges) {
    for (var x = start; x <= end; x++) {
      result[x] = true;
    }
  }
  return result;
}

void main() {
  const extractor = TeethProfileExtractor();

  test('builds a normalized 768-value high-resolution profile', () {
    final profile = extractor.extract(
      _bladeImage(
        topTeeth: _teeth(const <(int, int)>[(30, 38), (110, 120)]),
        bottomTeeth: _teeth(const <(int, int)>[(70, 78), (160, 170)]),
      ),
    );
    expect(profile, hasLength(768));
    expect(isUnitNorm(profile), isTrue);
    expect(cosineFromUnitVectors(profile, profile), closeTo(1.0, 1e-12));
  });

  test('keeps narrow teeth sharp instead of blurring their depth away', () {
    const width = 512;
    const height = 256;
    final mask = Uint8List(width * height);
    for (var x = 0; x < width; x++) {
      final top = (x >= 200 && x < 208) ? 76 : 100;
      for (var y = top; y <= 180; y++) {
        mask[y * width + x] = 255;
      }
    }
    final image = ProcessedKeyImage(
      width: width,
      height: height,
      rgb: Uint8List(width * height * 3),
      mask: mask,
    );
    double maxMagnitude(List<double> profile) {
      var result = 0.0;
      for (final value in profile) {
        if (value.abs() > result) result = value.abs();
      }
      return result;
    }

    double maxSlope(List<double> profile) {
      final columns = profile.length ~/ 2;
      var result = 0.0;
      for (var edge = 0; edge < 2; edge++) {
        final offset = edge * columns;
        for (var i = 1; i < columns; i++) {
          final step = (profile[offset + i] - profile[offset + i - 1]).abs();
          if (step > result) result = step;
        }
      }
      return result;
    }

    final sharp = extractor.extract(image);
    final blurred = const TeethProfileExtractor(
      smoothingRadius: 5,
    ).extract(image);
    expect(maxMagnitude(sharp), greaterThan(0.30));
    // Blurring widens the cut and makes its edge noticeably less steep.
    expect(maxSlope(sharp), greaterThan(maxSlope(blurred) * 2.5));
  });

  test('descriptor stays comparable across spine and fallback modes', () {
    const width = 512;
    const height = 256;
    final mask = Uint8List(width * height);
    for (var x = 0; x < width; x++) {
      final top = (x >= 200 && x < 212) || (x >= 330 && x < 342) ? 80 : 100;
      for (var y = top; y <= 180; y++) {
        mask[y * width + x] = 255;
      }
    }
    List<double> profile(KeySpineSide side) {
      return extractor.extract(
        ProcessedKeyImage(
          width: width,
          height: height,
          rgb: Uint8List(width * height * 3),
          mask: mask,
          spineSide: side,
        ),
      );
    }

    final fallback = profile(KeySpineSide.none);
    final bottom = profile(KeySpineSide.bottom);
    final top = profile(KeySpineSide.top);
    expect(cosineFromUnitVectors(fallback, bottom), closeTo(1.0, 1e-6));
    expect(cosineFromUnitVectors(fallback, top), closeTo(1.0, 1e-6));
    expect(cosineFromUnitVectors(bottom, top), closeTo(1.0, 1e-6));
  });

  test('spine shoulder detection trims a wide head from the profile', () {
    const width = 512;
    const height = 256;
    ProcessedKeyImage image({required bool withHead}) {
      final mask = Uint8List(width * height);
      for (var x = 0; x < width; x++) {
        if (x < 90 && !withHead) continue;
        final top = x < 90 ? 30 : (x >= 230 && x < 244 ? 72 : 100);
        final bottom = x < 90 ? 226 : 170;
        for (var y = top; y <= bottom; y++) {
          mask[y * width + x] = 255;
        }
      }
      return ProcessedKeyImage(
        width: width,
        height: height,
        rgb: Uint8List(width * height * 3),
        mask: mask,
        spineSide: KeySpineSide.bottom,
      );
    }

    final withHead = extractor.extract(image(withHead: true));
    final withoutHead = extractor.extract(image(withHead: false));
    expect(cosineFromUnitVectors(withHead, withoutHead), closeTo(1.0, 1e-6));
  });

  test('trims a wider head at the leading side of the profile', () {
    const width = 512;
    const height = 256;
    ProcessedKeyImage image({required bool withHead}) {
      final mask = Uint8List(width * height);
      for (var x = 0; x < width; x++) {
        if (x < 80 && !withHead) continue;
        final top = x < 80 ? 40 : (x >= 220 && x < 232 ? 85 : 100);
        final bottom = x < 80 ? 220 : 160;
        for (var y = top; y <= bottom; y++) {
          mask[y * width + x] = 255;
        }
      }
      return ProcessedKeyImage(
        width: width,
        height: height,
        rgb: Uint8List(width * height * 3),
        mask: mask,
        spineSide: KeySpineSide.bottom,
      );
    }

    final withHead = extractor.extract(image(withHead: true));
    final withoutHead = extractor.extract(image(withHead: false));
    expect(cosineFromUnitVectors(withHead, withoutHead), closeTo(1.0, 1e-9));
  });

  test('interpolates antialiased coverage at subpixel edges', () {
    const width = 256;
    const height = 128;
    final mask = Uint8List(width * height);
    for (var x = 0; x < width; x++) {
      // Top boundary crosses half coverage inside a fractional pixel.
      mask[20 * width + x] = 64;
      mask[21 * width + x] = 192;
      mask[22 * width + x] = 255;
      mask[23 * width + x] = 255;
      for (var y = 24; y <= 90; y++) {
        mask[y * width + x] = 255;
      }
      mask[91 * width + x] = 128;
      mask[92 * width + x] = 0;
      // Add a tooth with partial coverage on its sloping edge.
      if (x >= 100 && x < 130) {
        mask[10 * width + x] = 191;
        mask[11 * width + x] = 191;
        for (var y = 12; y <= 20; y++) {
          mask[y * width + x] = 255;
        }
      }
    }
    final image = ProcessedKeyImage(
      width: width,
      height: height,
      rgb: Uint8List(width * height * 3),
      mask: mask,
    );
    final profile = extractor.extract(image);
    expect(profile, hasLength(768));
    expect(isUnitNorm(profile), isTrue);
    expect(profile.any((value) => value != 0), isTrue);
  });

  test('ignores vertical position and focuses on tooth edge shape', () {
    final top = _teeth(const <(int, int)>[(25, 34), (100, 112), (160, 168)]);
    final bottom = _teeth(const <(int, int)>[(60, 68), (130, 140)]);
    final first = extractor.extract(
      _bladeImage(topTeeth: top, bottomTeeth: bottom),
    );
    final shifted = extractor.extract(
      _bladeImage(
        topTeeth: top,
        bottomTeeth: bottom,
        topBase: 88,
        bottomBase: 120,
      ),
    );
    expect(cosineFromUnitVectors(first, shifted), greaterThan(0.999));

    final different = extractor.extract(
      _bladeImage(
        topTeeth: _teeth(const <(int, int)>[(40, 50)]),
        bottomTeeth: _teeth(const <(int, int)>[(145, 160)]),
      ),
    );
    expect(cosineFromUnitVectors(first, different), lessThan(0.6));
  });

  test('removes residual edge tilt before comparing teeth', () {
    ProcessedKeyImage tiltedImage(double slope) {
      const width = 224;
      const height = 224;
      final topTeeth = _teeth(const <(int, int)>[(30, 42), (110, 124)]);
      final bottomTeeth = _teeth(const <(int, int)>[(70, 80), (160, 172)]);
      final mask = Uint8List(width * height);
      for (var x = 0; x < width; x++) {
        final shift = (slope * (x - 112)).round();
        final top = 84 - (topTeeth[x] ? 12 : 0) + shift;
        final bottom = 136 + (bottomTeeth[x] ? 12 : 0) + shift;
        for (var y = top; y <= bottom; y++) {
          if (y >= 0 && y < height) mask[y * width + x] = 255;
        }
      }
      return ProcessedKeyImage(
        width: width,
        height: height,
        rgb: Uint8List(width * height * 3),
        mask: mask,
      );
    }

    final level = extractor.extract(tiltedImage(0));
    final tilted = extractor.extract(tiltedImage(0.14));
    expect(cosineFromUnitVectors(level, tilted), greaterThan(0.97));
  });

  test('rejects a flat blade profile', () {
    expect(
      () => extractor.extract(
        _bladeImage(
          topTeeth: List<bool>.filled(224, false),
          bottomTeeth: List<bool>.filled(224, false),
        ),
      ),
      throwsStateError,
    );
  });

  test('rejects an empty mask', () {
    expect(
      () => extractor.extract(
        ProcessedKeyImage(
          width: 224,
          height: 224,
          rgb: Uint8List(224 * 224 * 3),
          mask: Uint8List(224 * 224),
        ),
      ),
      throwsStateError,
    );
  });
}
