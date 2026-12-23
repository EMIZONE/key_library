import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/match_result.dart';
import '../../domain/models/teeth_profile.dart';
import '../../l10n/app_strings.dart';
import '../../services/diagnostics.dart';
import '../../services/ml/teeth_profile_chart.dart';

/// A difference at or above this fraction of the largest tooth depth is
/// shaded in the comparison graphic. It is a display aid, not a match
/// threshold.
const double teethMismatchDisplayThreshold = 0.15;

const Color _queryColor = Color(0xFF1565C0);
const Color _referenceColor = Color(0xFFE65100);
const Color _mismatchColor = Color(0xFFC62828);

/// One display column of the teeth comparison graphic.
///
/// Both the blue scanned curve and the orange saved-reference curve are built
/// from these same samples so the drawing always follows the alignment that
/// produced the score.
class TeethOverlaySample {
  const TeethOverlaySample({
    required this.column,
    required this.queryTop,
    required this.queryBottom,
    required this.referenceTop,
    required this.referenceBottom,
  });

  final int column;
  final double queryTop;
  final double queryBottom;
  final double referenceTop;
  final double referenceBottom;
}

/// Builds aligned overlay samples for either display orientation.
List<TeethOverlaySample?> buildTeethOverlaySamples({
  required TeethProfile query,
  required TeethProfile reference,
  required TeethAlignment alignment,
  required bool alignScanToReference,
}) {
  final columns = query.columns;
  final samples = List<TeethOverlaySample?>.filled(columns, null);
  if (alignScanToReference && reference.columns == columns) {
    for (var j = 0; j < columns; j++) {
      final queryColumn = alignment.queryColumnForReferenceColumn(j, columns);
      if (queryColumn == null) continue;
      final scan = query.sampleAt(queryColumn);
      samples[j] = TeethOverlaySample(
        column: j,
        queryTop: alignment.flipped ? scan.bottom : scan.top,
        queryBottom: alignment.flipped ? scan.top : scan.bottom,
        referenceTop: reference.top[j],
        referenceBottom: reference.bottom[j],
      );
    }
    return samples;
  }
  for (var i = 0; i < columns; i++) {
    final referenceColumn = alignment.referenceColumnFor(i, columns);
    if (referenceColumn == null) continue;
    final depth = alignment.depthAt(reference, referenceColumn);
    if (depth == null) continue;
    samples[i] = TeethOverlaySample(
      column: i,
      queryTop: query.top[i],
      queryBottom: query.bottom[i],
      referenceTop: depth.top,
      referenceBottom: depth.bottom,
    );
  }
  return samples;
}

const double _overlayEndFade = 0.14;

double _smoothstep(double t) {
  final c = t.clamp(0.0, 1.0);
  return c * c * (3 - 2 * c);
}

List<double> _solveLinearSystem(List<List<double>> matrix, int size) {
  final m = <List<double>>[for (final row in matrix) List<double>.from(row)];
  for (var col = 0; col < size; col++) {
    var pivot = col;
    for (var r = col + 1; r < size; r++) {
      if (m[r][col].abs() > m[pivot][col].abs()) pivot = r;
    }
    if (m[pivot][col].abs() < 1e-12) {
      return List<double>.filled(size, 0.0);
    }
    final tmp = m[col];
    m[col] = m[pivot];
    m[pivot] = tmp;
    final d = m[col][col];
    for (var c = col; c <= size; c++) {
      m[col][c] /= d;
    }
    for (var r = 0; r < size; r++) {
      if (r == col) continue;
      final f = m[r][col];
      for (var c = col; c <= size; c++) {
        m[r][c] -= f * m[col][c];
      }
    }
  }
  return <double>[for (var i = 0; i < size; i++) m[i][size]];
}

double _lineResidualRms(
  List<double?> values,
  List<int> indices,
  double Function(int) xs,
) {
  final m = <List<double>>[
    <double>[0, 0, 0],
    <double>[0, 0, 0],
  ];
  for (final i in indices) {
    final y = values[i];
    if (y == null) continue;
    final x = xs(i);
    m[0][0] += 1;
    m[0][1] += x;
    m[0][2] += y;
    m[1][0] += x;
    m[1][1] += x * x;
    m[1][2] += x * y;
  }
  final c = _solveLinearSystem(m, 2);
  var sum = 0.0;
  var n = 0;
  for (final i in indices) {
    final y = values[i];
    if (y == null) continue;
    final r = y - (c[0] + c[1] * xs(i));
    sum += r * r;
    n++;
  }
  return n == 0 ? 0 : math.sqrt(sum / n);
}

List<double> _robustQuadraticFit(
  List<double?> values,
  List<int> indices,
  double Function(int) xs,
) {
  final points = <int>[
    for (final i in indices)
      if (values[i] != null) i,
  ];
  if (points.length < 6) return const <double>[0, 0, 0];
  var weights = List<double>.filled(points.length, 1.0);
  List<double> solve() {
    final m = List<List<double>>.generate(
      3,
      (_) => List<double>.filled(4, 0.0),
    );
    for (var k = 0; k < points.length; k++) {
      final i = points[k];
      final w = weights[k];
      final x = xs(i);
      final y = values[i]!;
      final row = <double>[1.0, x, x * x];
      for (var a = 0; a < 3; a++) {
        for (var b = 0; b < 3; b++) {
          m[a][b] += w * row[a] * row[b];
        }
        m[a][3] += w * row[a] * y;
      }
    }
    return _solveLinearSystem(m, 3);
  }

  var coef = solve();
  for (var iteration = 0; iteration < 3; iteration++) {
    final residuals = <double>[];
    for (final i in points) {
      final x = xs(i);
      residuals.add(values[i]! - (coef[0] + coef[1] * x + coef[2] * x * x));
    }
    final sortedAbs = residuals.map((r) => r.abs()).toList()..sort();
    final median = sortedAbs[sortedAbs.length ~/ 2];
    final sigma = 1.4826 * median;
    if (sigma < 1e-6) break;
    final delta = 1.5 * sigma;
    weights = <double>[
      for (final r in residuals) r.abs() <= delta ? 1.0 : delta / r.abs(),
    ];
    coef = solve();
  }
  return coef;
}

void _flattenSpinePair(
  List<double?> a,
  List<double?> b,
  List<int> valid,
  List<int> fitIndices,
  double Function(int) xs,
  double Function(int) endWeight,
) {
  final rmsA = _lineResidualRms(a, fitIndices, xs);
  final rmsB = _lineResidualRms(b, fitIndices, xs);
  final hi = math.max(rmsA, rmsB);
  final lo = math.min(rmsA, rmsB);
  if (hi < 0.004) return;
  if (hi - lo < 0.003) return;
  if (lo > 1e-6 && hi < lo * 1.8) return;
  final spine = rmsA <= rmsB ? a : b;
  final coef = _robustQuadraticFit(spine, fitIndices, xs);
  if (coef.every((c) => c.abs() < 1e-12)) return;
  for (final i in valid) {
    final cur = spine[i];
    if (cur == null) continue;
    final x = xs(i);
    spine[i] = cur - endWeight(i) * (coef[0] + coef[1] * x + coef[2] * x * x);
  }
}

/// Straightens only the flat spine edge of each drawn profile (degree-2
/// robust baseline fitted on the body, faded out towards tip and shoulder).
/// The toothed edge is left untouched, so its steps and ~45 degree walls stay
/// as crisp as the silhouette lines in the detection overlay. Display only:
/// matching keeps using the raw descriptor.
List<TeethOverlaySample?> flattenTeethOverlayBaseline(
  List<TeethOverlaySample?> samples,
) {
  final valid = <int>[
    for (var i = 0; i < samples.length; i++)
      if (samples[i] != null) i,
  ];
  if (valid.length < 12) return samples;
  final first = valid.first;
  final last = valid.last;
  final span = last - first;
  double xs(int i) => span <= 0 ? 0 : ((i - first) / span) * 2 - 1;
  final fitStart = first + (span * _overlayEndFade).round();
  final fitEnd = last - (span * _overlayEndFade).round();
  final fitIndices = valid
      .where((i) => i >= fitStart && i <= fitEnd)
      .toList(growable: false);
  final fitValid = fitIndices.length >= 12 ? fitIndices : valid;
  double endWeight(int i) {
    final f = span <= 0 ? 0.5 : (i - first) / span;
    if (f <= 0 || f >= 1) return 0;
    if (f < _overlayEndFade) return _smoothstep(f / _overlayEndFade);
    if (f > 1 - _overlayEndFade) {
      return _smoothstep((1 - f) / _overlayEndFade);
    }
    return 1.0;
  }

  final qTop = <double?>[for (final s in samples) s?.queryTop];
  final qBottom = <double?>[for (final s in samples) s?.queryBottom];
  final rTop = <double?>[for (final s in samples) s?.referenceTop];
  final rBottom = <double?>[for (final s in samples) s?.referenceBottom];
  _flattenSpinePair(qTop, qBottom, valid, fitValid, xs, endWeight);
  _flattenSpinePair(rTop, rBottom, valid, fitValid, xs, endWeight);

  final output = List<TeethOverlaySample?>.filled(samples.length, null);
  for (final i in valid) {
    final s = samples[i]!;
    output[i] = TeethOverlaySample(
      column: s.column,
      queryTop: qTop[i]!,
      queryBottom: qBottom[i]!,
      referenceTop: rTop[i]!,
      referenceBottom: rBottom[i]!,
    );
  }
  return output;
}

/// Renders the aligned scan/reference comparison as a lossless PNG at 2x.
Future<Uint8List> renderTeethComparisonChartPng({
  required TeethProfile query,
  required TeethProfile reference,
  required TeethAlignment alignment,
  bool alignScanToReference = true,
  int width = 1600,
  int height = 600,
}) async {
  final samples = buildTeethOverlaySamples(
    query: query,
    reference: reference,
    alignment: alignment,
    alignScanToReference: alignScanToReference,
  );
  final depthUnit = teethOverlayDepthUnit(samples);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final size = Size(width.toDouble(), height.toDouble());
  canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFF4F4F6));
  final geometry = TeethChartGeometry(
    columns: samples.length,
    depthUnit: depthUnit,
    size: size,
  );
  if (geometry.isUsable) {
    final scale = math.max(1.0, width / 800.0);
    final queryTop = <double?>[for (final s in samples) s?.queryTop];
    final queryBottom = <double?>[for (final s in samples) s?.queryBottom];
    final referenceTop = <double?>[for (final s in samples) s?.referenceTop];
    final refBottom = <double?>[for (final s in samples) s?.referenceBottom];
    canvas.drawLine(
      Offset(geometry.xAt(0), geometry.midY),
      Offset(geometry.xAt(samples.length - 1), geometry.midY),
      Paint()
        ..color = const Color(0x33000000)
        ..strokeWidth = 1.0 * scale,
    );
    canvas.drawPath(
      geometry.buildFillPath(queryTop, queryBottom),
      Paint()..color = _queryColor.withValues(alpha: 0.12),
    );
    canvas.drawPath(
      geometry.buildFillPath(referenceTop, refBottom),
      Paint()..color = _referenceColor.withValues(alpha: 0.10),
    );
    final queryPaint = Paint()
      ..color = _queryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * scale
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 10.0;
    canvas.drawPath(
      geometry.buildEdgePath(queryTop, bottom: false),
      queryPaint,
    );
    canvas.drawPath(
      geometry.buildEdgePath(queryBottom, bottom: true),
      queryPaint,
    );
    final referencePaint = Paint()
      ..color = _referenceColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6 * scale
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 10.0;
    canvas.drawPath(
      geometry.buildEdgePath(referenceTop, bottom: false),
      referencePaint,
    );
    canvas.drawPath(
      geometry.buildEdgePath(refBottom, bottom: true),
      referencePaint,
    );
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) throw StateError('PNG encoding failed.');
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// Robust vertical reference taken from the central 10-90 % of the profile
/// (tip and shoulder excluded), so end flares neither inflate nor shrink the
/// drawn teeth.
double teethOverlayDepthUnit(List<TeethOverlaySample?> samples) {
  final valid = <int>[
    for (var i = 0; i < samples.length; i++)
      if (samples[i] != null) i,
  ];
  if (valid.isEmpty) return 1.0;
  final first = valid.first;
  final last = valid.last;
  final span = last - first;
  final magnitudes = <double>[];
  void collect(bool interiorOnly) {
    for (final i in valid) {
      final f = span <= 0 ? 0.5 : (i - first) / span;
      if (interiorOnly && (f < 0.10 || f > 0.90)) continue;
      final s = samples[i]!;
      magnitudes
        ..add(s.queryTop.abs())
        ..add(s.queryBottom.abs())
        ..add(s.referenceTop.abs())
        ..add(s.referenceBottom.abs());
    }
  }

  collect(true);
  if (magnitudes.length < 8) {
    magnitudes.clear();
    collect(false);
  }
  if (magnitudes.isEmpty) return 1.0;
  magnitudes.sort();
  final percentile = magnitudes[((magnitudes.length - 1) * 0.95).floor()];
  final fallback = magnitudes.last;
  return percentile > 1e-12 ? percentile : (fallback > 1e-12 ? fallback : 1.0);
}

class _PreparedOverlay {
  const _PreparedOverlay(this.samples, this.depthUnit);

  final List<TeethOverlaySample?> samples;
  final double depthUnit;
}

_PreparedOverlay _prepareOverlay(List<TeethOverlaySample?> rawSamples) {
  // Draw the raw stored contour exactly as matching uses it: no smoothing and
  // no polynomial baseline flattening that could distort the displayed shape.
  return _PreparedOverlay(rawSamples, teethOverlayDepthUnit(rawSamples));
}

/// Overlays a scanned teeth profile with one aligned saved reference.
///
/// Both edges of both keys use the same vertical scale. The diagram is
/// intentionally taller than a scale drawing so tooth cuts are readable.
class TeethComparisonChart extends StatefulWidget {
  const TeethComparisonChart({
    super.key,
    required this.query,
    required this.reference,
    required this.alignment,
    this.height = 150,
    this.alignScanToReference = true,
  });

  final TeethProfile query;
  final TeethProfile reference;
  final TeethAlignment alignment;
  final double height;

  /// When true the saved reference is shown in its stored orientation and the
  /// scan is flipped/reversed/shifted onto it. False shows the original scan.
  final bool alignScanToReference;

  @override
  State<TeethComparisonChart> createState() => _TeethComparisonChartState();
}

class _TeethComparisonChartState extends State<TeethComparisonChart> {
  late _PreparedOverlay _prepared;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant TeethComparisonChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldA = oldWidget.alignment;
    final newA = widget.alignment;
    final changed =
        oldWidget.query != widget.query ||
        oldWidget.reference != widget.reference ||
        oldWidget.alignScanToReference != widget.alignScanToReference ||
        oldA.shift != newA.shift ||
        oldA.scale != newA.scale ||
        oldA.flipped != newA.flipped ||
        oldA.reversed != newA.reversed ||
        oldA.aligned != newA.aligned;
    if (changed) _prepare();
  }

  void _prepare() {
    final rawSamples = buildTeethOverlaySamples(
      query: widget.query,
      reference: widget.reference,
      alignment: widget.alignment,
      alignScanToReference: widget.alignScanToReference,
    );
    _prepared = _prepareOverlay(rawSamples);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final guideColor = theme.colorScheme.onSurfaceVariant.withValues(
      alpha: 0.22,
    );
    return Semantics(
      image: true,
      label: s.t(
        'Comparación del contorno de los dientes. Llave escaneada en azul sólido, referencia guardada en naranja discontinuo, mayores diferencias sombreadas en rojo.',
      ),
      child: SizedBox(
        key: const ValueKey<String>('teeth-comparison-chart'),
        height: widget.height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.45,
            ),
            child: CustomPaint(
              painter: _TeethComparisonPainter(
                samples: _prepared.samples,
                depthUnit: _prepared.depthUnit,
                guideColor: guideColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TeethComparisonPainter extends CustomPainter {
  _TeethComparisonPainter({
    required this.samples,
    required this.depthUnit,
    required this.guideColor,
  });

  final List<TeethOverlaySample?> samples;
  final double depthUnit;
  final Color guideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final displayColumns = samples.length;
    final geometry = TeethChartGeometry(
      columns: displayColumns,
      depthUnit: depthUnit,
      size: size,
    );
    if (!geometry.isUsable) return;

    final queryTop = <double?>[for (final s in samples) s?.queryTop];
    final queryBottom = <double?>[for (final s in samples) s?.queryBottom];
    final referenceTop = <double?>[for (final s in samples) s?.referenceTop];
    final referenceBottom = <double?>[
      for (final s in samples) s?.referenceBottom,
    ];

    canvas.drawLine(
      Offset(geometry.xAt(0), geometry.midY),
      Offset(geometry.xAt(displayColumns - 1), geometry.midY),
      Paint()
        ..color = guideColor
        ..strokeWidth = 1.0,
    );

    // Filled silhouettes at the same uniform scale as the stored contour.
    canvas.drawPath(
      geometry.buildFillPath(queryTop, queryBottom),
      Paint()
        ..color = _queryColor.withValues(alpha: 0.12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawPath(
      geometry.buildFillPath(referenceTop, referenceBottom),
      Paint()
        ..color = _referenceColor.withValues(alpha: 0.10)
        ..style = PaintingStyle.fill,
    );

    // Shade the largest differences between the aligned curves.
    final mismatchPaint = Paint()
      ..color = _mismatchColor.withValues(alpha: 0.20)
      ..style = PaintingStyle.fill;
    final mismatchThreshold = teethMismatchDisplayThreshold * depthUnit;
    void shadeDifference({
      required TeethOverlaySample a,
      required TeethOverlaySample b,
      required double queryA,
      required double queryB,
      required double referenceA,
      required double referenceB,
      required double Function(double) yAt,
    }) {
      if ((queryA - referenceA).abs() < mismatchThreshold &&
          (queryB - referenceB).abs() < mismatchThreshold) {
        return;
      }
      final xa = geometry.xAt(a.column);
      final xb = geometry.xAt(b.column);
      final band = Path()
        ..moveTo(xa, yAt(queryA))
        ..lineTo(xa, yAt(referenceA))
        ..lineTo(xb, yAt(referenceB))
        ..lineTo(xb, yAt(queryB))
        ..close();
      canvas.drawPath(band, mismatchPaint);
    }

    for (var i = 0; i < displayColumns - 1; i++) {
      final a = samples[i];
      final b = samples[i + 1];
      if (a == null || b == null) continue;
      shadeDifference(
        a: a,
        b: b,
        queryA: a.queryTop,
        queryB: b.queryTop,
        referenceA: a.referenceTop,
        referenceB: b.referenceTop,
        yAt: geometry.yTop,
      );
      shadeDifference(
        a: a,
        b: b,
        queryA: a.queryBottom,
        queryB: b.queryBottom,
        referenceA: a.referenceBottom,
        referenceB: b.referenceBottom,
        yAt: geometry.yBottom,
      );
    }

    final queryPaint = Paint()
      ..color = _queryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 10.0
      ..strokeCap = StrokeCap.butt;
    canvas.drawPath(
      geometry.buildEdgePath(queryTop, bottom: false),
      queryPaint,
    );
    canvas.drawPath(
      geometry.buildEdgePath(queryBottom, bottom: true),
      queryPaint,
    );

    final referencePaint = Paint()
      ..color = _referenceColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 10.0
      ..strokeCap = StrokeCap.butt;
    _drawDashed(
      canvas,
      geometry.buildEdgePath(referenceTop, bottom: false),
      referencePaint,
    );
    _drawDashed(
      canvas,
      geometry.buildEdgePath(referenceBottom, bottom: true),
      referencePaint,
    );
  }

  static void _drawDashed(Canvas canvas, Path path, Paint paint) {
    const dashLength = 7.0;
    const gapLength = 4.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = math.min(distance + dashLength, metric.length);
        canvas.drawPath(metric.extractPath(distance, end), paint);
        distance = end + gapLength;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _TeethComparisonPainter oldDelegate) {
    return !identical(oldDelegate.samples, samples) ||
        oldDelegate.depthUnit != depthUnit ||
        oldDelegate.guideColor != guideColor;
  }
}

/// Single-profile chart used by the reference photo library to show the exact
/// geometry produced for one saved reference descriptor.
class TeethProfileChart extends StatefulWidget {
  const TeethProfileChart({
    super.key,
    required this.profile,
    this.height = 260,
  });

  final TeethProfile profile;
  final double height;

  @override
  State<TeethProfileChart> createState() => _TeethProfileChartState();
}

class _TeethProfileChartState extends State<TeethProfileChart> {
  late _PreparedOverlay _prepared;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void didUpdateWidget(covariant TeethProfileChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profile != widget.profile) _prepare();
  }

  void _prepare() {
    final rawSamples = buildTeethOverlaySamples(
      query: widget.profile,
      reference: widget.profile,
      alignment: TeethAlignment.identity,
      alignScanToReference: true,
    );
    _prepared = _prepareOverlay(rawSamples);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      key: const ValueKey<String>('single-teeth-profile-chart'),
      height: widget.height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.45,
          ),
          child: CustomPaint(
            painter: _TeethProfilePainter(
              samples: _prepared.samples,
              depthUnit: _prepared.depthUnit,
              guideColor: theme.colorScheme.onSurfaceVariant.withValues(
                alpha: 0.22,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TeethProfilePainter extends CustomPainter {
  _TeethProfilePainter({
    required this.samples,
    required this.depthUnit,
    required this.guideColor,
  });

  final List<TeethOverlaySample?> samples;
  final double depthUnit;
  final Color guideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final displayColumns = samples.length;
    final geometry = TeethChartGeometry(
      columns: displayColumns,
      depthUnit: depthUnit,
      size: size,
    );
    if (!geometry.isUsable) return;
    final tops = <double?>[for (final s in samples) s?.queryTop];
    final bottoms = <double?>[for (final s in samples) s?.queryBottom];

    canvas.drawLine(
      Offset(geometry.xAt(0), geometry.midY),
      Offset(geometry.xAt(displayColumns - 1), geometry.midY),
      Paint()
        ..color = guideColor
        ..strokeWidth = 1.0,
    );

    canvas.drawPath(
      geometry.buildFillPath(tops, bottoms),
      Paint()
        ..color = _queryColor.withValues(alpha: 0.14)
        ..style = PaintingStyle.fill,
    );

    final linePaint = Paint()
      ..color = _queryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.miter
      ..strokeMiterLimit = 10.0
      ..strokeCap = StrokeCap.butt;
    canvas.drawPath(geometry.buildEdgePath(tops, bottom: false), linePaint);
    canvas.drawPath(geometry.buildEdgePath(bottoms, bottom: true), linePaint);
  }

  @override
  bool shouldRepaint(covariant _TeethProfilePainter oldDelegate) {
    return !identical(oldDelegate.samples, samples) ||
        oldDelegate.depthUnit != depthUnit ||
        oldDelegate.guideColor != guideColor;
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.label, required this.marker});

  final String label;
  final Widget marker;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        marker,
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

class _LineMarker extends StatelessWidget {
  const _LineMarker({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(22, 10),
      painter: _LineMarkerPainter(color: color, dashed: dashed),
    );
  }
}

class _LineMarkerPainter extends CustomPainter {
  const _LineMarkerPainter({required this.color, required this.dashed});

  final Color color;
  final bool dashed;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    final y = size.height / 2.0;
    if (!dashed) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
      return;
    }
    for (var x = 0.0; x < size.width; x += 7.0) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 4.0, size.width), y),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LineMarkerPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.dashed != dashed;
  }
}

class _BandMarker extends StatelessWidget {
  const _BandMarker();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 16,
      height: 10,
      decoration: BoxDecoration(
        color: _mismatchColor.withValues(alpha: 0.20),
        border: Border.all(color: _mismatchColor.withValues(alpha: 0.55)),
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }
}

class TeethComparisonLegend extends StatelessWidget {
  const TeethComparisonLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: <Widget>[
        _LegendItem(
          label: s.t('Llave escaneada'),
          marker: const _LineMarker(color: _queryColor, dashed: false),
        ),
        _LegendItem(
          label: s.t('Referencia guardada'),
          marker: const _LineMarker(color: _referenceColor, dashed: true),
        ),
        _LegendItem(
          label: s.t('Mayores diferencias'),
          marker: const _BandMarker(),
        ),
      ],
    );
  }
}

/// Selectable reference list, chart, legend, and alignment explanation.
class TeethComparisonDetails extends StatefulWidget {
  const TeethComparisonDetails({
    super.key,
    required this.query,
    required this.evidence,
    this.chartHeight = 150,
    this.zoomable = false,
    this.onExpand,
  });

  final TeethProfile query;
  final MatchEvidence evidence;
  final double chartHeight;
  final bool zoomable;
  final VoidCallback? onExpand;

  @override
  State<TeethComparisonDetails> createState() => _TeethComparisonDetailsState();
}

class _TeethComparisonDetailsState extends State<TeethComparisonDetails> {
  late List<ReferenceEvidence> _available;
  late int _selected;
  bool _showOriginalScan = false;
  String? _lastOverlayLogKey;

  @override
  void initState() {
    super.initState();
    _resetSelection();
  }

  @override
  void didUpdateWidget(covariant TeethComparisonDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.evidence != widget.evidence ||
        oldWidget.query != widget.query) {
      _resetSelection();
    }
  }

  Future<void> _saveComparisonImage(ReferenceEvidence selected) async {
    final s = AppStrings.of(context);
    try {
      final bytes = await renderTeethComparisonChartPng(
        query: widget.query,
        reference: selected.profile!,
        alignment: selected.alignment,
        alignScanToReference: !_showOriginalScan,
      );
      final now = DateTime.now();
      final name = 'perfil_comparacion_${now.millisecondsSinceEpoch}.png';
      await FilePicker.saveFile(
        dialogTitle: s.t('Guardar imagen de la gráfica'),
        fileName: name,
        mimeType: 'image/png',
        bytes: bytes,
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('No se pudo guardar la imagen.'))),
      );
    }
  }

  void _resetSelection() {
    _available = widget.evidence.references
        .where(
          (reference) =>
              reference.profile != null &&
              reference.alignment.aligned &&
              reference.profile!.columns == widget.query.columns,
        )
        .toList(growable: false);
    _selected = 0;
    if (_available.isEmpty) return;
    var bestSimilarity = double.negativeInfinity;
    for (var i = 0; i < _available.length; i++) {
      if (_available[i].similarity > bestSimilarity) {
        bestSimilarity = _available[i].similarity;
        _selected = i;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    if (_available.isEmpty) {
      return Text(
        s.t('No hay un perfil de referencia guardado para dibujar esta llave.'),
        style: theme.textTheme.bodySmall,
      );
    }
    final selected = _available[_selected];
    final overlayLogKey =
        '${selected.index}|${selected.similarity.toStringAsFixed(4)}|'
        '${selected.alignment.shift}|${selected.alignment.scale}|'
        '${selected.alignment.flipped}|${selected.alignment.reversed}|'
        '$_showOriginalScan';
    if (kKeyDiagnostics && overlayLogKey != _lastOverlayLogKey) {
      _lastOverlayLogKey = overlayLogKey;
      debugPrint(
        '[KeyOverlay] ref=${selected.index + 1} '
        'similarity=${selected.similarity.toStringAsFixed(4)} '
        'shift=${selected.alignment.shift} '
        'scale=${selected.alignment.scale.toStringAsFixed(3)} '
        'flipped=${selected.alignment.flipped} '
        'reversed=${selected.alignment.reversed} '
        'alignScanToReference=${!_showOriginalScan} '
        'displaySmoothed=false',
      );
    }
    final labels = selected.alignment.labels;
    final alignmentText = selected.alignment.aligned
        ? labels.isEmpty
              ? s.t(
                  'La orientación del escaneo coincide con la referencia guardada',
                )
              : s.tf(
                  'Escaneo ajustado a la referencia guardada: {labels}',
                  <String, Object?>{'labels': labels.join(' · ')},
                )
        : s.t('Comparación coseno simple (descriptor antiguo)');
    final percent = (selected.similarity.clamp(0.0, 1.0) * 100).round();
    final chart = TeethComparisonChart(
      query: widget.query,
      reference: selected.profile!,
      alignment: selected.alignment,
      height: widget.chartHeight,
      alignScanToReference: !_showOriginalScan,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_available.length > 1) ...<Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (var i = 0; i < _available.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      key: ValueKey<String>(
                        'teeth-reference-${_available[i].index}',
                      ),
                      label: Text(
                        s.tf('Ref {count} · {percent}%', <String, Object?>{
                          'count': _available[i].index + 1,
                          'percent':
                              (_available[i].similarity.clamp(0.0, 1.0) * 100)
                                  .round(),
                        }),
                      ),
                      selected: i == _selected,
                      onSelected: (_) => setState(() => _selected = i),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (widget.zoomable)
          InteractiveViewer(
            minScale: 1.0,
            maxScale: 5.0,
            boundaryMargin: const EdgeInsets.all(24),
            child: chart,
          )
        else
          chart,
        const SizedBox(height: 8),
        Text(
          s.tf(
            'Referencia más cercana: Ref {count} · {percent}%',
            <String, Object?>{'count': selected.index + 1, 'percent': percent},
          ),
          key: const ValueKey<String>('teeth-closest-reference'),
          style: theme.textTheme.labelMedium,
        ),
        const SizedBox(height: 2),
        Text(
          alignmentText,
          key: const ValueKey<String>('teeth-alignment-summary'),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey<String>('teeth-orientation-toggle'),
            onPressed: () =>
                setState(() => _showOriginalScan = !_showOriginalScan),
            icon: Icon(
              _showOriginalScan ? Icons.compare : Icons.flip,
              size: 18,
            ),
            label: Text(
              s.t(
                _showOriginalScan
                    ? 'Alinear escaneo con la referencia guardada'
                    : 'Ver escaneo en su orientación original',
              ),
            ),
          ),
        ),
        const SizedBox(height: 2),
        const TeethComparisonLegend(),
        const SizedBox(height: 6),
        Text(
          s.t(
            'Contorno completo sin suavizar · Proporciones reales · Solo geometría, no es una foto',
          ),
          key: const ValueKey<String>('teeth-comparison-note'),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Wrap(
          spacing: 4,
          children: <Widget>[
            TextButton.icon(
              key: const ValueKey<String>('save-teeth-comparison-image'),
              onPressed: () => _saveComparisonImage(selected),
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(s.t('Guardar imagen')),
            ),
            if (widget.onExpand != null)
              TextButton.icon(
                key: const ValueKey<String>('enlarge-teeth-comparison'),
                onPressed: widget.onExpand,
                icon: const Icon(Icons.zoom_in, size: 18),
                label: Text(s.t('Ampliar')),
              ),
          ],
        ),
      ],
    );
  }
}

/// Opens a larger, zoomable view of the same aligned profiles.
Future<void> showTeethComparisonDialog(
  BuildContext context, {
  required TeethProfile query,
  required MatchEvidence evidence,
  required String title,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext dialogContext) {
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(dialogContext).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: AppStrings.of(dialogContext).t('Cerrar'),
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TeethComparisonDetails(
                    query: query,
                    evidence: evidence,
                    chartHeight: 280,
                    zoomable: true,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  AppStrings.of(
                    dialogContext,
                  ).t('Pellizca para acercar y arrastra para mover.'),
                  style: Theme.of(dialogContext).textTheme.labelSmall?.copyWith(
                    color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
