import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

class MatGuidePainter extends CustomPainter {
  const MatGuidePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height) * 0.72;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.47),
      width: side,
      height: side,
    );
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;
    final fill = Paint()
      ..color = color.withAlpha(38)
      ..style = PaintingStyle.fill;

    double mmX(double mm) => rect.left + (mm - 15) / 180 * rect.width;
    double mmY(double mm) => rect.top + (mm - 45) / 180 * rect.height;

    final cornerTargets = <({double cx, double cy, double half})>[
      (cx: 15, cy: 45, half: 11),
      (cx: 195, cy: 45, half: 8),
      (cx: 195, cy: 225, half: 8),
      (cx: 15, cy: 225, half: 8),
    ];
    for (final target in cornerTargets) {
      final targetRect = Rect.fromCenter(
        center: Offset(mmX(target.cx), mmY(target.cy)),
        width: target.half * 2 / 180 * rect.width,
        height: target.half * 2 / 180 * rect.height,
      );
      canvas.drawRect(targetRect, fill);
      canvas.drawRect(targetRect, stroke);
    }

    final silhouette = Path()
      ..moveTo(mmX(47), mmY(129))
      ..cubicTo(mmX(47), mmY(111), mmX(62), mmY(101), mmX(80), mmY(101))
      ..cubicTo(mmX(96), mmY(101), mmX(106), mmY(110), mmX(111), mmY(122))
      ..lineTo(mmX(152), mmY(122))
      ..lineTo(mmX(152), mmY(127))
      ..lineTo(mmX(158), mmY(127))
      ..lineTo(mmX(158), mmY(132))
      ..lineTo(mmX(152), mmY(132))
      ..lineTo(mmX(152), mmY(136))
      ..lineTo(mmX(163), mmY(136))
      ..lineTo(mmX(163), mmY(140))
      ..lineTo(mmX(152), mmY(140))
      ..lineTo(mmX(152), mmY(143))
      ..lineTo(mmX(111), mmY(143))
      ..cubicTo(mmX(106), mmY(155), mmX(96), mmY(164), mmX(80), mmY(164))
      ..cubicTo(mmX(62), mmY(164), mmX(47), mmY(154), mmX(47), mmY(136))
      ..close();
    _drawDashedPath(canvas, silhouette, stroke, 10, 6);
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint,
    double dashLength,
    double gapLength,
  ) {
    for (final ui.PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance += dashLength + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant MatGuidePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
