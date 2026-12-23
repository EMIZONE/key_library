import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/teeth_profile.dart';
import 'package:offline_key_identifier/features/identify/teeth_comparison.dart';

TeethProfile _profile(List<double> top, List<double> bottom) {
  return TeethProfile(top: top, bottom: bottom);
}

TeethProfile _swapped(TeethProfile profile) {
  return _profile(profile.bottom, profile.top);
}

TeethProfile _reversed(TeethProfile profile) {
  return _profile(
    profile.top.reversed.toList(growable: false),
    profile.bottom.reversed.toList(growable: false),
  );
}

void main() {
  final reference = _profile(
    <double>[0.1, 0.5, 0.2, 0.8, 0.3, 0.6, 0.15, 0.4],
    <double>[0.2, 0.1, 0.4, 0.25, 0.7, 0.3, 0.55, 0.2],
  );

  test(
    'aligned overlay draws transformed scan from the same samples as reference',
    () {
      for (final aligned in <bool>[true, false]) {
        final samples = buildTeethOverlaySamples(
          query: reference,
          reference: reference,
          alignment: TeethAlignment.identity,
          alignScanToReference: aligned,
        );
        expect(samples.every((sample) => sample != null), isTrue);
        for (final sample in samples) {
          final value = sample!;
          expect(value.queryTop, value.referenceTop);
          expect(value.queryBottom, value.referenceBottom);
        }
      }
    },
  );

  test(
    'face-down alignment maps the raw swapped scan onto the stored reference',
    () {
      final query = _swapped(reference);
      final samples = buildTeethOverlaySamples(
        query: query,
        reference: reference,
        alignment: const TeethAlignment(flipped: true),
        alignScanToReference: true,
      );
      for (final sample in samples) {
        final value = sample!;
        expect(value.queryTop, closeTo(value.referenceTop, 1e-12));
        expect(value.queryBottom, closeTo(value.referenceBottom, 1e-12));
      }
    },
  );

  test('reversed and combined alignments line up on the reference axis', () {
    final reversedQuery = _reversed(reference);
    final reversedSamples = buildTeethOverlaySamples(
      query: reversedQuery,
      reference: reference,
      alignment: const TeethAlignment(reversed: true),
      alignScanToReference: true,
    );
    for (final sample in reversedSamples) {
      final value = sample!;
      expect(value.queryTop, closeTo(value.referenceTop, 1e-12));
      expect(value.queryBottom, closeTo(value.referenceBottom, 1e-12));
    }

    final combinedQuery = _reversed(_swapped(reference));
    final combinedSamples = buildTeethOverlaySamples(
      query: combinedQuery,
      reference: reference,
      alignment: const TeethAlignment(flipped: true, reversed: true),
      alignScanToReference: true,
    );
    for (final sample in combinedSamples) {
      final value = sample!;
      expect(value.queryTop, closeTo(value.referenceTop, 1e-12));
      expect(value.queryBottom, closeTo(value.referenceBottom, 1e-12));
    }
  });

  test(
    'display smoothing reduces jitter without changing column positions',
    () {
      final noisy = _profile(
        <double>[for (var i = 0; i < 24; i++) i.isEven ? 0.8 : -0.8],
        <double>[for (var i = 0; i < 24; i++) i.isEven ? -0.6 : 0.6],
      );
      final raw = buildTeethOverlaySamples(
        query: noisy,
        reference: noisy,
        alignment: TeethAlignment.identity,
        alignScanToReference: true,
      );
      final smoothed = smoothTeethOverlaySamples(raw);
      double maxStep(List<TeethOverlaySample?> samples) {
        var result = 0.0;
        for (var i = 1; i < samples.length; i++) {
          final previous = samples[i - 1]!;
          final current = samples[i]!;
          final step = (current.queryTop - previous.queryTop).abs();
          if (step > result) result = step;
        }
        return result;
      }

      expect(maxStep(smoothed), lessThan(maxStep(raw) * 0.5));
      for (var i = 0; i < raw.length; i++) {
        expect(smoothed[i]!.column, raw[i]!.column);
      }
    },
  );

  test('display baseline flattening removes the perspective wedge drift', () {
    final samples = <TeethOverlaySample?>[
      for (var i = 0; i < 200; i++)
        TeethOverlaySample(
          column: i,
          queryTop:
              0.0004 * (i - 100) * (i - 100) / 100 +
              (i >= 60 && i < 80 ? 0.05 : 0),
          queryBottom: -0.0003 * (i - 100) * (i - 100) / 100,
          referenceTop: 0.0,
          referenceBottom: 0.0,
        ),
    ];
    final flat = flattenTeethOverlayBaseline(samples);
    expect(flat, hasLength(samples.length));
    // The smooth drift is removed on the blade body (so the spine is flat)
    // while the ends keep their real shape (tip/shoulder fade-out).
    expect(flat[100]!.queryBottom.abs(), lessThan(0.002));
    expect(flat[0]!.queryBottom, closeTo(samples[0]!.queryBottom, 1e-6));
    expect(flat[199]!.queryBottom, closeTo(samples[199]!.queryBottom, 1e-6));
    // ...while the tooth deviation keeps its depth relative to the baseline.
    final tooth = flat[70]!.queryTop - flat[50]!.queryTop;
    expect(tooth, greaterThan(0.03));
  });

  test('display baseline flattening removes the perspective wedge drift', () {
    final samples = <TeethOverlaySample?>[
      for (var i = 0; i < 200; i++)
        TeethOverlaySample(
          column: i,
          queryTop:
              0.0004 * (i - 100) * (i - 100) / 100 +
              (i >= 60 && i < 80 ? 0.05 : 0),
          queryBottom: -0.0003 * (i - 100) * (i - 100) / 100,
          referenceTop: 0.0,
          referenceBottom: 0.0,
        ),
    ];
    final flat = flattenTeethOverlayBaseline(samples);
    expect(flat, hasLength(samples.length));
    // The smooth drift is removed on the blade body (so the spine is flat)
    // while the ends keep their real shape (tip/shoulder fade-out).
    expect(flat[100]!.queryBottom.abs(), lessThan(0.002));
    expect(flat[0]!.queryBottom, closeTo(samples[0]!.queryBottom, 1e-6));
    expect(flat[199]!.queryBottom, closeTo(samples[199]!.queryBottom, 1e-6));
    // ...while the tooth deviation keeps its depth relative to the baseline.
    final tooth = flat[70]!.queryTop - flat[50]!.queryTop;
    expect(tooth, greaterThan(0.03));
  });

  test('straightens only the flat spine and leaves tooth edges untouched', () {
    final samples = <TeethOverlaySample?>[
      for (var i = 0; i < 240; i++)
        TeethOverlaySample(
          column: i,
          // Spine bowed by a slow quadratic drift.
          queryTop: 0.02 * math.pow((i - 120) / 120, 2).toDouble(),
          // Toothed edge with sharp rectangular cuts.
          queryBottom: (i >= 70 && i < 92) || (i >= 140 && i < 156)
              ? -0.07
              : 0.0,
          referenceTop: 0.0,
          referenceBottom: 0.0,
        ),
    ];
    final flat = flattenTeethOverlayBaseline(samples);
    // Interior spine becomes straight...
    expect(flat[120]!.queryTop.abs(), lessThan(0.002));
    expect(flat[80]!.queryTop.abs(), lessThan(0.002));
    // ...ends keep their real shape (fade out).
    expect(flat[0]!.queryTop, closeTo(samples[0]!.queryTop, 1e-6));
    // The toothed edge is untouched, including the sharp step height.
    for (var i = 0; i < samples.length; i++) {
      expect(flat[i]!.queryBottom, closeTo(samples[i]!.queryBottom, 1e-12));
    }
  });

  test('does not flatten when both edges carry teeth', () {
    final samples = <TeethOverlaySample?>[
      for (var i = 0; i < 240; i++)
        TeethOverlaySample(
          column: i,
          queryTop: (i >= 60 && i < 85) ? -0.06 : 0.0,
          queryBottom: (i >= 150 && i < 178) ? 0.06 : 0.0,
          referenceTop: 0.0,
          referenceBottom: 0.0,
        ),
    ];
    final flat = flattenTeethOverlayBaseline(samples);
    for (var i = 0; i < samples.length; i++) {
      expect(flat[i]!.queryTop, closeTo(samples[i]!.queryTop, 1e-12));
      expect(flat[i]!.queryBottom, closeTo(samples[i]!.queryBottom, 1e-12));
    }
  });

  test('depth unit is taken from the central band, ignoring end flares', () {
    final samples = <TeethOverlaySample?>[
      for (var i = 0; i < 240; i++)
        TeethOverlaySample(
          column: i,
          queryTop: 0.0,
          queryBottom: i < 12 || i > 227 ? 0.4 : ((i % 30) < 6 ? 0.05 : 0.0),
          referenceTop: 0.0,
          referenceBottom: 0.0,
        ),
    ];
    final unit = teethOverlayDepthUnit(samples);
    expect(unit, greaterThan(0.02));
    expect(unit, lessThan(0.1));
  });
}
