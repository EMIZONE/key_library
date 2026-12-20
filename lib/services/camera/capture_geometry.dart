import 'dart:math' as math;
import 'dart:ui';

import '../../domain/models/capture_region.dart';

/// Maps the on-screen capture guide onto the oriented camera image.
///
/// The preview uses [BoxFit.cover], so the visible area is a centered crop of
/// the image. The guide is drawn in viewport coordinates and transformed into
/// normalized image-space fractions; the same fractions are sent to the
/// still-image preprocessor so the guide is not merely decorative.
class CaptureGeometry {
  const CaptureGeometry({
    required this.viewportSize,
    required this.previewAspectRatio,
    required this.guideRect,
  });

  final Size viewportSize;

  /// Oriented image width divided by height (for example 0.75 in portrait).
  final double previewAspectRatio;

  /// Guide rectangle in viewport logical pixels.
  final Rect guideRect;

  /// Computes a generous square guide that stays clear of the top and bottom
  /// control strips.
  static Rect guideRectFor(Size viewportSize) {
    final width = viewportSize.width;
    final height = viewportSize.height;
    final side = math.min(width * 0.88, height * 0.60);
    return Rect.fromCenter(
      center: Offset(width / 2, height * 0.435),
      width: side,
      height: side,
    );
  }

  static CaptureGeometry? resolve({
    required Size viewportSize,
    required double? previewAspectRatio,
  }) {
    if (!viewportSize.width.isFinite ||
        !viewportSize.height.isFinite ||
        viewportSize.width <= 0 ||
        viewportSize.height <= 0) {
      return null;
    }
    final ratio =
        previewAspectRatio != null &&
            previewAspectRatio.isFinite &&
            previewAspectRatio > 0
        ? previewAspectRatio
        : 0.75;
    final guide = guideRectFor(viewportSize);
    return CaptureGeometry(
      viewportSize: viewportSize,
      previewAspectRatio: ratio,
      guideRect: guide,
    );
  }

  /// Oriented image dimensions used by the layout. Only the ratio matters.
  Size get imageSize => Size(previewAspectRatio * 1000, 1000);

  Rect get displayedImageRect {
    final image = imageSize;
    final scale = math.max(
      viewportSize.width / image.width,
      viewportSize.height / image.height,
    );
    final width = image.width * scale;
    final height = image.height * scale;
    return Rect.fromLTWH(
      (viewportSize.width - width) / 2,
      (viewportSize.height - height) / 2,
      width,
      height,
    );
  }

  /// Guide region as fractions of the oriented camera image.
  CaptureRegion get normalizedGuide {
    final displayed = displayedImageRect;
    final rawLeft = (guideRect.left - displayed.left) / displayed.width;
    final rawTop = (guideRect.top - displayed.top) / displayed.height;
    final rawRight = (guideRect.right - displayed.left) / displayed.width;
    final rawBottom = (guideRect.bottom - displayed.top) / displayed.height;
    final left = rawLeft.clamp(0.0, 1.0);
    final top = rawTop.clamp(0.0, 1.0);
    final right = rawRight.clamp(0.0, 1.0);
    final bottom = rawBottom.clamp(0.0, 1.0);
    return CaptureRegion(
      left: left,
      top: top,
      width: math.max(0.02, right - left),
      height: math.max(0.02, bottom - top),
    );
  }
}
