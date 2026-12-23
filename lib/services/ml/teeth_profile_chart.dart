import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../../domain/models/teeth_profile.dart';

const ui.Color teethChartQueryColor = ui.Color(0xFF1565C0);
const ui.Color teethChartReferenceColor = ui.Color(0xFFE65100);
const ui.Color teethChartMismatchColor = ui.Color(0xFFC62828);

/// Shared, display-faithful geometry for the teeth profile charts.
///
/// Both the in-app CustomPainters and the PNG renderer use this layout so the
/// saved image always matches what the user sees. Curves are drawn straight
/// from the stored descriptor without smoothing or polynomial flattening, and
/// the vertical scale is proportional to the horizontal blade length instead
/// of being exaggerated.
class TeethChartGeometry {
  TeethChartGeometry({
    required this.columns,
    required this.depthUnit,
    required this.size,
  }) {
    _plot = ui.Rect.fromLTRB(10, 12, size.width - 10, size.height - 12);
    final width = math.max(0.0, _plot.width);
    final height = math.max(0.0, _plot.height);
    // Realistic blade proportions: thickness about 8 % of blade length,
    // capped so it always fits inside the chart height.
    _bodyHalf = math.min(width * 0.04, height * 0.20);
    // Tooth depth uses the same uniform scale as the blade thickness; no
    // extra vertical exaggeration.
    _depthAmplitude = _bodyHalf * 0.85;
    _maxRepresented = _depthAmplitude <= 1e-9 || depthUnit <= 1e-12
        ? 0.0
        : depthUnit * (_bodyHalf / _depthAmplitude);
  }

  final int columns;
  final double depthUnit;
  final ui.Size size;
  late final ui.Rect _plot;
  late final double _bodyHalf;
  late final double _depthAmplitude;
  late final double _maxRepresented;

  double get midY => _plot.top + _plot.height / 2.0;

  double get bodyHalf => _bodyHalf;

  double get depthAmplitude => _depthAmplitude;

  bool get isUsable => columns >= 2 && _plot.width > 0 && _plot.height > 0;

  double xAt(int column) =>
      _plot.left + (column / math.max(1, columns - 1)) * _plot.width;

  double _clampDepth(double depth) {
    if (_maxRepresented <= 0) return 0;
    return depth.clamp(-_maxRepresented, _maxRepresented).toDouble();
  }

  double yTop(double depth) {
    final unit = depthUnit <= 1e-12 ? 1.0 : depthUnit;
    return midY - _bodyHalf + (_clampDepth(depth) / unit) * _depthAmplitude;
  }

  double yBottom(double depth) {
    final unit = depthUnit <= 1e-12 ? 1.0 : depthUnit;
    return midY + _bodyHalf - (_clampDepth(depth) / unit) * _depthAmplitude;
  }

  ui.Path buildEdgePath(List<double?> values, {required bool bottom}) {
    final path = ui.Path();
    var hasPrevious = false;
    for (var i = 0; i < columns && i < values.length; i++) {
      final value = values[i];
      if (value == null) {
        hasPrevious = false;
        continue;
      }
      final x = xAt(i);
      final y = bottom ? yBottom(value) : yTop(value);
      if (hasPrevious) {
        path.lineTo(x, y);
      } else {
        path.moveTo(x, y);
        hasPrevious = true;
      }
    }
    return path;
  }

  /// Filled silhouette between the upper and lower edges, split into
  /// contiguous runs when there are alignment gaps (null samples).
  ui.Path buildFillPath(List<double?> tops, List<double?> bottoms) {
    final path = ui.Path();
    var start = -1;
    void flush(int endExclusive) {
      if (start < 0 || endExclusive - start < 2) {
        start = -1;
        return;
      }
      final topPoints = <ui.Offset>[];
      final bottomPoints = <ui.Offset>[];
      for (var i = start; i < endExclusive; i++) {
        final top = tops[i];
        final bottom = bottoms[i];
        if (top == null || bottom == null) continue;
        final x = xAt(i);
        topPoints.add(ui.Offset(x, yTop(top)));
        bottomPoints.add(ui.Offset(x, yBottom(bottom)));
      }
      if (topPoints.length >= 2 && topPoints.length == bottomPoints.length) {
        path.moveTo(topPoints.first.dx, topPoints.first.dy);
        for (var i = 1; i < topPoints.length; i++) {
          path.lineTo(topPoints[i].dx, topPoints[i].dy);
        }
        for (var i = bottomPoints.length - 1; i >= 0; i--) {
          path.lineTo(bottomPoints[i].dx, bottomPoints[i].dy);
        }
        path.close();
      }
      start = -1;
    }

    for (var i = 0; i < columns && i < tops.length && i < bottoms.length; i++) {
      final valid = tops[i] != null && bottoms[i] != null;
      if (valid && start < 0) start = i;
      if (!valid && start >= 0) flush(i);
    }
    if (start >= 0) flush(columns);
    return path;
  }
}

/// Robust vertical reference taken from the central 10-90 % of the profile
/// (tip and shoulder excluded), so end flares neither inflate nor shrink the
/// drawn teeth.
double teethOverlayDepthUnitFromEdges(List<double> top, List<double> bottom) {
  if (top.isEmpty) return 1.0;
  final span = math.max(1, top.length - 1);
  final magnitudes = <double>[];
  for (var i = 0; i < top.length; i++) {
    final f = i / span;
    if (f < 0.10 || f > 0.90) continue;
    magnitudes
      ..add(top[i].abs())
      ..add(bottom[i].abs());
  }
  if (magnitudes.length < 8) {
    for (var i = 0; i < top.length; i++) {
      magnitudes
        ..add(top[i].abs())
        ..add(bottom[i].abs());
    }
  }
  if (magnitudes.isEmpty) return 1.0;
  magnitudes.sort();
  final percentile = magnitudes[((magnitudes.length - 1) * 0.95).floor()];
  final fallback = magnitudes.last;
  return percentile > 1e-12 ? percentile : (fallback > 1e-12 ? fallback : 1.0);
}

/// Renders a single teeth profile as a lossless PNG at [width] x [height]
/// (2x by default), using the same geometry and colors as the in-app chart.
Future<Uint8List> renderTeethProfileChartPng(
  TeethProfile profile, {
  int width = 1600,
  int height = 600,
  ui.Color background = const ui.Color(0xFFF4F4F6),
  ui.Color guideColor = const ui.Color(0x33000000),
}) async {
  // Pure-Dart rendering with the image package keeps this usable from
  // isolates, backups and widget tests without requiring a Flutter engine
  // frame for toImage().
  final canvas = img.Image(width: width, height: height);
  int channel(ui.Color c, int shift) => (c.toARGB32() >> shift) & 0xFF;
  img.fill(
    canvas,
    color: img.ColorRgb8(
      channel(background, 16),
      channel(background, 8),
      channel(background, 0),
    ),
  );
  final depthUnit = teethOverlayDepthUnitFromEdges(profile.top, profile.bottom);
  final geometry = TeethChartGeometry(
    columns: profile.columns,
    depthUnit: depthUnit,
    size: ui.Size(width.toDouble(), height.toDouble()),
  );
  if (geometry.isUsable) {
    final guideRgb = <int>[
      channel(guideColor, 16),
      channel(guideColor, 8),
      channel(guideColor, 0),
    ];
    final lineRgb = <int>[
      channel(teethChartQueryColor, 16),
      channel(teethChartQueryColor, 8),
      channel(teethChartQueryColor, 0),
    ];
    final fillRgb = <int>[
      ((lineRgb[0] * 0.14) + (channel(background, 16) * 0.86)).round(),
      ((lineRgb[1] * 0.14) + (channel(background, 8) * 0.86)).round(),
      ((lineRgb[2] * 0.14) + (channel(background, 0) * 0.86)).round(),
    ];
    final mid = geometry.midY.round().clamp(0, height - 1);
    final scale = math.max(1.0, width / 800.0);
    for (var x = 10; x < width - 10; x++) {
      for (
        var dy = -((scale * 0.5).round());
        dy <= (scale * 0.5).round();
        dy++
      ) {
        final y = (mid + dy).clamp(0, height - 1);
        canvas.setPixelRgb(x, y, guideRgb[0], guideRgb[1], guideRgb[2]);
      }
    }
    final columns = profile.columns;
    int? lastTop;
    int? lastBottom;
    for (var x = 10; x < width - 10; x++) {
      final position =
          ((x - geometry.xAt(0)) /
              math.max(1e-9, geometry.xAt(columns - 1) - geometry.xAt(0))) *
          (columns - 1);
      final clamped = position.clamp(0.0, (columns - 1).toDouble());
      final i0 = clamped.floor().clamp(0, columns - 1);
      final i1 = math.min(i0 + 1, columns - 1);
      final t = clamped - i0;
      final top = profile.top[i0] + (profile.top[i1] - profile.top[i0]) * t;
      final bottom =
          profile.bottom[i0] + (profile.bottom[i1] - profile.bottom[i0]) * t;
      final yTop = geometry.yTop(top).round().clamp(0, height - 1);
      final yBottom = geometry.yBottom(bottom).round().clamp(0, height - 1);
      final from = math.min(yTop, yBottom);
      final to = math.max(yTop, yBottom);
      for (var y = from; y <= to; y++) {
        canvas.setPixelRgb(x, y, fillRgb[0], fillRgb[1], fillRgb[2]);
      }
      if (lastTop != null && lastBottom != null) {
        img.drawLine(
          canvas,
          x1: x - 1,
          y1: lastTop,
          x2: x,
          y2: yTop,
          color: img.ColorRgb8(lineRgb[0], lineRgb[1], lineRgb[2]),
          thickness: scale.round(),
        );
        img.drawLine(
          canvas,
          x1: x - 1,
          y1: lastBottom,
          x2: x,
          y2: yBottom,
          color: img.ColorRgb8(lineRgb[0], lineRgb[1], lineRgb[2]),
          thickness: scale.round(),
        );
      }
      lastTop = yTop;
      lastBottom = yBottom;
    }
  }
  return Uint8List.fromList(img.encodePng(canvas, level: 6));
}
