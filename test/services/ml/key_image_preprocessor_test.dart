import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/models/capture_region.dart';
import 'package:offline_key_identifier/domain/models/processed_key_image.dart';
import 'package:offline_key_identifier/domain/models/vector_math.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/services/matching/profile_comparator.dart';
import 'package:offline_key_identifier/services/ml/key_image_preprocessor.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';
import 'package:offline_key_identifier/services/ml/teeth_profile_extractor.dart';

class _Rgb {
  const _Rgb(this.r, this.g, this.b);

  final int r;
  final int g;
  final int b;
}

img.Image _canvas({int width = 720, int height = 1280, int background = 225}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(background, background, background));
  return image;
}

void _setPixel(img.Image image, int x, int y, _Rgb color) {
  if (x < 0 || y < 0 || x >= image.width || y >= image.height) return;
  image.setPixelRgb(x, y, color.r, color.g, color.b);
}

void _fillRect(img.Image image, int x0, int y0, int x1, int y1, _Rgb color) {
  for (var y = y0; y <= y1; y++) {
    for (var x = x0; x <= x1; x++) {
      _setPixel(image, x, y, color);
    }
  }
}

void _fillEllipse(
  img.Image image,
  double cx,
  double cy,
  double rx,
  double ry,
  _Rgb color,
) {
  for (var y = (cy - ry).floor(); y <= (cy + ry).ceil(); y++) {
    for (var x = (cx - rx).floor(); x <= (cx + rx).ceil(); x++) {
      final dx = (x - cx) / rx;
      final dy = (y - cy) / ry;
      if (dx * dx + dy * dy <= 1.0) {
        _setPixel(image, x, y, color);
      }
    }
  }
}

/// Draws a simple key silhouette with the bow on the left and tip on the right.
void _drawKey(
  img.Image image, {
  required double centerX,
  required double centerY,
  required double width,
  required _Rgb color,
  double headScale = 1.0,
  List<double> toothPositions = const <double>[0.45, 0.65, 0.82],
  bool oneSidedTeeth = false,
}) {
  final left = centerX - width / 2;
  final height = width * 0.36;
  final bowRadiusX = width * 0.20 * headScale;
  final bowRadiusY = height / 2 * headScale;
  final bowCenterX = left + width * 0.20;
  _fillEllipse(image, bowCenterX, centerY, bowRadiusX, bowRadiusY, color);
  final shaftX0 = (left + width * 0.20).round();
  final shaftX1 = (left + width).round();
  final shaftHalf = math.max(3, (height * 0.16).round());
  _fillRect(
    image,
    shaftX0,
    (centerY - shaftHalf).round(),
    shaftX1,
    (centerY + shaftHalf).round(),
    color,
  );
  final toothWidth = (width * 0.08).round().clamp(4, 100);
  final toothHeight = (height * 0.22).round().clamp(4, 80);
  for (var i = 0; i < toothPositions.length; i++) {
    final fraction = toothPositions[i];
    final xCenter = (shaftX0 + (shaftX1 - shaftX0) * fraction).round();
    if (oneSidedTeeth || i.isEven) {
      _fillRect(
        image,
        xCenter - toothWidth ~/ 2,
        (centerY - shaftHalf).round() - toothHeight,
        xCenter + toothWidth ~/ 2,
        (centerY - shaftHalf).round(),
        color,
      );
    } else {
      _fillRect(
        image,
        xCenter - toothWidth ~/ 2,
        (centerY + shaftHalf).round(),
        xCenter + toothWidth ~/ 2,
        (centerY + shaftHalf).round() + toothHeight,
        color,
      );
    }
  }
}

/// Draws a key with a straight horizontal bottom spine and a teeth-side
/// baseline that converges toward the tip, simulating mild camera keystone.
void _drawTaperedKey(
  img.Image image, {
  required double centerX,
  required double centerY,
  required double width,
  required _Rgb color,
  double tipTopRise = 26,
  List<double> toothPositions = const <double>[0.42, 0.6, 0.76],
}) {
  final left = centerX - width / 2;
  final height = width * 0.36;
  final bowRadiusX = width * 0.20;
  final bowRadiusY = height / 2;
  _fillEllipse(
    image,
    left + width * 0.20,
    centerY,
    bowRadiusX,
    bowRadiusY,
    color,
  );
  final shaftX0 = (left + width * 0.20).round();
  final shaftX1 = (left + width).round();
  final shaftHalf = math.max(3, (height * 0.16).round());
  final bottom = (centerY + shaftHalf).round();
  final toothWidth = (width * 0.08).round().clamp(4, 100);
  final toothHeight = (height * 0.22).round().clamp(4, 80);
  final toothCenters = <int>[
    for (final fraction in toothPositions)
      (shaftX0 + (shaftX1 - shaftX0) * fraction).round(),
  ];
  int topAt(int x) {
    final fraction = ((x - shaftX0) / math.max(1, shaftX1 - shaftX0)).clamp(
      0.0,
      1.0,
    );
    return (centerY - shaftHalf - tipTopRise * fraction).round();
  }

  for (var x = shaftX0; x <= shaftX1; x++) {
    var top = topAt(x);
    for (final tc in toothCenters) {
      if ((x - tc).abs() <= toothWidth ~/ 2) {
        top = math.min(top, topAt(x) - toothHeight);
      }
    }
    _fillRect(image, x, top, x, bottom, color);
  }
}

img.Image _rotateOnBackground(
  img.Image source,
  double degrees,
  _Rgb background,
) {
  final output = img.Image(width: source.width, height: source.height);
  img.fill(
    output,
    color: img.ColorRgb8(background.r, background.g, background.b),
  );
  final radians = degrees * math.pi / 180;
  final cosA = math.cos(radians);
  final sinA = math.sin(radians);
  final cx = source.width / 2.0;
  final cy = source.height / 2.0;
  for (var y = 0; y < output.height; y++) {
    for (var x = 0; x < output.width; x++) {
      final dx = x - cx;
      final dy = y - cy;
      final sx = (cx + dx * cosA + dy * sinA).round();
      final sy = (cy - dx * sinA + dy * cosA).round();
      if (sx < 0 || sy < 0 || sx >= source.width || sy >= source.height) {
        continue;
      }
      final pixel = source.getPixel(sx, sy);
      output.setPixelRgb(
        x,
        y,
        pixel.r.toInt(),
        pixel.g.toInt(),
        pixel.b.toInt(),
      );
    }
  }
  return output;
}

int _fabricGrain(int x, int y) {
  var h = (x * 73856093) ^ (y * 19349663);
  h = (h ^ (h >> 13)) * 1274126177;
  h ^= h >> 16;
  return (h & 0xFF) % 65 - 32;
}

Uint8List _jpeg(img.Image image) {
  return Uint8List.fromList(img.encodeJpg(image, quality: 90));
}

PreprocessOutcome _process(img.Image image) {
  return const KeyImagePreprocessor().processBytes(_jpeg(image));
}

void _expectFailure(PreprocessOutcome outcome, CaptureIssue issue) {
  expect(outcome, isA<PreprocessFailure>());
  final failure = outcome as PreprocessFailure;
  expect(failure.quality.issues, contains(issue));
}

ProcessedKeyImage _expectSuccess(PreprocessOutcome outcome) {
  expect(outcome, isA<PreprocessSuccess>());
  return (outcome as PreprocessSuccess).image;
}

({int minX, int minY, int maxX, int maxY}) _maskBounds(
  ProcessedKeyImage image,
) {
  var minX = image.width;
  var minY = image.height;
  var maxX = -1;
  var maxY = -1;
  for (var y = 0; y < image.height; y++) {
    for (var x = 0; x < image.width; x++) {
      if (image.mask[y * image.width + x] == 0) continue;
      if (x < minX) minX = x;
      if (x > maxX) maxX = x;
      if (y < minY) minY = y;
      if (y > maxY) maxY = y;
    }
  }
  return (minX: minX, minY: minY, maxX: maxX, maxY: maxY);
}

void main() {
  group('KeyImagePreprocessor guided mode', () {
    test('accepts a dark key on a light plain surface', () {
      final image = _canvas(background: 222);
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(70, 75, 85),
      );

      final processed = _expectSuccess(_process(image));
      final size = processed.width;
      expect(size, PipelineContract.bladeInputSize);
      expect(processed.height, size);
      expect(processed.foregroundPixels, greaterThan(size * size * 0.05));
      expect(processed.foregroundPixels, lessThan(size * size));
      final bounds = _maskBounds(processed);
      expect((bounds.maxX - bounds.minX + 1) / size, closeTo(0.94, 0.04));
      expect(processed.rgb[0], 235);
      expect(processed.rgb[1], 235);
      expect(processed.rgb[2], 235);
    });

    test('accepts a bright key on a dark plain surface', () {
      final image = _canvas(background: 38);
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 360,
        color: const _Rgb(205, 202, 195),
      );

      final processed = _expectSuccess(_process(image));
      expect(processed.foregroundPixels, greaterThan(3000));
    });

    test('centers a key that sits off-center inside the guide', () {
      final image = _canvas(background: 228);
      _drawKey(
        image,
        centerX: 450,
        centerY: 700,
        width: 330,
        color: const _Rgb(80, 85, 92),
      );

      final processed = _expectSuccess(_process(image));
      final bounds = _maskBounds(processed);
      final center = (processed.width - 1) / 2.0;
      final tolerance = 5.0 * processed.width / 224;
      expect((bounds.minX + bounds.maxX) / 2, closeTo(center, tolerance));
      expect((bounds.minY + bounds.maxY) / 2, closeTo(center, tolerance));
      expect(
        (bounds.maxX - bounds.minX + 1) / processed.width,
        closeTo(0.94, 0.04),
      );
    });

    test('accepts a key on a colored surface', () {
      final image = _canvas(background: 130);
      img.fill(image, color: img.ColorRgb8(95, 120, 165));
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(205, 195, 170),
      );
      final processed = _expectSuccess(_process(image));
      expect(processed.foregroundPixels, greaterThan(1500));
    });

    test('bears up with moderate surface texture', () {
      final image = _canvas(background: 220);
      for (var y = 330; y < 950; y += 8) {
        _fillRect(image, 50, y, 670, y + 1, const _Rgb(200, 200, 200));
      }
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(65, 70, 82),
      );
      final processed = _expectSuccess(_process(image));
      expect(processed.foregroundPixels, greaterThan(1500));
    });

    test('rejects an empty surface with keyNotFound', () {
      final image = _canvas(background: 220);
      _expectFailure(_process(image), CaptureIssue.keyNotFound);
    });

    test('rejects a low-contrast key with keyNotFound', () {
      final image = _canvas(background: 200);
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(186, 186, 186),
      );
      _expectFailure(_process(image), CaptureIssue.keyNotFound);
    });

    test('rejects a key touching the guide crop boundary with keyClipped', () {
      final image = _canvas(background: 224);
      _drawKey(
        image,
        centerX: 370,
        centerY: 640,
        width: 680,
        color: const _Rgb(72, 78, 86),
      );
      _expectFailure(_process(image), CaptureIssue.keyClipped);
    });

    test('rejects multiple key-like objects with multipleKeys', () {
      final image = _canvas(background: 226);
      const keyColor = _Rgb(75, 80, 88);
      _drawKey(image, centerX: 230, centerY: 640, width: 240, color: keyColor);
      _drawKey(image, centerX: 500, centerY: 640, width: 220, color: keyColor);
      _expectFailure(_process(image), CaptureIssue.multipleKeys);
    });

    test('rejects undecodable bytes with decodeFailed', () {
      const preprocessor = KeyImagePreprocessor();
      final outcome = preprocessor.processBytes(
        Uint8List.fromList(<int>[1, 2, 3]),
      );
      _expectFailure(outcome, CaptureIssue.decodeFailed);
    });

    test(
      'teeth profile ignores head shape and color but distinguishes teeth',
      () {
        List<double> profileFor(img.Image image) {
          final processed = _expectSuccess(_process(image));
          return const TeethProfileExtractor().extract(processed);
        }

        final first = _canvas(background: 226);
        _drawKey(
          first,
          centerX: 360,
          centerY: 640,
          width: 350,
          color: const _Rgb(72, 78, 88),
        );
        final differentHead = _canvas(background: 226);
        _drawKey(
          differentHead,
          centerX: 375,
          centerY: 640,
          width: 350,
          headScale: 1.3,
          color: const _Rgb(170, 110, 65),
        );
        final differentTeeth = _canvas(background: 226);
        _drawKey(
          differentTeeth,
          centerX: 360,
          centerY: 640,
          width: 350,
          color: const _Rgb(72, 78, 88),
          toothPositions: const <double>[0.35, 0.58, 0.74],
        );

        final firstProfile = profileFor(first);
        final headProfile = profileFor(differentHead);
        final teethProfile = profileFor(differentTeeth);
        expect(
          cosineFromUnitVectors(firstProfile, headProfile),
          greaterThan(0.9),
        );
        expect(
          cosineFromUnitVectors(firstProfile, teethProfile),
          lessThan(cosineFromUnitVectors(firstProfile, headProfile)),
        );
      },
    );

    test('matches the same teeth at any rotation, end, or face', () {
      List<double> profileFor(img.Image image) {
        final processed = _expectSuccess(_process(image));
        return const TeethProfileExtractor().extract(processed);
      }

      final base = _canvas(background: 226);
      _drawKey(
        base,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final baseProfile = profileFor(base);
      final variants = <String, img.Image>{
        'face flipped': img.flipVertical(base),
        'end flipped': img.flipHorizontal(base),
        'rotated 180': img.copyRotate(base, angle: 180),
        'rotated 90': img.copyRotate(base, angle: 90),
        'rotated 270': img.copyRotate(base, angle: 270),
        'diagonal': _rotateOnBackground(base, 35, const _Rgb(226, 226, 226)),
      };
      for (final entry in variants.entries) {
        final outcome = _process(entry.value);
        if (outcome is! PreprocessSuccess) {
          fail(
            '${entry.key} failed: ${(outcome as PreprocessFailure).quality.issues}',
          );
        }
        final profile = const TeethProfileExtractor().extract(outcome.image);
        expect(
          cosineFromUnitVectors(baseProfile, profile),
          greaterThan(0.85),
          reason: entry.key,
        );
      }
    });

    test('keeps matching geometry fixed across rotation and face', () {
      final base = _canvas(background: 226);
      _drawKey(
        base,
        centerX: 360,
        centerY: 640,
        width: 430,
        color: const _Rgb(72, 78, 88),
        oneSidedTeeth: true,
        toothPositions: const <double>[0.38, 0.55, 0.7, 0.84],
      );
      ProcessedKeyImage processedFor(img.Image image) {
        final outcome = _process(image);
        if (outcome is PreprocessFailure) {
          fail('rejected: ${outcome.quality.issues}');
        }
        return _expectSuccess(outcome);
      }

      final baseProcessed = processedFor(base);
      expect(baseProcessed.spineSide, KeySpineSide.none);
      final baseProfile = const TeethProfileExtractor().extract(baseProcessed);
      final variants = <String, img.Image>{
        'rotated 15': _rotateOnBackground(base, 15, const _Rgb(226, 226, 226)),
        'rotated -20': _rotateOnBackground(
          base,
          -20,
          const _Rgb(226, 226, 226),
        ),
        'rotated 90': img.copyRotate(base, angle: 90),
        'face flipped': img.flipVertical(base),
      };
      for (final entry in variants.entries) {
        final processed = processedFor(entry.value);
        expect(processed.spineSide, KeySpineSide.none, reason: entry.key);
        List<double> profile;
        try {
          profile = const TeethProfileExtractor().extract(processed);
        } on Object catch (error) {
          fail(
            '${entry.key}: $error '
            '(spine=${processed.spineSide}, fg=${processed.foregroundPixels})',
          );
        }
        expect(
          const ProfileComparator().compare(baseProfile, profile).similarity,
          greaterThan(0.85),
          reason: entry.key,
        );
      }
    });

    test('keeps one fixed matching geometry for a converging key', () {
      final image = _canvas(background: 226);
      _drawTaperedKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 430,
        color: const _Rgb(72, 78, 88),
      );
      final outcome = _process(image);
      if (outcome is PreprocessFailure) {
        fail('tapered key rejected: ${outcome.quality.issues}');
      }
      final processed = _expectSuccess(outcome);
      expect(processed.spineSide, KeySpineSide.none);
      expect(
        const TeethProfileExtractor().extract(processed),
        hasLength(PipelineContract.dimensions),
      );
    });

    test('accepts a longer one-sided key and keeps its full tooth region', () {
      final shortKey = _canvas(background: 226);
      _drawKey(
        shortKey,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
        oneSidedTeeth: true,
        toothPositions: const <double>[0.38, 0.55, 0.7, 0.84],
      );
      final longKey = _canvas(background: 226);
      _drawKey(
        longKey,
        centerX: 360,
        centerY: 640,
        width: 490,
        color: const _Rgb(72, 78, 88),
        oneSidedTeeth: true,
        toothPositions: const <double>[0.2, 0.34, 0.46, 0.58, 0.7, 0.84],
      );
      final shortOutcome = _process(shortKey);
      final longOutcome = _process(longKey);
      if (shortOutcome is PreprocessFailure) {
        fail('short key rejected: ${shortOutcome.quality.issues}');
      }
      if (longOutcome is PreprocessFailure) {
        fail('long key rejected: ${longOutcome.quality.issues}');
      }
      final shortProcessed = _expectSuccess(shortOutcome);
      final longProcessed = _expectSuccess(longOutcome);
      expect(shortProcessed.spineSide, KeySpineSide.none);
      expect(longProcessed.spineSide, KeySpineSide.none);
      expect(
        const TeethProfileExtractor().extract(longProcessed),
        hasLength(PipelineContract.dimensions),
      );
    });

    test('handles fingers on the head and a small keyring near the blade', () {
      List<double> profileFor(img.Image image) {
        final processed = _expectSuccess(_process(image));
        return const TeethProfileExtractor().extract(processed);
      }

      final plain = _canvas(background: 226);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final held = _canvas(background: 226);
      _drawKey(
        held,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      // Fingers touch only the bow/head side.
      _fillEllipse(held, 225, 640, 75, 58, const _Rgb(205, 145, 115));
      // A small keyring/fob away from the blade teeth.
      _fillEllipse(held, 260, 540, 14, 14, const _Rgb(170, 170, 170));
      final plainProfile = profileFor(plain);
      final heldProfile = profileFor(held);
      expect(
        cosineFromUnitVectors(plainProfile, heldProfile),
        greaterThan(0.85),
      );
    });

    test('uses the supplied normalized guide region instead of the center', () {
      final image = _canvas(background: 226);
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 300,
        color: const _Rgb(72, 78, 88),
      );
      // A 360x360 pixel square around the key, expressed as fractions of the
      // 720x1280 oriented image.
      const keyRegion = CaptureRegion(
        left: 0.25,
        top: 0.359375,
        width: 0.5,
        height: 0.28125,
      );
      final aroundKey = const KeyImagePreprocessor().processBytes(
        _jpeg(image),
        region: keyRegion,
      );
      _expectSuccess(aroundKey);

      // The same size region in an empty corner must not find the key that is
      // sitting in the middle of the photo.
      const emptyCorner = CaptureRegion(
        left: 0.0,
        top: 0.0,
        width: 0.5,
        height: 0.28125,
      );
      final away = const KeyImagePreprocessor().processBytes(
        _jpeg(image),
        region: emptyCorner,
      );
      _expectFailure(away, CaptureIssue.keyNotFound);
    });

    test(
      'rejects a blade clipped at the tip but tolerates a finger at the head',
      () {
        // Tip runs out of the guide on the right.
        final clippedTip = _canvas(background: 226);
        _drawKey(
          clippedTip,
          centerX: 560,
          centerY: 640,
          width: 420,
          color: const _Rgb(72, 78, 88),
        );
        _expectFailure(_process(clippedTip), CaptureIssue.keyClipped);

        // A hand entering from the top/left near the head is ignored as long as
        // the tip and the sampled teeth window stay inside the guide.
        final held = _canvas(background: 226);
        _drawKey(
          held,
          centerX: 350,
          centerY: 640,
          width: 350,
          color: const _Rgb(72, 78, 88),
        );
        _fillEllipse(held, 190, 460, 65, 170, const _Rgb(205, 145, 115));
        final heldOutcome = _process(held);
        if (heldOutcome is PreprocessFailure) {
          fail('held key rejected: ${heldOutcome.quality.issues}');
        }
        final processed = _expectSuccess(heldOutcome);
        final profile = const TeethProfileExtractor().extract(processed);
        expect(profile, hasLength(PipelineContract.dimensions));
        expect(profile, hasLength(768));
      },
    );

    test('rejects shadows as background instead of key material', () {
      List<double> profileFor(img.Image image) {
        final processed = _expectSuccess(_process(image));
        return const TeethProfileExtractor().extract(processed);
      }

      final plain = _canvas(background: 226);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final shadowed = _canvas(background: 226);
      // A soft cast shadow offset below the key: darker but same chromaticity.
      _fillEllipse(shadowed, 385, 670, 195, 72, const _Rgb(168, 168, 168));
      _drawKey(
        shadowed,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final plainProfile = profileFor(plain);
      final shadowProfile = profileFor(shadowed);
      expect(
        cosineFromUnitVectors(plainProfile, shadowProfile),
        greaterThan(0.9),
      );
    });

    test('reconnects a key split by a narrow highlight gap', () {
      List<double> profileFor(img.Image image) {
        final outcome = _process(image);
        if (outcome is PreprocessFailure) {
          fail('rejected: ${outcome.quality.issues}');
        }
        return const TeethProfileExtractor().extract(_expectSuccess(outcome));
      }

      final intact = _canvas(background: 226);
      _drawKey(
        intact,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final split = _canvas(background: 226);
      _drawKey(
        split,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      // A thin reflective gap matching the background splits the key into
      // two components, like a specular highlight on bright metal.
      _fillRect(split, 408, 565, 412, 715, const _Rgb(226, 226, 226));
      final intactProfile = profileFor(intact);
      final splitProfile = profileFor(split);
      expect(
        cosineFromUnitVectors(intactProfile, splitProfile),
        greaterThan(0.82),
      );
    });

    test('handles an under-exposed image with compressed tonal range', () {
      final normal = _canvas(background: 226);
      _drawKey(
        normal,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      // Simulate low light with a compressed luminance range.
      final dim = img.Image(width: normal.width, height: normal.height);
      for (var y = 0; y < normal.height; y++) {
        for (var x = 0; x < normal.width; x++) {
          final pixel = normal.getPixel(x, y);
          dim.setPixelRgb(
            x,
            y,
            (45 + pixel.r * 0.55).round().clamp(0, 255),
            (45 + pixel.g * 0.55).round().clamp(0, 255),
            (45 + pixel.b * 0.55).round().clamp(0, 255),
          );
        }
      }
      final normalProfile = const TeethProfileExtractor().extract(
        _expectSuccess(_process(normal)),
      );
      final dimOutcome = _process(dim);
      if (dimOutcome is PreprocessFailure) {
        fail('dim key rejected: ${dimOutcome.quality.issues}');
      }
      final dimProfile = const TeethProfileExtractor().extract(
        _expectSuccess(dimOutcome),
      );
      expect(
        cosineFromUnitVectors(normalProfile, dimProfile),
        greaterThan(0.82),
      );
    });

    test('does not merge a textured dark background into a bright key', () {
      final plain = _canvas(background: 34);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 400,
        color: const _Rgb(205, 202, 195),
      );
      final textured = _canvas(background: 34);
      // Dark leather-like grain with brighter ridges, similar to demo 2.
      for (var y = 320; y < 960; y++) {
        for (var x = 40; x < 680; x++) {
          final ridge =
              (math.sin(x * 0.31) * math.sin(y * 0.27) * 16 +
                      math.sin((x + y) * 0.11) * 10)
                  .round();
          final value = (34 + ridge).clamp(12, 74);
          textured.setPixelRgb(x, y, value, value, value);
        }
      }
      _drawKey(
        textured,
        centerX: 360,
        centerY: 640,
        width: 400,
        color: const _Rgb(205, 202, 195),
      );
      final plainOutcome = _process(plain);
      final texturedOutcome = _process(textured);
      if (plainOutcome is PreprocessFailure) {
        fail('plain key rejected: ${plainOutcome.quality.issues}');
      }
      if (texturedOutcome is PreprocessFailure) {
        fail('textured key rejected: ${texturedOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(plainOutcome),
      );
      final texturedProfile = const TeethProfileExtractor().extract(
        _expectSuccess(texturedOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, texturedProfile),
        greaterThan(0.8),
      );
    });

    test('tolerates a busy multi-colour patterned background', () {
      final plain = _canvas(background: 226);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(65, 70, 82),
      );
      final busy = _canvas(background: 226);
      final colors = <_Rgb>[
        const _Rgb(90, 145, 200),
        const _Rgb(210, 175, 95),
        const _Rgb(175, 95, 115),
        const _Rgb(110, 170, 130),
      ];
      for (var row = 0; row < 8; row++) {
        for (var col = 0; col < 6; col++) {
          final color = colors[(row + col) % colors.length];
          final x0 = 55 + col * 100 + (row.isOdd ? 12 : 0);
          final y0 = 345 + row * 75;
          _fillRect(busy, x0, y0, x0 + 34, y0 + 28, color);
        }
      }
      _drawKey(
        busy,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(65, 70, 82),
      );
      final busyOutcome = _process(busy);
      if (busyOutcome is PreprocessFailure) {
        fail('busy background rejected: ${busyOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(_process(plain)),
      );
      final busyProfile = const TeethProfileExtractor().extract(
        _expectSuccess(busyOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, busyProfile),
        greaterThan(0.8),
      );
    });

    test('saves a low-resolution photo and detection overlay for review', () {
      final image = _canvas(background: 226);
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final outcome = const KeyImagePreprocessor().processBytes(_jpeg(image));
      expect(outcome, isA<PreprocessSuccess>());
      final success = outcome as PreprocessSuccess;
      expect(success.thumbnailJpeg, isNotNull);
      expect(success.diagnosticJpeg, isNotNull);
      expect(success.thumbnailJpeg!.length, greaterThan(500));
      expect(success.diagnosticJpeg!.length, greaterThan(1000));
      // JPEG signature.
      expect(success.thumbnailJpeg![0], 0xFF);
      expect(success.thumbnailJpeg![1], 0xD8);
      expect(success.diagnosticJpeg![0], 0xFF);
      expect(success.diagnosticJpeg![1], 0xD8);
    });

    test('rectifies a high-resolution antialiased blade silhouette', () {
      final image = _canvas(background: 226);
      _drawKey(
        image,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
        toothPositions: const <double>[0.3, 0.38, 0.46, 0.54, 0.62, 0.7, 0.78],
      );
      final processed = _expectSuccess(_process(image));
      expect(processed.width, 384);
      expect(processed.height, 384);
      expect(processed.mask.any((value) => value > 0 && value < 255), isTrue);
      final profile = const TeethProfileExtractor().extract(processed);
      expect(profile, hasLength(PipelineContract.dimensions));
      expect(isUnitNorm(profile), isTrue);
    });

    test('accepts a dark key on a warm wood-grain surface', () {
      final plain = _canvas(background: 222);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(65, 70, 82),
      );
      final wood = _canvas(background: 190);
      for (var y = 0; y < wood.height; y++) {
        for (var x = 0; x < wood.width; x++) {
          final grain =
              math.sin(y * 0.09 + math.sin(x * 0.012) * 2.2) * 18 +
              math.sin(y * 0.31 + x * 0.004) * 8 +
              math.sin((x + y) * 0.02) * 6;
          wood.setPixelRgb(
            x,
            y,
            (186 + grain).round().clamp(0, 255),
            (142 + grain * 0.9).round().clamp(0, 255),
            (98 + grain * 0.75).round().clamp(0, 255),
          );
        }
      }
      _drawKey(
        wood,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(65, 70, 82),
      );
      final plainOutcome = _process(plain);
      final woodOutcome = _process(wood);
      if (plainOutcome is PreprocessFailure) {
        fail('plain key rejected: ${plainOutcome.quality.issues}');
      }
      if (woodOutcome is PreprocessFailure) {
        fail('wood key rejected: ${woodOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(plainOutcome),
      );
      final woodProfile = const TeethProfileExtractor().extract(
        _expectSuccess(woodOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, woodProfile),
        greaterThan(0.8),
      );
    });

    test('accepts a key under a strong lighting gradient', () {
      final plain = _canvas(background: 222);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final gradient = _canvas(background: 220);
      for (var y = 0; y < gradient.height; y++) {
        for (var x = 0; x < gradient.width; x++) {
          final t =
              x / (gradient.width - 1) * 0.6 + y / (gradient.height - 1) * 0.4;
          final base = (245 - 100 * t).round();
          gradient.setPixelRgb(
            x,
            y,
            base,
            (base * 0.98).round().clamp(0, 255),
            (base * 0.94).round().clamp(0, 255),
          );
        }
      }
      _drawKey(
        gradient,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final plainOutcome = _process(plain);
      final gradientOutcome = _process(gradient);
      if (plainOutcome is PreprocessFailure) {
        fail('plain key rejected: ${plainOutcome.quality.issues}');
      }
      if (gradientOutcome is PreprocessFailure) {
        fail('gradient key rejected: ${gradientOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(plainOutcome),
      );
      final gradientProfile = const TeethProfileExtractor().extract(
        _expectSuccess(gradientOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, gradientProfile),
        greaterThan(0.8),
      );
    });

    test('accepts a key on a full-frame multicolour striped surface', () {
      final plain = _canvas(background: 222);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(60, 65, 78),
      );
      final stripes = _canvas(background: 222);
      const colours = <_Rgb>[
        _Rgb(225, 205, 170),
        _Rgb(150, 175, 205),
        _Rgb(200, 130, 110),
      ];
      for (var y = 0; y < stripes.height; y++) {
        for (var x = 0; x < stripes.width; x++) {
          final wave = (math.sin(x * 0.018) * 24).round();
          final band = (x + wave) ~/ 96;
          final colour =
              colours[((band % colours.length) + colours.length) %
                  colours.length];
          final shade = 1.0 + 0.04 * math.sin(y * 0.02);
          stripes.setPixelRgb(
            x,
            y,
            (colour.r * shade).round().clamp(0, 255),
            (colour.g * shade).round().clamp(0, 255),
            (colour.b * shade).round().clamp(0, 255),
          );
        }
      }
      _drawKey(
        stripes,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(60, 65, 78),
      );
      final plainOutcome = _process(plain);
      final stripesOutcome = _process(stripes);
      if (plainOutcome is PreprocessFailure) {
        fail('plain key rejected: ${plainOutcome.quality.issues}');
      }
      if (stripesOutcome is PreprocessFailure) {
        fail('striped key rejected: ${stripesOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(plainOutcome),
      );
      final stripesProfile = const TeethProfileExtractor().extract(
        _expectSuccess(stripesOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, stripesProfile),
        greaterThan(0.75),
      );
    });

    test('selects the key over coloured motifs inside the guide', () {
      final plain = _canvas(background: 222);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(68, 72, 84),
      );
      final patterned = _canvas(background: 222);
      const motifColours = <_Rgb>[
        _Rgb(205, 120, 140),
        _Rgb(120, 165, 205),
        _Rgb(210, 180, 105),
      ];
      const centres = <(double, double)>[
        (150, 440),
        (565, 440),
        (150, 820),
        (565, 820),
        (360, 415),
        (360, 865),
      ];
      for (var i = 0; i < centres.length; i++) {
        _fillEllipse(
          patterned,
          centres[i].$1,
          centres[i].$2,
          44,
          30,
          motifColours[i % motifColours.length],
        );
      }
      _drawKey(
        patterned,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(68, 72, 84),
      );
      final plainOutcome = _process(plain);
      final patternedOutcome = _process(patterned);
      if (plainOutcome is PreprocessFailure) {
        fail('plain key rejected: ${plainOutcome.quality.issues}');
      }
      if (patternedOutcome is PreprocessFailure) {
        fail('patterned key rejected: ${patternedOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(plainOutcome),
      );
      final patternedProfile = const TeethProfileExtractor().extract(
        _expectSuccess(patternedOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, patternedProfile),
        greaterThan(0.75),
      );
    });

    test('selects the key when there is desk clutter inside the guide', () {
      final plain = _canvas(background: 222);
      _drawKey(
        plain,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final desk = _canvas(background: 222);
      _fillRect(desk, 100, 410, 210, 520, const _Rgb(95, 130, 180));
      _fillRect(desk, 540, 780, 630, 860, const _Rgb(235, 220, 120));
      _fillEllipse(desk, 575, 430, 34, 34, const _Rgb(190, 160, 90));
      _drawKey(
        desk,
        centerX: 360,
        centerY: 640,
        width: 350,
        color: const _Rgb(72, 78, 88),
      );
      final plainOutcome = _process(plain);
      final deskOutcome = _process(desk);
      if (plainOutcome is PreprocessFailure) {
        fail('plain key rejected: ${plainOutcome.quality.issues}');
      }
      if (deskOutcome is PreprocessFailure) {
        fail('desk key rejected: ${deskOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(plainOutcome),
      );
      final deskProfile = const TeethProfileExtractor().extract(
        _expectSuccess(deskOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, deskProfile),
        greaterThan(0.8),
      );
    });

    test(
      'accepts a brass key whose brightness matches a noisy grey surface',
      () {
        List<double> profileFor(img.Image image) {
          final outcome = _process(image);
          if (outcome is PreprocessFailure) {
            fail('rejected: ${outcome.quality.issues}');
          }
          return const TeethProfileExtractor().extract(_expectSuccess(outcome));
        }

        const keyColor = _Rgb(165, 127, 92);
        final plain = _canvas(background: 40);
        _drawKey(
          plain,
          centerX: 360,
          centerY: 640,
          width: 350,
          color: keyColor,
        );
        final fabric = _canvas(background: 125);
        for (var y = 0; y < fabric.height; y++) {
          for (var x = 0; x < fabric.width; x++) {
            final v = (125 + _fabricGrain(x, y)).clamp(0, 255);
            fabric.setPixelRgb(x, y, v, v, (v + 4).clamp(0, 255));
          }
        }
        _drawKey(
          fabric,
          centerX: 360,
          centerY: 640,
          width: 350,
          color: keyColor,
        );
        expect(
          cosineFromUnitVectors(profileFor(plain), profileFor(fabric)),
          greaterThan(0.8),
        );
      },
    );

    test('keeps a soft-focus brass key on a noisy surface intact', () {
      const keyColor = _Rgb(165, 127, 92);
      final hard = _canvas(background: 125);
      for (var y = 0; y < hard.height; y++) {
        for (var x = 0; x < hard.width; x++) {
          final v = (125 + _fabricGrain(x, y)).clamp(0, 255);
          hard.setPixelRgb(x, y, v, v, (v + 4).clamp(0, 255));
        }
      }
      _drawKey(hard, centerX: 360, centerY: 640, width: 350, color: keyColor);
      final soft = _canvas(background: 125);
      for (var y = 0; y < soft.height; y++) {
        for (var x = 0; x < soft.width; x++) {
          final v = (125 + _fabricGrain(x, y)).clamp(0, 255);
          soft.setPixelRgb(x, y, v, v, (v + 4).clamp(0, 255));
        }
      }
      _Rgb mix(_Rgb a, _Rgb b, double t) => _Rgb(
        (a.r + (b.r - a.r) * t).round(),
        (a.g + (b.g - a.g) * t).round(),
        (a.b + (b.b - a.b) * t).round(),
      );
      const background = _Rgb(125, 125, 129);
      _drawKey(
        soft,
        centerX: 360,
        centerY: 640,
        width: 358,
        color: mix(background, keyColor, 0.25),
      );
      _drawKey(
        soft,
        centerX: 360,
        centerY: 640,
        width: 354,
        color: mix(background, keyColor, 0.60),
      );
      _drawKey(soft, centerX: 360, centerY: 640, width: 350, color: keyColor);
      final hardOutcome = _process(hard);
      final softOutcome = _process(soft);
      if (hardOutcome is PreprocessFailure) {
        fail('hard key rejected: ${hardOutcome.quality.issues}');
      }
      if (softOutcome is PreprocessFailure) {
        fail('soft key rejected: ${softOutcome.quality.issues}');
      }
      final hardProcessed = _expectSuccess(hardOutcome);
      final softProcessed = _expectSuccess(softOutcome);
      expect(hardProcessed.foregroundPixels, greaterThan(3000));
      expect(softProcessed.foregroundPixels, greaterThan(3000));
      final hardProfile = const TeethProfileExtractor().extract(hardProcessed);
      final softProfile = const TeethProfileExtractor().extract(softProcessed);
      expect(
        cosineFromUnitVectors(hardProfile, softProfile),
        greaterThan(0.75),
      );
    });

    test('prefers the key under the centre crosshair over a larger object', () {
      List<double> profileFor(img.Image image) {
        final outcome = _process(image);
        if (outcome is PreprocessFailure) {
          fail('rejected: ${outcome.quality.issues}');
        }
        return const TeethProfileExtractor().extract(_expectSuccess(outcome));
      }

      const keyColor = _Rgb(72, 78, 88);
      final plain = _canvas(background: 222);
      _drawKey(plain, centerX: 360, centerY: 640, width: 300, color: keyColor);
      final cluttered = _canvas(background: 222);
      // Larger elongated object near the top of the guide, away from the
      // centre crosshair. Shape scoring alone would pick this object.
      _fillRect(cluttered, 110, 380, 640, 450, keyColor);
      _drawKey(
        cluttered,
        centerX: 360,
        centerY: 640,
        width: 300,
        color: keyColor,
      );
      final clutteredOutcome = _process(cluttered);
      if (clutteredOutcome is PreprocessFailure) {
        fail('cluttered key rejected: ${clutteredOutcome.quality.issues}');
      }
      expect(
        cosineFromUnitVectors(profileFor(plain), profileFor(cluttered)),
        greaterThan(0.8),
      );
    });

    test(
      'accepts a silver key held in a hand over a blurred multicolour background',
      () {
        img.Image scene() {
          final image = _canvas(background: 40);
          for (var y = 0; y < image.height; y++) {
            for (var x = 0; x < image.width; x++) {
              final wave = math.sin(y * 0.006) * 0.22;
              final t = ((x - 360) / 720 + wave + 0.5).clamp(0.0, 1.0);
              final smooth = t * t * (3 - 2 * t);
              var r = 44 + (188 - 44) * smooth;
              var g = 36 + (160 - 36) * smooth;
              var b = 30 + (122 - 30) * smooth;
              final dx = (x - 560) / 150.0;
              final dy = (y - 860) / 140.0;
              final blob = math.exp(-(dx * dx + dy * dy) / 2);
              r += 32 * blob;
              g += 22 * blob;
              b -= 8 * blob;
              image.setPixelRgb(
                x,
                y,
                r.round().clamp(0, 255),
                g.round().clamp(0, 255),
                b.round().clamp(0, 255),
              );
            }
          }
          return image;
        }

        const keyColour = _Rgb(174, 172, 165);
        void drawRidgeKey(img.Image image) {
          _drawKey(
            image,
            centerX: 360,
            centerY: 640,
            width: 350,
            color: keyColour,
          );
          _fillRect(image, 300, 630, 560, 640, const _Rgb(232, 230, 222));
        }

        final plain = _canvas(background: 42);
        drawRidgeKey(plain);
        final complex = scene();
        // Hand holding the key by the head at the lower-left.
        _fillEllipse(complex, 170, 770, 175, 150, const _Rgb(214, 158, 132));
        _fillEllipse(complex, 300, 720, 65, 95, const _Rgb(228, 176, 150));
        drawRidgeKey(complex);
        final plainOutcome = _process(plain);
        final complexOutcome = _process(complex);
        if (plainOutcome is PreprocessFailure) {
          fail('plain rejected: ${plainOutcome.quality.issues}');
        }
        if (complexOutcome is PreprocessFailure) {
          fail('complex rejected: ${complexOutcome.quality.issues}');
        }
        final plainProfile = const TeethProfileExtractor().extract(
          _expectSuccess(plainOutcome),
        );
        final complexProfile = const TeethProfileExtractor().extract(
          _expectSuccess(complexOutcome),
        );
        expect(
          cosineFromUnitVectors(plainProfile, complexProfile),
          greaterThan(0.75),
        );
      },
    );

    test('separates a neutral silver key from a warm beige background', () {
      const keyColour = _Rgb(176, 173, 167);
      final plain = _canvas(background: 40);
      _drawKey(plain, centerX: 360, centerY: 640, width: 350, color: keyColour);
      final warm = _canvas(background: 160);
      for (var y = 0; y < warm.height; y++) {
        for (var x = 0; x < warm.width; x++) {
          final shade =
              1.0 + 0.08 * math.sin(y * 0.008) + 0.05 * math.sin(x * 0.005);
          final grain = ((x * 73856093 ^ y * 19349663) & 0xFF) % 21 - 10;
          warm.setPixelRgb(
            x,
            y,
            (190 * shade + grain).round().clamp(0, 255),
            (163 * shade + grain).round().clamp(0, 255),
            (123 * shade + grain).round().clamp(0, 255),
          );
        }
      }
      _drawKey(warm, centerX: 360, centerY: 640, width: 350, color: keyColour);
      final plainOutcome = _process(plain);
      final warmOutcome = _process(warm);
      if (plainOutcome is PreprocessFailure) {
        fail('plain rejected: ${plainOutcome.quality.issues}');
      }
      if (warmOutcome is PreprocessFailure) {
        fail('warm key rejected: ${warmOutcome.quality.issues}');
      }
      final plainProfile = const TeethProfileExtractor().extract(
        _expectSuccess(plainOutcome),
      );
      final warmProfile = const TeethProfileExtractor().extract(
        _expectSuccess(warmOutcome),
      );
      expect(
        cosineFromUnitVectors(plainProfile, warmProfile),
        greaterThan(0.8),
      );
    });

    test(
      'does not mark a key clipped when only an occluded head rim reaches the guide edge',
      () {
        final source = _canvas(background: 222);
        _drawKey(
          source,
          centerX: 320,
          centerY: 640,
          width: 480,
          color: const _Rgb(72, 78, 88),
        );
        final vertical = _rotateOnBackground(
          source,
          90,
          const _Rgb(222, 222, 222),
        );
        // Most of the head is hidden by the thumb (background colour); only a
        // thin right rim continues past the lower guide edge.
        _fillEllipse(vertical, 358, 828, 62, 100, const _Rgb(222, 222, 222));
        _fillRect(vertical, 424, 820, 446, 1020, const _Rgb(72, 78, 88));
        final outcome = _process(vertical);
        if (outcome is PreprocessFailure) {
          fail('occluded-head key rejected: ${outcome.quality.issues}');
        }
        final processed = _expectSuccess(outcome);
        expect(processed.foregroundPixels, greaterThan(3000));
      },
    );

    test('rejects a tiny fragment instead of scanning it as a key', () {
      final image = _canvas(background: 226);
      // A small dark sliver near the crosshair: a fragment of something, far
      // smaller than any real key. It must not be stretched into a full key
      // scan ("tiny silhouette" regression).
      _fillRect(image, 344, 632, 392, 648, const _Rgb(72, 78, 88));
      final outcome = _process(image);
      expect(outcome, isA<PreprocessFailure>());
      final issues = (outcome as PreprocessFailure).quality.issues;
      expect(
        issues.contains(CaptureIssue.keyNotFound) ||
            issues.contains(CaptureIssue.ambiguousMask),
        isTrue,
        reason: 'unexpected issues: $issues',
      );
    });

    test('rejects a wood-grain surface with no key', () {
      final wood = _canvas(background: 190);
      for (var y = 0; y < wood.height; y++) {
        for (var x = 0; x < wood.width; x++) {
          final grain =
              math.sin(y * 0.09 + math.sin(x * 0.012) * 2.2) * 18 +
              math.sin(y * 0.31 + x * 0.004) * 8 +
              math.sin((x + y) * 0.02) * 6;
          wood.setPixelRgb(
            x,
            y,
            (186 + grain).round().clamp(0, 255),
            (142 + grain * 0.9).round().clamp(0, 255),
            (98 + grain * 0.75).round().clamp(0, 255),
          );
        }
      }
      final outcome = _process(wood);
      expect(outcome, isA<PreprocessFailure>());
      final issues = (outcome as PreprocessFailure).quality.issues;
      expect(
        issues.contains(CaptureIssue.keyNotFound) ||
            issues.contains(CaptureIssue.ambiguousMask),
        isTrue,
        reason: 'unexpected issues: $issues',
      );
    });
  });
}
