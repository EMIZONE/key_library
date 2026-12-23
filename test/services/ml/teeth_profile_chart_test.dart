import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:offline_key_identifier/domain/models/teeth_profile.dart';
import 'package:offline_key_identifier/services/ml/teeth_profile_chart.dart';

void main() {
  test('renders a lossless PNG with the requested dimensions', () async {
    final profile = TeethProfile(
      top: <double>[for (var i = 0; i < 64; i++) i.isEven ? 0.2 : 0.0],
      bottom: <double>[for (var i = 0; i < 64; i++) i % 8 < 2 ? -0.15 : 0.0],
    );
    final bytes = await renderTeethProfileChartPng(
      profile,
      width: 320,
      height: 120,
    );
    expect(bytes.sublist(0, 8), <int>[137, 80, 78, 71, 13, 10, 26, 10]);
    final decoded = img.decodePng(bytes);
    expect(decoded, isNotNull);
    expect(decoded!.width, 320);
    expect(decoded.height, 120);
  });

  test('geometry uses one uniform scale and fills the blade silhouette', () {
    final geometry = TeethChartGeometry(
      columns: 4,
      depthUnit: 0.1,
      size: const ui.Size(400, 200),
    );
    expect(geometry.isUsable, isTrue);
    expect(geometry.bodyHalf, greaterThan(0));
    expect(geometry.depthAmplitude, lessThanOrEqualTo(geometry.bodyHalf));
    final fill = geometry.buildFillPath(
      const <double?>[0, 0, 0, 0],
      const <double?>[0, 0, 0, 0],
    );
    expect(fill.computeMetrics().isNotEmpty, isTrue);
  });
}
