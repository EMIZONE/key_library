import 'dart:math' as math;

import '../../domain/models/teeth_profile.dart';

/// Result of comparing two teeth-profile descriptors.
///
/// [flipped] means the reference's two edges must be swapped to match the
/// query (face-down flip). [reversed] means the blade runs the other way.
class ProfileComparison {
  const ProfileComparison({
    required this.similarity,
    this.shift = 0,
    this.scale = 1.0,
    this.flipped = false,
    this.reversed = false,
    this.aligned = false,
    this.globalSimilarity,
  });

  final double similarity;
  final int shift;
  final double scale;
  final bool flipped;
  final bool reversed;

  /// False when the vectors were too small to split into two edges and plain
  /// cosine similarity was used.
  final bool aligned;

  /// Cosine over the full descriptor (including the shoulder and tip anchors)
  /// at the chosen alignment. Kept for diagnostics; decision scoring uses the
  /// central teeth band in [similarity].
  final double? globalSimilarity;

  /// Alignment in the form shared with the teeth comparison graphic.
  TeethAlignment get teethAlignment => TeethAlignment(
    shift: shift,
    scale: scale,
    flipped: flipped,
    reversed: reversed,
    aligned: aligned,
  );
}

class _BandEval {
  const _BandEval({
    required this.band,
    required this.global,
    required this.valid,
  });

  final double band;
  final double global;
  final bool valid;
}

/// Orientation-aware, movement-tolerant comparator for tooth profiles.
///
/// Descriptors are split into an upper and lower edge of equal length. The
/// comparator tries the direct arrangement, a face-down swap, and the
/// reversed longitudinal order, with a bounded shift and scale applied
/// equally to both edges.
///
/// The alignment is anchored with the complete profile (the shoulder and tip
/// ends are stable landmarks), then refined at sub-column precision and
/// scored mainly on the central blade band. Those ends dominate the raw
/// descriptor energy and are nearly identical between different keys, so
/// excluding them from the score keeps the tooth differences in the middle
/// from being diluted. Only overlapping samples contribute and the overlap is
/// renormalized.
class ProfileComparator {
  const ProfileComparator({
    this.maxShift = 14,
    this.scales = const <double>[
      1.0,
      0.98,
      1.02,
      0.96,
      1.04,
      0.94,
      1.06,
      0.92,
      1.08,
    ],
    this.minimumOverlap = 0.85,
    this.minimumAlignedLength = 64,
    this.bandStartFraction = 1 / 6,
    this.bandEndFraction = 5 / 6,
    this.refineShiftSteps = 4,
    this.refineScaleSteps = 2,
    this.refineShiftStep = 0.25,
    this.refineScaleStep = 0.005,
  }) : assert(bandStartFraction >= 0 && bandStartFraction < 0.5),
       assert(bandEndFraction > 0.5 && bandEndFraction <= 1),
       assert(refineShiftSteps >= 0),
       assert(refineScaleSteps >= 0);

  final int maxShift;
  final List<double> scales;
  final double minimumOverlap;
  final int minimumAlignedLength;

  /// Central band kept for scoring, expressed as fractions of the columns.
  /// The default 1/6..5/6 keeps the middle ~67% of the window and discards
  /// the shoulder/head region at the start and the rounded tip at the end.
  final double bandStartFraction;
  final double bandEndFraction;

  /// Local refinement around the coarse alignment, in steps of
  /// [refineShiftStep] columns and [refineScaleStep] scale.
  final int refineShiftSteps;
  final int refineScaleSteps;
  final double refineShiftStep;
  final double refineScaleStep;

  ProfileComparison compare(List<double> query, List<double> reference) {
    return _compare(
      query,
      reference,
      maxShift: maxShift,
      scales: scales,
      useBand: true,
    );
  }

  /// Identity alignment used to put enrollment samples into one orientation
  /// before their centroid is computed.
  ProfileComparison identityOrientation(
    List<double> query,
    List<double> reference,
  ) {
    return _compare(
      query,
      reference,
      maxShift: 0,
      scales: const <double>[1.0],
      useBand: false,
    );
  }

  /// Returns a unit-length copy of [candidate] oriented like [anchor].
  ///
  /// For short legacy vectors the candidate is returned normalized unchanged.
  List<double> alignToAnchor(List<double> anchor, List<double> candidate) {
    if (anchor.length != candidate.length) {
      throw ArgumentError('Profile dimensions must match.');
    }
    if (anchor.length < minimumAlignedLength || anchor.length.isOdd) {
      return _normalized(candidate);
    }
    final orientation = identityOrientation(anchor, candidate);
    final columns = candidate.length ~/ 2;
    final result = List<double>.filled(candidate.length, 0.0);
    for (var i = 0; i < columns; i++) {
      final source = orientation.reversed ? columns - 1 - i : i;
      final top = candidate[source];
      final bottom = candidate[columns + source];
      if (orientation.flipped) {
        result[i] = bottom;
        result[columns + i] = top;
      } else {
        result[i] = top;
        result[columns + i] = bottom;
      }
    }
    return _normalized(result);
  }

  ProfileComparison _compare(
    List<double> query,
    List<double> reference, {
    required int maxShift,
    required List<double> scales,
    required bool useBand,
  }) {
    if (query.length != reference.length) {
      throw ArgumentError('Profile dimensions must match.');
    }
    final length = query.length;
    if (length == 0 || !length.isEven || length < minimumAlignedLength) {
      final cosine = _cosine(query, reference);
      return ProfileComparison(
        similarity: cosine,
        aligned: false,
        globalSimilarity: cosine,
      );
    }
    final columns = length ~/ 2;
    final shifts = <int>[
      0,
      for (var d = 1; d <= maxShift; d++) ...<int>[d, -d],
    ];
    final bandStart = useBand
        ? (columns * bandStartFraction).floor().clamp(0, columns - 1)
        : 0;
    final bandEnd = useBand
        ? (columns * bandEndFraction).ceil().clamp(bandStart + 1, columns)
        : columns;
    final requiredOverlap = math.max(1, (columns * minimumOverlap).ceil());
    final center = (columns - 1) / 2.0;

    var bestGlobal = -2.0;
    var bestBand = -2.0;
    var bestBandValid = false;
    var bestShift = 0;
    var bestScale = 1.0;
    var bestFlipped = false;
    var bestReversed = false;

    // Coarse search: the complete profile anchors the orientation, reversal,
    // shift, and scale. Both face arrangements share one interpolation pass.
    for (final reversed in const <bool>[false, true]) {
      for (final scale in scales) {
        for (final shift in shifts) {
          var overlap = 0;
          var gDotSame = 0.0;
          var gDotFlip = 0.0;
          var gQ = 0.0;
          var gR = 0.0;
          var bDotSame = 0.0;
          var bDotFlip = 0.0;
          var bQ = 0.0;
          var bR = 0.0;
          for (var i = 0; i < columns; i++) {
            var f = (i - center) * scale + center + shift;
            if (reversed) f = columns - 1 - f;
            if (f < 0 || f > columns - 1) continue;
            final lo = f.floor();
            final hi = lo + 1 < columns ? lo + 1 : lo;
            final t = f - lo;
            final rTop = reference[lo] + (reference[hi] - reference[lo]) * t;
            final rBottom =
                reference[columns + lo] +
                (reference[columns + hi] - reference[columns + lo]) * t;
            final qTop = query[i];
            final qBottom = query[columns + i];
            final qe = qTop * qTop + qBottom * qBottom;
            final re = rTop * rTop + rBottom * rBottom;
            final dotSame = qTop * rTop + qBottom * rBottom;
            final dotFlip = qTop * rBottom + qBottom * rTop;
            overlap++;
            gDotSame += dotSame;
            gDotFlip += dotFlip;
            gQ += qe;
            gR += re;
            if (i >= bandStart && i < bandEnd) {
              bDotSame += dotSame;
              bDotFlip += dotFlip;
              bQ += qe;
              bR += re;
            }
          }
          if (overlap < requiredOverlap || gQ <= 1e-12 || gR <= 1e-12) {
            continue;
          }
          final globalDenominator = math.sqrt(gQ * gR);
          final bandValid = bQ > 1e-12 && bR > 1e-12;
          final bandDenominator = bandValid ? math.sqrt(bQ * bR) : 1.0;
          final sameGlobal = (gDotSame / globalDenominator)
              .clamp(-1.0, 1.0)
              .toDouble();
          if (sameGlobal > bestGlobal + 1e-12) {
            bestGlobal = sameGlobal;
            bestBand = bandValid
                ? (bDotSame / bandDenominator).clamp(-1.0, 1.0).toDouble()
                : sameGlobal;
            bestBandValid = bandValid;
            bestShift = shift;
            bestScale = scale;
            bestFlipped = false;
            bestReversed = reversed;
          }
          final flippedGlobal = (gDotFlip / globalDenominator)
              .clamp(-1.0, 1.0)
              .toDouble();
          if (flippedGlobal > bestGlobal + 1e-12) {
            bestGlobal = flippedGlobal;
            bestBand = bandValid
                ? (bDotFlip / bandDenominator).clamp(-1.0, 1.0).toDouble()
                : flippedGlobal;
            bestBandValid = bandValid;
            bestShift = shift;
            bestScale = scale;
            bestFlipped = true;
            bestReversed = reversed;
          }
        }
      }
    }
    if (bestGlobal <= -2.0) {
      final cosine = _cosine(query, reference);
      return ProfileComparison(
        similarity: cosine,
        aligned: false,
        globalSimilarity: cosine,
      );
    }

    // Refine the winning orientation at sub-column shifts and finer scales,
    // maximizing the central-band score so the teeth line up precisely.
    var finalBand = bestBand;
    var finalBandValid = bestBandValid;
    var finalGlobal = bestGlobal;
    var finalShift = bestShift.toDouble();
    var finalScale = bestScale;
    var bestObjective = bestBandValid ? bestBand : bestGlobal;
    if (refineShiftSteps > 0 || refineScaleSteps > 0) {
      for (var ds = -refineScaleSteps; ds <= refineScaleSteps; ds++) {
        final scale = bestScale + ds * refineScaleStep;
        if (scale <= 0) continue;
        for (var dt = -refineShiftSteps; dt <= refineShiftSteps; dt++) {
          if (ds == 0 && dt == 0) continue;
          final shift = bestShift + dt * refineShiftStep;
          final evaluated = _evaluateBand(
            query,
            reference,
            columns: columns,
            scale: scale,
            shift: shift,
            flipped: bestFlipped,
            reversed: bestReversed,
            bandStart: bandStart,
            bandEnd: bandEnd,
          );
          final objective = evaluated.valid ? evaluated.band : evaluated.global;
          if (objective > bestObjective + 1e-12) {
            bestObjective = objective;
            finalBand = evaluated.band;
            finalBandValid = evaluated.valid;
            finalGlobal = evaluated.global;
            finalShift = shift;
            finalScale = scale;
          }
        }
      }
    }

    return ProfileComparison(
      similarity: finalBandValid ? finalBand : finalGlobal,
      shift: finalShift.round(),
      scale: (finalScale * 10000).round() / 10000,
      flipped: bestFlipped,
      reversed: bestReversed,
      aligned: true,
      globalSimilarity: finalGlobal,
    );
  }

  /// Evaluates the central band and the full profile for a single alignment.
  static _BandEval _evaluateBand(
    List<double> query,
    List<double> reference, {
    required int columns,
    required double scale,
    required double shift,
    required bool flipped,
    required bool reversed,
    required int bandStart,
    required int bandEnd,
  }) {
    final center = (columns - 1) / 2.0;
    var gDot = 0.0;
    var gQ = 0.0;
    var gR = 0.0;
    var bDot = 0.0;
    var bQ = 0.0;
    var bR = 0.0;
    for (var i = 0; i < columns; i++) {
      var f = (i - center) * scale + center + shift;
      if (reversed) f = columns - 1 - f;
      if (f < 0 || f > columns - 1) continue;
      final lo = f.floor();
      final hi = lo + 1 < columns ? lo + 1 : lo;
      final t = f - lo;
      final rTop0 = reference[lo];
      final rTop1 = reference[hi];
      final rBottom0 = reference[columns + lo];
      final rBottom1 = reference[columns + hi];
      var rTop = rTop0 + (rTop1 - rTop0) * t;
      var rBottom = rBottom0 + (rBottom1 - rBottom0) * t;
      if (flipped) {
        final swap = rTop;
        rTop = rBottom;
        rBottom = swap;
      }
      final qTop = query[i];
      final qBottom = query[columns + i];
      final qe = qTop * qTop + qBottom * qBottom;
      final re = rTop * rTop + rBottom * rBottom;
      final dot = qTop * rTop + qBottom * rBottom;
      gDot += dot;
      gQ += qe;
      gR += re;
      if (i >= bandStart && i < bandEnd) {
        bDot += dot;
        bQ += qe;
        bR += re;
      }
    }
    final global = (gQ <= 1e-12 || gR <= 1e-12)
        ? 0.0
        : (gDot / math.sqrt(gQ * gR)).clamp(-1.0, 1.0).toDouble();
    final valid = bQ > 1e-12 && bR > 1e-12;
    final band = valid
        ? (bDot / math.sqrt(bQ * bR)).clamp(-1.0, 1.0).toDouble()
        : global;
    return _BandEval(band: band, global: global, valid: valid);
  }

  static double _cosine(List<double> a, List<double> b) {
    var dot = 0.0;
    var normA = 0.0;
    var normB = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      normA += a[i] * a[i];
      normB += b[i] * b[i];
    }
    if (normA <= 1e-12 || normB <= 1e-12) return 0.0;
    final value = dot / math.sqrt(normA * normB);
    return value.isFinite ? value.clamp(-1.0, 1.0).toDouble() : 0.0;
  }

  static List<double> _normalized(List<double> vector) {
    var sum = 0.0;
    for (final value in vector) {
      sum += value * value;
    }
    final norm = math.sqrt(sum);
    if (!norm.isFinite || norm < 1e-9) {
      throw ArgumentError('Cannot align a degenerate profile.');
    }
    return List<double>.unmodifiable(<double>[
      for (final value in vector) value / norm,
    ]);
  }
}
