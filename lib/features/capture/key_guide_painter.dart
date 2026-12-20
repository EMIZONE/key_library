import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../services/camera/capture_geometry.dart';

/// Generous capture area for a key blade held at any angle or face.
///
/// The painter only draws the guide; the rectangle it receives is also the
/// source of the normalized crop sent to the preprocessor.
class KeyGuidePainter extends CustomPainter {
  const KeyGuidePainter({required this.color, this.guideRect});

  final Color color;
  final Rect? guideRect;

  @override
  void paint(Canvas canvas, Size size) {
    final rect =
        guideRect ??
        CaptureGeometry.guideRectFor(Size(size.width, size.height));
    final radius = Radius.circular(math.min(rect.width, rect.height) * 0.11);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final fill = Paint()
      ..color = color.withAlpha(16)
      ..style = PaintingStyle.fill;
    final frame = RRect.fromRectAndRadius(rect, radius);
    canvas.drawRRect(frame, fill);
    canvas.drawRRect(frame, stroke);

    // Short corner accents make the usable area clear without indicating a
    // required blade orientation.
    final accent = Paint()
      ..color = color.withAlpha(235)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.round;
    final length = rect.shortestSide * 0.09;
    final r = radius.x;
    final corners = <(Offset, Offset, Offset)>[
      (
        Offset(rect.left, rect.top + r + length),
        Offset(rect.left, rect.top + r),
        Offset(rect.left + r + length, rect.top),
      ),
      (
        Offset(rect.right - r - length, rect.top),
        Offset(rect.right - r, rect.top),
        Offset(rect.right, rect.top + r + length),
      ),
      (
        Offset(rect.left, rect.bottom - r - length),
        Offset(rect.left, rect.bottom - r),
        Offset(rect.left + r + length, rect.bottom),
      ),
      (
        Offset(rect.right - r - length, rect.bottom),
        Offset(rect.right - r, rect.bottom),
        Offset(rect.right, rect.bottom - r - length),
      ),
    ];
    for (final corner in corners) {
      final path = Path()
        ..moveTo(corner.$1.dx, corner.$1.dy)
        ..quadraticBezierTo(
          corner.$2.dx,
          corner.$2.dy,
          corner.$3.dx,
          corner.$3.dy,
        );
      canvas.drawPath(path, accent);
    }
  }

  @override
  bool shouldRepaint(covariant KeyGuidePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.guideRect != guideRect;
  }
}
