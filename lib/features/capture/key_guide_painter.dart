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
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.miter;
    final fill = Paint()
      ..color = color.withAlpha(16)
      ..style = PaintingStyle.fill;
    canvas.drawRect(rect, fill);
    canvas.drawRect(rect, stroke);

    // Short square corner accents make the usable area clear without
    // indicating a required blade orientation.
    final accent = Paint()
      ..color = color.withAlpha(235)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.miter;
    final length = rect.shortestSide * 0.09;
    final corners = <(Offset, Offset, Offset)>[
      (
        Offset(rect.left, rect.top + length),
        Offset(rect.left, rect.top),
        Offset(rect.left + length, rect.top),
      ),
      (
        Offset(rect.right - length, rect.top),
        Offset(rect.right, rect.top),
        Offset(rect.right, rect.top + length),
      ),
      (
        Offset(rect.left, rect.bottom - length),
        Offset(rect.left, rect.bottom),
        Offset(rect.left + length, rect.bottom),
      ),
      (
        Offset(rect.right - length, rect.bottom),
        Offset(rect.right, rect.bottom),
        Offset(rect.right, rect.bottom - length),
      ),
    ];
    for (final corner in corners) {
      final path = Path()
        ..moveTo(corner.$1.dx, corner.$1.dy)
        ..lineTo(corner.$2.dx, corner.$2.dy)
        ..lineTo(corner.$3.dx, corner.$3.dy);
      canvas.drawPath(path, accent);
    }
  }

  @override
  bool shouldRepaint(covariant KeyGuidePainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.guideRect != guideRect;
  }
}
