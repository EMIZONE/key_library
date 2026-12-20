import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/ml/key_geometry.dart';

void main() {
  test('robust line fit ignores tooth bumps and recovers the spine slope', () {
    final xs = <double>[for (var i = 0; i < 120; i++) i + 0.5];
    final ys = <double>[
      for (var i = 0; i < xs.length; i++)
        40 +
            0.08 * xs[i] +
            (((i >= 46 && i < 56) || (i >= 82 && i < 90)) ? -9.0 : 0.0),
    ];
    final fit = fitRobustLine(xs, ys, tolerance: 2.5);
    expect(fit.slope, closeTo(0.08, 0.005));
    expect(fit.intercept, closeTo(40, 0.6));
    expect(fit.inlierFraction, greaterThan(0.75));
    expect(fit.longestRunFraction, greaterThan(0.3));
    expect(fit.score, greaterThan(0.5));
  });

  test('fit score distinguishes a straight edge from a toothed edge', () {
    final xs = <double>[for (var i = 0; i < 120; i++) i + 0.5];
    final straight = <double>[
      for (final x in xs) 80 - 0.02 * x + 0.15 * math.sin(x * 0.7),
    ];
    final toothed = <double>[
      for (var i = 0; i < xs.length; i++)
        90 +
            0.02 * xs[i] -
            ((i ~/ 8).isOdd ? 9.0 + 1.5 * math.sin(i * 0.9) : 0.0),
    ];
    final straightFit = fitRobustLine(xs, straight, tolerance: 2.5);
    final toothedFit = fitRobustLine(xs, toothed, tolerance: 2.5);
    expect(straightFit.score, greaterThan(toothedFit.score));
    expect(straightFit.longestRunFraction, greaterThan(0.8));
  });

  test('profile baseline fit removes linear slope without changing teeth', () {
    final xs = <double>[for (var i = 0; i < 40; i++) i.toDouble()];
    final ys = <double>[
      for (var i = 0; i < 40; i++)
        20 + 0.25 * i + (i >= 15 && i < 19 ? -6.0 : 0.0),
    ];
    final fit = fitProfileBaseline(xs, ys);
    expect(fit.slope, closeTo(0.25, 0.2));
    expect(fit.intercept, closeTo(20, 1.0));
  });
}
