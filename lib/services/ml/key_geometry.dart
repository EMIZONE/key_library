import 'dart:math' as math;

/// Robust straight-line fit for a candidate blade edge.
class LineFit {
  const LineFit({
    required this.slope,
    required this.intercept,
    required this.inlierFraction,
    required this.rmsResidual,
    required this.longestRunFraction,
    required this.score,
    required this.inlierCount,
  });

  final double slope;
  final double intercept;
  final double inlierFraction;
  final double rmsResidual;
  final double longestRunFraction;
  final double score;
  final int inlierCount;

  double yAt(double x) => slope * x + intercept;
}

/// Fits a line with a Theil-Sen start, trimmed least-squares refinement, and a
/// straight-run score that distinguishes a genuine spine from sparse teeth.
LineFit fitRobustLine(
  List<double> xs,
  List<double> ys, {
  double tolerance = 2.0,
}) {
  if (xs.length != ys.length || xs.length < 4) {
    return const LineFit(
      slope: 0,
      intercept: 0,
      inlierFraction: 0,
      rmsResidual: double.infinity,
      longestRunFraction: 0,
      score: 0,
      inlierCount: 0,
    );
  }
  final count = xs.length;
  final step = math.max(1, count ~/ 64);
  final sampled = <int>[];
  for (var i = 0; i < count; i += step) {
    sampled.add(i);
  }
  if (sampled.last != count - 1) sampled.add(count - 1);

  final slopes = <double>[];
  for (var a = 0; a < sampled.length; a++) {
    final ia = sampled[a];
    for (var b = a + 1; b < sampled.length; b++) {
      final ib = sampled[b];
      final dx = xs[ib] - xs[ia];
      if (dx.abs() < 1e-9) continue;
      slopes.add((ys[ib] - ys[ia]) / dx);
    }
  }
  double slope;
  double intercept;
  if (slopes.isEmpty) {
    final fit = _leastSquares(xs, ys, List<int>.generate(count, (i) => i));
    slope = fit.slope;
    intercept = fit.intercept;
  } else {
    slopes.sort();
    slope = slopes[slopes.length ~/ 2];
    final intercepts = <double>[
      for (final index in sampled) ys[index] - slope * xs[index],
    ]..sort();
    intercept = intercepts[intercepts.length ~/ 2];
  }

  List<double> residuals(double m, double b) => <double>[
    for (var i = 0; i < count; i++) (ys[i] - (m * xs[i] + b)).abs(),
  ];

  var current = residuals(slope, intercept);
  var inlierIndices = <int>[
    for (var i = 0; i < count; i++)
      if (current[i] <= tolerance) i,
  ];
  if (inlierIndices.length >= 4) {
    final refined = _leastSquares(xs, ys, inlierIndices);
    slope = refined.slope;
    intercept = refined.intercept;
    current = residuals(slope, intercept);
    inlierIndices = <int>[
      for (var i = 0; i < count; i++)
        if (current[i] <= tolerance) i,
    ];
  }
  if (inlierIndices.length < 2) {
    return LineFit(
      slope: slope,
      intercept: intercept,
      inlierFraction: 0,
      rmsResidual: double.infinity,
      longestRunFraction: 0,
      score: 0,
      inlierCount: inlierIndices.length,
    );
  }

  var squared = 0.0;
  for (final index in inlierIndices) {
    squared += current[index] * current[index];
  }
  final rms = math.sqrt(squared / inlierIndices.length);
  final inlierFraction = inlierIndices.length / count;

  // Longest consecutive straight run. Allow a small gap in valid columns.
  final order = List<int>.generate(count, (i) => i)
    ..sort((a, b) => xs[a].compareTo(xs[b]));
  final differences = <double>[];
  for (var i = 1; i < order.length; i++) {
    final gap = xs[order[i]] - xs[order[i - 1]];
    if (gap > 0) differences.add(gap);
  }
  differences.sort();
  final typicalStep = differences.isEmpty
      ? 1.0
      : differences[differences.length ~/ 2];
  var longest = 0;
  var run = 0;
  var previousX = 0.0;
  var hasPrevious = false;
  for (final index in order) {
    final x = xs[index];
    final contiguous =
        !hasPrevious || (x - previousX) <= math.max(1e-6, typicalStep * 2.5);
    if (current[index] <= tolerance) {
      run = contiguous ? run + 1 : 1;
      if (run > longest) longest = run;
    } else {
      run = 0;
    }
    previousX = x;
    hasPrevious = true;
  }
  final longestRunFraction = longest / count;
  final lowResidual = 1.0 - math.min(1.0, rms / tolerance);
  final score =
      longestRunFraction * 0.50 + inlierFraction * 0.30 + lowResidual * 0.20;
  return LineFit(
    slope: slope,
    intercept: intercept,
    inlierFraction: inlierFraction,
    rmsResidual: rms,
    longestRunFraction: longestRunFraction,
    score: score,
    inlierCount: inlierIndices.length,
  );
}

({double slope, double intercept}) _leastSquares(
  List<double> xs,
  List<double> ys,
  List<int> indices,
) {
  var sumX = 0.0;
  var sumY = 0.0;
  var sumXX = 0.0;
  var sumXY = 0.0;
  final n = indices.length;
  for (final i in indices) {
    final x = xs[i];
    final y = ys[i];
    sumX += x;
    sumY += y;
    sumXX += x * x;
    sumXY += x * y;
  }
  final denominator = n * sumXX - sumX * sumX;
  if (n == 0 || denominator.abs() < 1e-9) {
    return (slope: 0, intercept: n == 0 ? 0 : sumY / n);
  }
  final slope = (n * sumXY - sumX * sumY) / denominator;
  final intercept = (sumY - slope * sumX) / n;
  return (slope: slope, intercept: intercept);
}

/// Least-squares line used to level an edge profile before normalisation.
({double slope, double intercept}) fitProfileBaseline(
  List<double> xs,
  List<double> ys,
) {
  if (xs.length != ys.length || xs.isEmpty) {
    return (slope: 0, intercept: 0);
  }
  return _leastSquares(xs, ys, List<int>.generate(xs.length, (i) => i));
}
