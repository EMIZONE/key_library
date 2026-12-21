import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/ml/background_separator.dart';
import 'package:offline_key_identifier/services/ml/rgb_image_data.dart';

void _setPixel(Uint8List rgb, int width, int x, int y, int r, int g, int b) {
  final i = (y * width + x) * 3;
  rgb[i] = r;
  rgb[i + 1] = g;
  rgb[i + 2] = b;
}

RgbImageData _image(Uint8List rgb, int size) =>
    RgbImageData(width: size, height: size, rgb: rgb);

void main() {
  const size = 96;
  const x0 = 4;
  const y0 = 4;
  const x1 = 91;
  const y1 = 91;

  BackgroundSeparation _separate(RgbImageData image) {
    return const BackgroundSeparator().separate(
      image,
      x0: x0,
      y0: y0,
      x1: x1,
      y1: y1,
    );
  }

  test('fits a local colour plane on a lit gradient even with an outlier '
      'object touching the border ring', () {
    final rgb = Uint8List(size * size * 3);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final value = (120 + 80 * x / (size - 1)).round();
        _setPixel(rgb, size, x, y, value, value, value);
      }
    }
    // Dark horizontal bar spanning the whole guide so part of it lies in the
    // left and right border ring; the robust fit must ignore it.
    for (var y = 40; y <= 55; y++) {
      for (var x = 0; x < size; x++) {
        _setPixel(rgb, size, x, y, 30, 30, 30);
      }
    }

    final separation = _separate(_image(rgb, size));
    final plane = separation.background.plane;
    expect(plane, isNotNull);
    // Sampled horizontal gradient values at the guide interior.
    expect(plane!.colorAt(24, 24).r, closeTo(120 + 80 * 24 / (size - 1), 6));
    expect(plane.colorAt(72, 72).r, closeTo(120 + 80 * 72 / (size - 1), 6));
    expect(separation.ringInlierFraction, greaterThan(0.6));
    // The bar is foreground; lit background corners stay background.
    final fg = separation.foreground;
    int at(int x, int y) => fg[y * size + x];
    expect(at(48, 48), 255);
    expect(at(10, 10), 0);
    expect(at(85, 85), 0);
  });

  test('classifies a soft cast shadow with the background chromaticity as '
      'background', () {
    final rgb = Uint8List(size * size * 3);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        _setPixel(rgb, size, x, y, 220, 220, 220);
      }
    }
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final dx = (x - 48) / 30.0;
        final dy = (y - 48) / 12.0;
        if (dx * dx + dy * dy <= 1.0) {
          _setPixel(rgb, size, x, y, 170, 170, 170);
        }
      }
    }

    final separation = _separate(_image(rgb, size));
    expect(separation.shadowPixels, greaterThan(100));
    expect(separation.foreground[48 * size + 48], 0);
    final foregroundCount = separation.foreground.where((v) => v != 0).length;
    expect(foregroundCount, lessThan(200));
  });

  test('leaves a low-contrast object as background on a flat surface', () {
    final rgb = Uint8List(size * size * 3);
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        _setPixel(rgb, size, x, y, 200, 200, 200);
      }
    }
    for (var y = 40; y <= 55; y++) {
      for (var x = 10; x <= 85; x++) {
        _setPixel(rgb, size, x, y, 186, 186, 186);
      }
    }

    final separation = _separate(_image(rgb, size));
    expect(separation.foreground[48 * size + 48], 0);
    expect(
      separation.background.lumaTolerance,
      lessThan(32),
      reason: 'a flat background must keep tight adaptive tolerances',
    );
    final foregroundCount = separation.foreground.where((v) => v != 0).length;
    expect(foregroundCount, lessThan(60));
  });
}
