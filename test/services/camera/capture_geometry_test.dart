import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/camera/capture_geometry.dart';

void main() {
  group('CaptureGeometry', () {
    test('maps the visible guide back onto the covered image region', () {
      const viewport = Size(400, 800);
      const aspect = 0.75;
      final geometry = CaptureGeometry.resolve(
        viewportSize: viewport,
        previewAspectRatio: aspect,
      )!;
      final region = geometry.normalizedGuide;
      expect(region.isUsable, isTrue);
      expect(region.left, inInclusiveRange(0.0, 1.0));
      expect(region.top, inInclusiveRange(0.0, 1.0));
      expect(region.right, lessThanOrEqualTo(1.000001));
      expect(region.bottom, lessThanOrEqualTo(1.000001));

      // Convert the normalized region back to viewport pixels through the
      // same BoxFit.cover transform and verify it is the drawn guide.
      final displayed = geometry.displayedImageRect;
      final image = geometry.imageSize;
      final inverseLeft = displayed.left + region.left * displayed.width;
      final inverseTop = displayed.top + region.top * displayed.height;
      final inverseWidth = region.width * displayed.width;
      final inverseHeight = region.height * displayed.height;
      expect(inverseLeft, closeTo(geometry.guideRect.left, 1e-6));
      expect(inverseTop, closeTo(geometry.guideRect.top, 1e-6));
      expect(inverseWidth, closeTo(geometry.guideRect.width, 1e-6));
      expect(inverseHeight, closeTo(geometry.guideRect.height, 1e-6));
      final pixelsWide = inverseWidth / (displayed.width / image.width);
      final pixelsHigh = inverseHeight / (displayed.height / image.height);
      expect(
        pixelsWide,
        closeTo(pixelsHigh, 1e-6),
        reason: 'The square guide maps to a square region in image pixels.',
      );
    });

    test(
      'handles tall, wide, and landscape viewports without invalid crops',
      () {
        for (final testCase in <(Size, double)>[
          (const Size(360, 800), 0.75),
          (const Size(412, 915), 0.75),
          (const Size(800, 360), 0.75),
          (const Size(400, 800), 9 / 16),
          (const Size(400, 800), 4 / 3),
        ]) {
          final geometry = CaptureGeometry.resolve(
            viewportSize: testCase.$1,
            previewAspectRatio: testCase.$2,
          )!;
          final region = geometry.normalizedGuide;
          expect(region.isUsable, isTrue, reason: '$testCase');
          expect(region.width, greaterThan(0.2), reason: '$testCase');
          expect(region.height, greaterThan(0.2), reason: '$testCase');
          expect(
            geometry.guideRect.center.dx,
            closeTo(geometry.viewportSize.width / 2, 1e-6),
          );
        }
      },
    );

    test('falls back to a portrait ratio and rejects impossible sizes', () {
      final fallback = CaptureGeometry.resolve(
        viewportSize: const Size(300, 600),
        previewAspectRatio: null,
      )!;
      expect(fallback.previewAspectRatio, 0.75);
      expect(
        CaptureGeometry.resolve(
          viewportSize: Size.zero,
          previewAspectRatio: 0.75,
        ),
        isNull,
      );
    });
  });
}
