import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:offline_key_identifier/services/matching/dimple_comparator.dart';
import 'package:offline_key_identifier/services/ml/dimple/dimple_band.dart';
import 'package:offline_key_identifier/services/ml/dimple/dimple_channel_descriptor.dart';
import 'package:offline_key_identifier/services/ml/dimple/dimple_engine.dart';

const int _size = 384;

class _Circle {
  const _Circle(this.x, this.y, this.radius, this.dark);
  final int x;
  final int y;
  final double radius;
  final bool dark;
}

/// Synthetic rectified face: bright vertical blade strip on black, with dark
/// or bright circular dimples.
({Uint8List rgb, Uint8List mask}) _face(
  List<_Circle> circles, {
  bool Function(int x, int y)? maskOverride,
}) {
  final rgb = Uint8List(_size * _size * 3);
  final mask = Uint8List(_size * _size);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      final idx = y * _size + x;
      final inBlade = x >= 130 && x < 254 && y >= 0 && y < _size;
      final inMask = maskOverride == null ? inBlade : maskOverride(x, y);
      var luma = 18;
      if (inBlade) luma = 135;
      for (final c in circles) {
        final d = math.sqrt((x - c.x) * (x - c.x) + (y - c.y) * (y - c.y));
        if (d <= c.radius) {
          luma = c.dark ? 45 : 215;
        }
      }
      if (inMask) mask[idx] = 255;
      rgb[idx * 3] = luma;
      rgb[idx * 3 + 1] = luma;
      rgb[idx * 3 + 2] = luma;
    }
  }
  return (rgb: rgb, mask: mask);
}

/// More realistic synthetic dimple face: a blade with two dark longitudinal
/// guide lines, concave dimples with a soft rim and optional lighting change,
/// shading and sensor noise.
({Uint8List rgb, Uint8List mask}) _keyFace({
  required List<(int x, int y, double r)> dimples,
  int seed = 1,
  double brightness = 0,
  double gain = 1.0,
  double shadeX = 0,
  double shadeY = 0,
  int lineShift = 0,
}) {
  final rgb = Uint8List(_size * _size * 3);
  final mask = Uint8List(_size * _size);
  final random = math.Random(seed);
  for (var y = 0; y < _size; y++) {
    for (var x = 0; x < _size; x++) {
      final idx = y * _size + x;
      var luma = 20.0 + random.nextDouble() * 4 - 2;
      final inBlade = x >= 130 && x < 254;
      if (inBlade) {
        mask[idx] = 255;
        var base = 135.0 * gain + brightness;
        base += shadeX * (x - 192) / 62.0 + shadeY * (y - 192) / 192.0;
        luma = base + random.nextDouble() * 6 - 3;
        final left = 166 + lineShift;
        final right = 217 + lineShift;
        if (x >= left && x <= left + 2) luma -= 58;
        if (x >= right && x <= right + 2) luma -= 58;
        for (final dimple in dimples) {
          final dx = x - dimple.$1;
          final dy = y - dimple.$2;
          final d = math.sqrt(dx * dx + dy * dy);
          final r = dimple.$3;
          if (d <= r) {
            final t = d / r;
            // Concave hole: dark centre fading towards the rim, with a small
            // bright lip just inside the edge.
            luma += -58 * (1 - t * t) + 16 * (t > 0.72 && t < 0.94 ? 1 : 0);
          } else if (d <= r + 1.5) {
            luma -= 10;
          }
        }
      }
      final v = luma.round().clamp(0, 255);
      rgb[idx * 3] = v;
      rgb[idx * 3 + 1] = v;
      rgb[idx * 3 + 2] = v;
    }
  }
  return (rgb: rgb, mask: mask);
}

const _keyAPattern = <(int x, int y, double r)>[
  (184, 46, 9),
  (201, 86, 10),
  (186, 132, 8),
  (202, 178, 10),
  (187, 228, 9),
  (200, 276, 8),
  (188, 322, 10),
];

const _keyBPattern = <(int x, int y, double r)>[
  (186, 62, 9),
  (201, 110, 10),
  (186, 160, 8),
  (200, 210, 10),
  (188, 262, 9),
  (202, 304, 8),
];

void main() {
  const engine = DimpleEngine();
  const patternA = <_Circle>[
    _Circle(192, 70, 8, true),
    _Circle(192, 130, 9, true),
    _Circle(192, 200, 8, true),
    _Circle(192, 260, 10, true),
    _Circle(192, 320, 7, true),
  ];
  const patternB = <_Circle>[
    _Circle(192, 70, 8, true),
    _Circle(192, 130, 9, true),
    _Circle(192, 300, 10, true),
    _Circle(192, 345, 7, true),
  ];

  test('detects synthetic dimples on a rectified face', () {
    final face = _face(patternA);
    final points = DimpleDetector.detect(face.rgb, face.mask, _size);
    expect(points.length, inInclusiveRange(4, 8));
    for (final expected in patternA) {
      final match = points.any(
        (p) => (p.x - expected.x).abs() <= 10 && (p.y - expected.y).abs() <= 10,
      );
      expect(match, isTrue, reason: 'missing dimple near ${expected.y}');
    }
  });

  test('channel descriptor matches same face rotated 180° but separates '
      'different patterns', () {
    final faceA = _face(patternA);
    final a = DimpleEngine.descriptorFromFace(faceA.rgb, faceA.mask)!;
    final a2 = DimpleEngine.descriptorFromFace(faceA.rgb, faceA.mask)!;
    final faceB = _face(patternB);
    final b = DimpleEngine.descriptorFromFace(faceB.rgb, faceB.mask)!;
    expect(
      a.length,
      DimpleChannelDescriptor.columns * DimpleChannelDescriptor.rows,
    );
    expect(a.length, DimpleEngine.gridColumns * DimpleEngine.gridRows);
    expect(
      a.fold<double>(0, (sum, value) => sum + value * value),
      closeTo(1.0, 1e-9),
    );
    const comparator = DimpleComparator();
    expect(comparator.compare(a, a2).similarity, greaterThan(0.95));

    List<double> rotate180(List<double> source) {
      const columns = DimpleChannelDescriptor.columns;
      const rows = DimpleChannelDescriptor.rows;
      final out = List<double>.filled(source.length, 0);
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < columns; x++) {
          out[(rows - 1 - y) * columns + (columns - 1 - x)] =
              source[y * columns + x];
        }
      }
      return out;
    }

    final rotated = comparator.compare(a, rotate180(a2));
    expect(rotated.similarity, greaterThan(0.9));
    expect(rotated.reversed, isTrue);
    final different = comparator.compare(a, b);
    expect(different.similarity, lessThan(0.75));
  });

  test('channel descriptor is robust to lighting changes and small shifts', () {
    final capture1 = _keyFace(dimples: _keyAPattern, seed: 1);
    final capture2 = _keyFace(
      dimples: _keyAPattern,
      seed: 7,
      brightness: -14,
      gain: 0.86,
      shadeX: 24,
      shadeY: -16,
      lineShift: 1,
    );
    final other = _keyFace(dimples: _keyBPattern, seed: 3);
    final analysis1 = DimpleChannelDescriptor.analyze(
      capture1.rgb,
      capture1.mask,
      _size,
    );
    final analysis2 = DimpleChannelDescriptor.analyze(
      capture2.rgb,
      capture2.mask,
      _size,
    );
    final analysisOther = DimpleChannelDescriptor.analyze(
      other.rgb,
      other.mask,
      _size,
    );
    expect(analysis1, isNotNull);
    expect(analysis2, isNotNull);
    expect(analysisOther, isNotNull);
    expect(analysis1!.band.fromLines, isTrue);
    expect(analysis2!.band.fromLines, isTrue);
    expect(analysis1.band.leftFraction, inInclusiveRange(0.20, 0.42));
    expect(analysis1.band.rightFraction, inInclusiveRange(0.58, 0.80));
    expect(
      analysis1.enhancedStrip,
      hasLength(
        DimpleChannelDescriptor.stripWidth *
            DimpleChannelDescriptor.stripHeight,
      ),
    );

    const comparator = DimpleComparator();
    final same = comparator.compare(analysis1.descriptor, analysis2.descriptor);
    final different = comparator.compare(
      analysis1.descriptor,
      analysisOther!.descriptor,
    );
    printOnFailure(
      'same=${same.similarity.toStringAsFixed(3)} '
      'different=${different.similarity.toStringAsFixed(3)} '
      'energy=${analysis1.edgeEnergy.toStringAsFixed(2)}',
    );
    expect(same.similarity, greaterThan(0.5));
    expect(different.similarity, lessThan(same.similarity - 0.2));
  });

  test('comparator tolerates small grid shifts and 180° rotation', () {
    final faceA = _keyFace(dimples: _keyAPattern, seed: 4);
    final descriptor = DimpleEngine.descriptorFromFace(faceA.rgb, faceA.mask)!;
    const columns = DimpleChannelDescriptor.columns;
    const rows = DimpleChannelDescriptor.rows;
    List<double> shift(List<double> source, int dx, int dy) {
      final out = List<double>.filled(source.length, 0);
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < columns; x++) {
          final sx = x - dx;
          final sy = y - dy;
          if (sx < 0 || sy < 0 || sx >= columns || sy >= rows) continue;
          out[y * columns + x] = source[sy * columns + sx];
        }
      }
      return out;
    }

    const comparator = DimpleComparator();
    final unshifted = comparator.compare(descriptor, descriptor).similarity;
    final shifted = comparator
        .compare(descriptor, shift(descriptor, 1, 2))
        .similarity;
    expect(shifted, greaterThan(0.85));
    expect(shifted, lessThanOrEqualTo(unshifted + 1e-9));
  });

  test('restricts dimples to the channel between the two guide lines', () {
    // Blade with two persistent dark guide lines and decoy circles outside.
    final rgb = Uint8List(_size * _size * 3);
    final mask = Uint8List(_size * _size);
    void setLuma(int x, int y, int luma) {
      final idx = y * _size + x;
      rgb[idx * 3] = luma;
      rgb[idx * 3 + 1] = luma;
      rgb[idx * 3 + 2] = luma;
    }

    for (var y = 0; y < _size; y++) {
      for (var x = 60; x < 324; x++) {
        mask[y * _size + x] = 255;
        var luma = 140;
        if ((x >= 148 && x <= 151) || (x >= 228 && x <= 231)) luma = 50;
        for (final c in const <(int, int, double)>[
          (190, 140, 10),
          (190, 230, 10),
          (95, 160, 10), // decoy outside the channel
          (288, 250, 10), // decoy outside the channel
        ]) {
          final dx = x - c.$1;
          final dy = y - c.$2;
          if (dx * dx + dy * dy <= c.$3 * c.$3) luma = 55;
        }
        setLuma(x, y, luma);
      }
    }
    final result = DimpleDetector.detectDetailed(rgb, mask, _size);
    expect(result.bandFromLines, isTrue);
    expect(result.bandLeftFraction, inInclusiveRange(0.20, 0.42));
    expect(result.bandRightFraction, inInclusiveRange(0.58, 0.80));
    final bandLeftPx = 60 + result.bandLeftFraction * result.faceWidthPx;
    final bandRightPx = 60 + result.bandRightFraction * result.faceWidthPx;
    expect(result.points.length, inInclusiveRange(2, 4));
    for (final point in result.points) {
      expect(point.x, greaterThanOrEqualTo(bandLeftPx - 2));
      expect(point.x, lessThanOrEqualTo(bandRightPx + 2));
      expect((point.x - 190).abs(), lessThan(20));
    }
    // The channel descriptor also finds both guide lines.
    final channel = DimpleChannelDescriptor.analyze(rgb, mask, _size);
    expect(channel, isNotNull);
    expect(channel!.band.fromLines, isTrue);
  });

  test('extracts a face and diagnostic overlay from a synthetic JPEG', () {
    final image = img.Image(width: 640, height: 640, numChannels: 3);
    for (var y = 0; y < 640; y++) {
      for (var x = 0; x < 640; x++) {
        var luma = 18;
        if (x >= 250 && x < 390 && y >= 150 && y < 500) luma = 150;
        for (final c in patternA) {
          final dx = x - 320;
          final dy = y - (c.y + 120);
          if (dx * dx + dy * dy <= (c.radius * 1.9) * (c.radius * 1.9)) {
            luma = 55;
          }
        }
        image.setPixelRgb(x, y, luma, luma, luma);
      }
    }
    final jpeg = Uint8List.fromList(img.encodeJpg(image, quality: 92));
    final result = engine.processJpeg(jpeg);
    expect(result.success, isTrue, reason: '${result.issues}');
    expect(result.points.length, greaterThanOrEqualTo(4));
    expect(
      result.rgb,
      hasLength(DimpleEngine.faceSize * DimpleEngine.faceSize * 3),
    );
    expect(
      result.mask,
      hasLength(DimpleEngine.faceSize * DimpleEngine.faceSize),
    );
    expect(result.thumbnailJpeg, isNotNull);
    expect(result.diagnosticJpeg, isNotNull);
    final descriptor = DimpleEngine.descriptorFromFace(
      result.rgb!,
      result.mask!,
    );
    expect(descriptor, isNotNull);
    expect(
      descriptor!.length,
      DimpleChannelDescriptor.columns * DimpleChannelDescriptor.rows,
    );
    final diagnostic = img.decodeJpg(result.diagnosticJpeg!)!;
    expect(diagnostic.height, DimpleEngine.faceSize);
    expect(
      diagnostic.width,
      DimpleEngine.faceSize * 2 + DimpleChannelDescriptor.stripWidth * 2,
    );

    // Normal release builds skip the diagnostic overlay while keeping the
    // thumbnail and descriptor result.
    final releaseResult = const DimpleEngine(
      enableDiagnostics: false,
    ).processJpeg(jpeg);
    expect(releaseResult.success, isTrue);
    expect(releaseResult.thumbnailJpeg, isNotNull);
    expect(releaseResult.diagnosticJpeg, isNull);
    expect(releaseResult.points.length, result.points.length);
    expect(releaseResult.rgb, result.rgb);
    expect(releaseResult.mask, result.mask);
  });

  test(
    'anchors the band on the relief channel when there are no guide lines',
    () {
      // Shaft with a dimple column on its right side and no longitudinal
      // grooves: the band must follow the dimples, not the geometric centre.
      final rgb = Uint8List(_size * _size * 3);
      final mask = Uint8List(_size * _size);
      final random = math.Random(11);
      const column = <(int, int, double)>[
        (212, 60, 10),
        (212, 120, 9),
        (212, 200, 11),
        (212, 300, 9),
      ];
      for (var y = 0; y < _size; y++) {
        for (var x = 0; x < _size; x++) {
          final idx = y * _size + x;
          var luma = 22.0 + random.nextDouble() * 4 - 2;
          if (x >= 130 && x < 254) {
            mask[idx] = 255;
            luma = 135 + random.nextDouble() * 6 - 3;
            for (final (cx, cy, r) in column) {
              final dx = x - cx;
              final dy = y - cy;
              final d = math.sqrt(dx * dx + dy * dy);
              if (d <= r) luma -= 58 * (1 - (d * d) / (r * r));
            }
          }
          final v = luma.round().clamp(0, 255);
          rgb[idx * 3] = v;
          rgb[idx * 3 + 1] = v;
          rgb[idx * 3 + 2] = v;
        }
      }
      final band = DimpleBandDetector.detect(rgb, mask, _size);
      expect(band.source, DimpleBandSource.relief);
      expect(band.left, lessThanOrEqualTo(202));
      expect(band.right, greaterThanOrEqualTo(222));
      expect(
        band.width,
        closeTo(
          band.faceWidthPx * DimpleBandDetector.reliefBandWidthFraction,
          1.5,
        ),
      );
    },
  );

  test('channel descriptor ignores the blade head and tip ends', () {
    final face = _keyFace(dimples: _keyAPattern, seed: 2);
    final edited = Uint8List.fromList(face.rgb);
    // Repaint the head (first rows) and the tip end; both lie inside the
    // trimmed rows of the descriptor grid.
    for (var y = 0; y < 24; y++) {
      for (var x = 130; x < 254; x++) {
        final i = (y * _size + x) * 3;
        edited[i] = 225;
        edited[i + 1] = 225;
        edited[i + 2] = 225;
      }
    }
    for (var y = _size - 28; y < _size; y++) {
      for (var x = 130; x < 254; x++) {
        final i = (y * _size + x) * 3;
        edited[i] = 48;
        edited[i + 1] = 48;
        edited[i + 2] = 48;
      }
    }
    final original = DimpleEngine.descriptorFromFace(face.rgb, face.mask)!;
    final changed = DimpleEngine.descriptorFromFace(edited, face.mask)!;
    const columns = DimpleChannelDescriptor.columns;
    const rows = DimpleChannelDescriptor.rows;
    final trimRows = (rows * DimpleChannelDescriptor.verticalTrimFraction)
        .round();
    expect(trimRows, greaterThan(0));
    var middleEnergy = 0.0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < columns; c++) {
        final value = original[r * columns + c];
        if (r < trimRows || r >= rows - trimRows) {
          expect(value, 0.0, reason: 'row $r column $c must be trimmed');
        } else {
          middleEnergy += value * value;
        }
      }
    }
    expect(middleEnergy, closeTo(1.0, 1e-9));
    final similarity = const DimpleComparator()
        .compare(original, changed)
        .similarity;
    expect(similarity, greaterThan(0.95));
  });

  test('uses the centred fallback band on a featureless blade', () {
    final rgb = Uint8List(_size * _size * 3);
    final mask = Uint8List(_size * _size);
    final random = math.Random(5);
    for (var y = 0; y < _size; y++) {
      for (var x = 0; x < _size; x++) {
        final idx = y * _size + x;
        var luma = 22.0;
        if (x >= 130 && x < 254) {
          mask[idx] = 255;
          luma = 135 + random.nextDouble() * 2 - 1;
        }
        final v = luma.round().clamp(0, 255);
        rgb[idx * 3] = v;
        rgb[idx * 3 + 1] = v;
        rgb[idx * 3 + 2] = v;
      }
    }
    final band = DimpleBandDetector.detect(rgb, mask, _size);
    expect(band.source, DimpleBandSource.fallback);
    expect(band.center, closeTo(_size / 2, 1.0));
  });

  test('rejects a blank background without a key', () {
    final image = img.Image(width: 384, height: 384, numChannels: 3);
    for (var y = 0; y < 384; y++) {
      for (var x = 0; x < 384; x++) {
        image.setPixelRgb(x, y, 20, 20, 20);
      }
    }
    final jpeg = Uint8List.fromList(img.encodeJpg(image, quality: 85));
    final result = engine.processJpeg(jpeg);
    expect(result.success, isFalse);
    expect(result.issues, isNotEmpty);
  });
}
