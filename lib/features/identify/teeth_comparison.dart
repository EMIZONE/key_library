import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/models/match_result.dart';
import '../../domain/models/teeth_profile.dart';
import '../../l10n/app_strings.dart';
import '../../services/diagnostics.dart';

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

/// Display-only light smoothing. Matching continues to use the raw profile;
/// this just removes pixel-level edge jitter from the drawn curves.
List<TeethOverlaySample?> smoothTeethOverlaySamples(
  List<TeethOverlaySample?> samples, {
  int radius = 2,
}) {
  if (radius <= 0) return samples;
  final output = List<TeethOverlaySample?>.filled(samples.length, null);
  var start = 0;
  while (start < samples.length) {
    if (samples[start] == null) {
      start++;
      continue;
    }
    var end = start;
    while (end + 1 < samples.length && samples[end + 1] != null) {
      end++;
    }
    for (var i = start; i <= end; i++) {
      var weightSum = 0.0;
      var queryTop = 0.0;
      var queryBottom = 0.0;
      var referenceTop = 0.0;
      var referenceBottom = 0.0;
      for (var offset = -radius; offset <= radius; offset++) {
        final index = (i + offset).clamp(start, end);
        final weight = (radius + 1 - offset.abs()).toDouble();
        final sample = samples[index]!;
        weightSum += weight;
        queryTop += sample.queryTop * weight;
        queryBottom += sample.queryBottom * weight;
        referenceTop += sample.referenceTop * weight;
        referenceBottom += sample.referenceBottom * weight;
      }
      final original = samples[i]!;
      output[i] = TeethOverlaySample(
        column: original.column,
        queryTop: queryTop / weightSum,
        queryBottom: queryBottom / weightSum,
        referenceTop: referenceTop / weightSum,
        referenceBottom: referenceBottom / weightSum,
      );
    }
    start = end + 1;
  }
  return output;
}

/// Removes the slow quadratic drift (perspective/curvature residual) from
/// each drawn edge curve. Display only: matching keeps using the raw
/// descriptor, but the diagram then shows parallel blade edges with the tooth
/// deviations instead of a wedge that seems to grow towards one end.
List<TeethOverlaySample?> flattenTeethOverlayBaseline(
  List<TeethOverlaySample?> samples,
) {
  final valid = <int>[
    for (var i = 0; i < samples.length; i++)
      if (samples[i] != null) i,
  ];
  if (valid.length < 12) return samples;
  // Fit the slow baseline only on the blade body (excluding the tip and the
  // shoulder ends), then extrapolate it so those real end shapes stay
  // visible instead of being absorbed into the baseline.
  final first = valid.first;
  final last = valid.last;
  final span = last - first;
  final fitStart = first + (span * 0.14).round();
  final fitEnd = last - (span * 0.14).round();
  final fitIndices = valid
      .where((i) => i >= fitStart && i <= fitEnd)
      .toList(growable: false);
  final fitValid = fitIndices.length >= 12 ? fitIndices : valid;
  const degree = 4;
  const terms = degree + 1;
  final half = (samples.length - 1) / 2.0;
  double xs(int i) => half == 0 ? 0 : (i - half) / half;
  List<double> fitPolynomial(double Function(int) valueAt) {
    final m = List<List<double>>.generate(
      terms,
      (_) => List<double>.filled(terms + 1, 0.0),
    );
    final powers = List<double>.filled(2 * degree + 1, 0.0);
    for (final i in fitValid) {
      final x = xs(i);
      final y = valueAt(i);
      var xp = 1.0;
      for (var p = 0; p <= 2 * degree; p++) {
        powers[p] = xp;
        xp *= x;
      }
      xp = 1.0;
      for (var a = 0; a < terms; a++) {
        for (var b = 0; b < terms; b++) {
          m[a][b] += powers[a + b];
        }
        m[a][terms] += xp * y;
        xp *= x;
      }
    }
    // Gaussian elimination with partial pivoting on the augmented system.
    for (var col = 0; col < terms; col++) {
      var pivot = col;
      for (var r = col + 1; r < terms; r++) {
        if (m[r][col].abs() > m[pivot][col].abs()) pivot = r;
      }
      if (m[pivot][col].abs() < 1e-12) {
        return List<double>.filled(terms, 0.0);
      }
      final tmp = m[col];
      m[col] = m[pivot];
      m[pivot] = tmp;
      final d = m[col][col];
      for (var c = col; c <= terms; c++) {
        m[col][c] /= d;
      }
      for (var r = 0; r < terms; r++) {
        if (r == col) continue;
        final f = m[r][col];
        for (var c = col; c <= terms; c++) {
          m[r][c] -= f * m[col][c];
        }
      }
    }
    return <double>[for (var a = 0; a < terms; a++) m[a][terms]];
  }

  final queryTopVals = <int, double>{
    for (final i in valid) i: samples[i]!.queryTop,
  };
  final queryBottomVals = <int, double>{
    for (final i in valid) i: samples[i]!.queryBottom,
  };
  final referenceTopVals = <int, double>{
    for (final i in valid) i: samples[i]!.referenceTop,
  };
  final referenceBottomVals = <int, double>{
    for (final i in valid) i: samples[i]!.referenceBottom,
  };
  final qTopFit = fitPolynomial((i) => queryTopVals[i]!);
  final qBottomFit = fitPolynomial((i) => queryBottomVals[i]!);
  final rTopFit = fitPolynomial((i) => referenceTopVals[i]!);
  final rBottomFit = fitPolynomial((i) => referenceBottomVals[i]!);
  double evalFit(List<double> c, int i) {
    final x = xs(i);
    var result = 0.0;
    var xp = 1.0;
    for (final coef in c) {
      result += coef * xp;
      xp *= x;
    }
    return result;
  }

  // Fade the baseline correction out towards both ends (tip and shoulder) so
  // their real silhouette (the converging tip in particular) is preserved.
  double endWeight(int i) {
    final f = span <= 0 ? 0.5 : (i - first) / span;
    const fade = 0.14;
    if (f <= 0 || f >= 1) return 0;
    if (f < fade) {
      final t = f / fade;
      return t * t * (3 - 2 * t);
    }
    if (f > 1 - fade) {
      final t = (1 - f) / fade;
      return t * t * (3 - 2 * t);
    }
    return 1.0;
  }

  final output = List<TeethOverlaySample?>.filled(samples.length, null);
  for (final i in valid) {
    final s = samples[i]!;
    final w = endWeight(i);
    output[i] = TeethOverlaySample(
      column: s.column,
      queryTop: s.queryTop - w * evalFit(qTopFit, i),
      queryBottom: s.queryBottom - w * evalFit(qBottomFit, i),
      referenceTop: s.referenceTop - w * evalFit(rTopFit, i),
      referenceBottom: s.referenceBottom - w * evalFit(rBottomFit, i),
    );
  }
  return output;
}

/// Overlays a scanned teeth profile with one aligned saved reference.
///
/// Both edges of both keys use the same vertical scale. The diagram is
/// intentionally taller than a scale drawing so tooth cuts are readable.
class TeethComparisonChart extends StatelessWidget {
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
        height: height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: ColoredBox(
            color: theme.colorScheme.surfaceContainerHighest.withValues(
              alpha: 0.45,
            ),
            child: CustomPaint(
              painter: _TeethComparisonPainter(
                query: query,
                reference: reference,
                alignment: alignment,
                guideColor: guideColor,
                alignScanToReference: alignScanToReference,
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
    required this.query,
    required this.reference,
    required this.alignment,
    required this.guideColor,
    required this.alignScanToReference,
  });

  final TeethProfile query;
  final TeethProfile reference;
  final TeethAlignment alignment;
  final Color guideColor;
  final bool alignScanToReference;

  @override
  void paint(Canvas canvas, Size size) {
    const padding = EdgeInsets.fromLTRB(10, 12, 10, 12);
    final columns = query.columns;
    final plotWidth = size.width - padding.horizontal;
    final plotHeight = size.height - padding.vertical;
    if (columns < 2 || plotWidth <= 0 || plotHeight <= 0) return;
    final left = padding.left;
    final top = padding.top;
    final midY = top + plotHeight / 2.0;

    // Both curves come from the same aligned sample list. Smoothing is for
    // display only; the matcher still scores the raw descriptor.
    final rawSamples = buildTeethOverlaySamples(
      query: query,
      reference: reference,
      alignment: alignment,
      alignScanToReference: alignScanToReference,
    );
    // Draw the sharp edge crossings directly (no display smoothing): the
    // tooth notches keep their crisp ~45 degree corners like the silhouette
    // lines in the detection overlay.
    final samples = flattenTeethOverlayBaseline(rawSamples);
    final displayColumns = samples.length;
    if (displayColumns < 2) return;
    final magnitudes = <double>[];
    for (final sample in samples) {
      if (sample == null) continue;
      magnitudes
        ..add(sample.queryTop.abs())
        ..add(sample.queryBottom.abs())
        ..add(sample.referenceTop.abs())
        ..add(sample.referenceBottom.abs());
    }
    double depthUnit = 1.0;
    if (magnitudes.isNotEmpty) {
      magnitudes.sort();
      final percentile = magnitudes[((magnitudes.length - 1) * 0.95).floor()];
      final fallback = magnitudes.last;
      depthUnit = percentile > 1e-12
          ? percentile
          : (fallback > 1e-12 ? fallback : 1.0);
    }
    // A stylized blade body with inward depth. The scale is shared by every
    // curve in this chart; physical blade thickness is not stored.
    final bodyHalf = plotHeight * 0.22;
    final depthAmplitude = plotHeight * 0.075;
    final maxRepresented = depthUnit * 4.0;

    double xAt(int column) =>
        left + (column / (displayColumns - 1)) * plotWidth;
    double clampDepth(double depth) =>
        depth.clamp(-maxRepresented, maxRepresented).toDouble();
    double yTop(double depth) =>
        midY - bodyHalf + (clampDepth(depth) / depthUnit) * depthAmplitude;
    double yBottom(double depth) =>
        midY + bodyHalf - (clampDepth(depth) / depthUnit) * depthAmplitude;

    final centerGuide = Paint()
      ..color = guideColor
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(left, midY),
      Offset(left + plotWidth, midY),
      centerGuide,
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
      final xa = xAt(a.column);
      final xb = xAt(b.column);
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
        yAt: yTop,
      );
      shadeDifference(
        a: a,
        b: b,
        queryA: a.queryBottom,
        queryB: b.queryBottom,
        referenceA: a.referenceBottom,
        referenceB: b.referenceBottom,
        yAt: yBottom,
      );
    }

    Path edgePath(
      double Function(TeethOverlaySample) value,
      double Function(double) yAt,
    ) {
      final path = Path();
      var hasPrevious = false;
      for (final sample in samples) {
        if (sample == null) {
          hasPrevious = false;
          continue;
        }
        final x = xAt(sample.column);
        final y = yAt(value(sample));
        if (hasPrevious) {
          path.lineTo(x, y);
        } else {
          path.moveTo(x, y);
          hasPrevious = true;
        }
      }
      return path;
    }

    final queryPaint = Paint()
      ..color = _queryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt;
    canvas.drawPath(edgePath((sample) => sample.queryTop, yTop), queryPaint);
    canvas.drawPath(
      edgePath((sample) => sample.queryBottom, yBottom),
      queryPaint,
    );

    final referencePaint = Paint()
      ..color = _referenceColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt;
    _drawDashed(
      canvas,
      edgePath((sample) => sample.referenceTop, yTop),
      referencePaint,
    );
    _drawDashed(
      canvas,
      edgePath((sample) => sample.referenceBottom, yBottom),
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
    return oldDelegate.query != query ||
        oldDelegate.reference != reference ||
        oldDelegate.guideColor != guideColor ||
        oldDelegate.alignScanToReference != alignScanToReference ||
        oldDelegate.alignment.shift != alignment.shift ||
        oldDelegate.alignment.scale != alignment.scale ||
        oldDelegate.alignment.flipped != alignment.flipped ||
        oldDelegate.alignment.reversed != alignment.reversed ||
        oldDelegate.alignment.aligned != alignment.aligned;
  }
}

/// Single-profile chart used by the reference photo library to show the exact
/// geometry produced for one saved reference descriptor.
class TeethProfileChart extends StatelessWidget {
  const TeethProfileChart({
    super.key,
    required this.profile,
    this.height = 260,
  });

  final TeethProfile profile;
  final double height;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      key: const ValueKey<String>('single-teeth-profile-chart'),
      height: height,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: ColoredBox(
          color: theme.colorScheme.surfaceContainerHighest.withValues(
            alpha: 0.45,
          ),
          child: CustomPaint(
            painter: _TeethProfilePainter(
              profile: profile,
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
  _TeethProfilePainter({required this.profile, required this.guideColor});

  final TeethProfile profile;
  final Color guideColor;

  @override
  void paint(Canvas canvas, Size size) {
    const padding = EdgeInsets.fromLTRB(10, 12, 10, 12);
    final columns = profile.columns;
    final plotWidth = size.width - padding.horizontal;
    final plotHeight = size.height - padding.vertical;
    if (columns < 2 || plotWidth <= 0 || plotHeight <= 0) return;
    final left = padding.left;
    final top = padding.top;
    final midY = top + plotHeight / 2.0;
    final rawSamples = buildTeethOverlaySamples(
      query: profile,
      reference: profile,
      alignment: TeethAlignment.identity,
      alignScanToReference: true,
    );
    // Draw the sharp edge crossings directly (no display smoothing): the
    // tooth notches keep their crisp ~45 degree corners like the silhouette
    // lines in the detection overlay.
    final samples = flattenTeethOverlayBaseline(rawSamples);
    final flatRaw = samples;
    final displayColumns = samples.length;
    if (displayColumns < 2) return;
    final magnitudes = <double>[];
    for (final sample in samples) {
      if (sample == null) continue;
      magnitudes
        ..add(sample.queryTop.abs())
        ..add(sample.queryBottom.abs());
    }
    double depthUnit = 1.0;
    if (magnitudes.isNotEmpty) {
      magnitudes.sort();
      final percentile = magnitudes[((magnitudes.length - 1) * 0.95).floor()];
      depthUnit = percentile > 1e-12 ? percentile : 1.0;
    }
    final bodyHalf = plotHeight * 0.22;
    final depthAmplitude = plotHeight * 0.075;
    final maxRepresented = depthUnit * 4.0;
    double xAt(int column) =>
        left + (column / (displayColumns - 1)) * plotWidth;
    double clampDepth(double depth) =>
        depth.clamp(-maxRepresented, maxRepresented).toDouble();
    double yTop(double depth) =>
        midY - bodyHalf + (clampDepth(depth) / depthUnit) * depthAmplitude;
    double yBottom(double depth) =>
        midY + bodyHalf - (clampDepth(depth) / depthUnit) * depthAmplitude;

    canvas.drawLine(
      Offset(left, midY),
      Offset(left + plotWidth, midY),
      Paint()
        ..color = guideColor
        ..strokeWidth = 1.0,
    );

    Path buildPath(
      List<TeethOverlaySample?> source,
      double Function(TeethOverlaySample) value,
      double Function(double) yAt,
    ) {
      final path = Path();
      var hasPrevious = false;
      for (final sample in source) {
        if (sample == null) {
          hasPrevious = false;
          continue;
        }
        final x = xAt(sample.column);
        final y = yAt(value(sample));
        if (hasPrevious) {
          path.lineTo(x, y);
        } else {
          path.moveTo(x, y);
          hasPrevious = true;
        }
      }
      return path;
    }

    final rawPaint = Paint()
      ..color = _queryColor.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeJoin = StrokeJoin.round;
    final rawTopPath = Path();
    final rawBottomPath = Path();
    final rawProfile = flatRaw;
    for (var i = 0; i < rawProfile.length; i++) {
      final sample = rawProfile[i];
      if (sample == null) continue;
      final x = xAt(i);
      if (i == 0) {
        rawTopPath.moveTo(x, yTop(sample.queryTop));
        rawBottomPath.moveTo(x, yBottom(sample.queryBottom));
      } else {
        rawTopPath.lineTo(x, yTop(sample.queryTop));
        rawBottomPath.lineTo(x, yBottom(sample.queryBottom));
      }
    }
    canvas.drawPath(rawTopPath, rawPaint);
    canvas.drawPath(rawBottomPath, rawPaint);

    final linePaint = Paint()
      ..color = _queryColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeJoin = StrokeJoin.miter
      ..strokeCap = StrokeCap.butt;
    canvas.drawPath(
      buildPath(samples, (sample) => sample.queryTop, yTop),
      linePaint,
    );
    canvas.drawPath(
      buildPath(samples, (sample) => sample.queryBottom, yBottom),
      linePaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TeethProfilePainter oldDelegate) {
    return oldDelegate.profile != profile ||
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
        'displaySmoothed=true',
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
            'Vista ligeramente suavizada · Escala vertical exagerada · Solo geometría, no es una foto',
          ),
          key: const ValueKey<String>('teeth-comparison-note'),
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (widget.onExpand != null) ...<Widget>[
          const SizedBox(height: 2),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey<String>('enlarge-teeth-comparison'),
              onPressed: widget.onExpand,
              icon: const Icon(Icons.zoom_in, size: 18),
              label: Text(s.t('Ampliar')),
            ),
          ),
        ],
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
