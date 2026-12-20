import 'dart:math' as math;
import 'dart:typed_data';

import '../pipeline_config.dart';
import 'dimple_band.dart';

/// Result of analysing the channel between the two guide lines of a dimple
/// key: the compact descriptor plus the intermediate data needed for
/// diagnostics.
class DimpleChannelAnalysis {
  const DimpleChannelAnalysis({
    required this.descriptor,
    required this.band,
    required this.enhancedStrip,
    required this.edgeEnergy,
  });

  final List<double> descriptor;
  final DimpleBand band;

  /// Contrast-equalised channel strip (stripWidth × stripHeight, grayscale),
  /// used for the diagnostic overlay and the offline evaluation tool.
  final Uint8List enhancedStrip;

  /// Mean gradient magnitude of the normalised channel strip.
  final double edgeEnergy;
}

/// Dense channel descriptor for dimple keys.
///
/// Instead of relying on individual dimple detections, the dimple channel
/// located by [DimpleBandDetector] is resampled into a narrow strip, row
/// brightness drift is removed, its local contrast is equalised (CLAHE) and
/// each strip row is contrast-normalised before its gradient magnitude is
/// pooled into a 24 × 48 grid. Head and tip ends ([verticalTrimFraction])
/// are ignored. The centred, L2-normalised grid
/// correlates the edge pattern of the channel, which is far less sensitive to
/// lighting changes, specular highlights and missed dimples than a list of
/// detected centres.
class DimpleChannelDescriptor {
  const DimpleChannelDescriptor._();

  static const int stripWidth = PipelineContract.dimpleStripWidth;
  static const int stripHeight = PipelineContract.dimpleStripHeight;
  static const int columns = PipelineContract.dimpleGridColumns;
  static const int rows = PipelineContract.dimpleGridRows;

  /// Inward margin kept on each side of the detected band, as a fraction of
  /// its width. It excludes the guide lines themselves (which are identical
  /// on different keys) while retaining the dimple channel between them.
  static const double bandInsetFraction = 0.06;

  /// Fraction of the blade length ignored at the head and tip ends. The
  /// shoulder/head and the rounded tip are shared by different keys and would
  /// otherwise add similarity between unrelated keys.
  static const double verticalTrimFraction = 0.07;

  static const int _tilesX = 4;
  static const int _tilesY = 16;
  static const int _claheBins = 64;
  static const double _claheClipLimit = 2.0;

  static List<double>? descriptorFromFace(
    Uint8List rgb,
    Uint8List mask,
    int size,
  ) {
    return analyze(rgb, mask, size)?.descriptor;
  }

  static DimpleChannelAnalysis? analyze(
    Uint8List rgb,
    Uint8List mask,
    int size, {
    DimpleBand? band,
  }) {
    if (size <= 2 ||
        mask.length != size * size ||
        rgb.length != size * size * 3) {
      return null;
    }
    final resolvedBand = band ?? DimpleBandDetector.detect(rgb, mask, size);

    // Luma plus a validity weight that fades out masked background and
    // blown-out highlights (which carry no usable relief information).
    final luma = Float64List(size * size);
    final weight = Float64List(size * size);
    for (var i = 0; i < size * size; i++) {
      final p = i * 3;
      final r = rgb[p].toDouble();
      final g = rgb[p + 1].toDouble();
      final b = rgb[p + 2].toDouble();
      final value = 0.299 * r + 0.587 * g + 0.114 * b;
      luma[i] = value;
      if (mask[i] == 0) continue;
      var w = 1.0;
      if (value > 246) w = (252 - value) / 6.0;
      if (r > 250 || g > 250 || b > 250) {
        final peak = math.max(r, math.max(g, b));
        w = math.min(w, (254 - peak) / 4.0);
      }
      weight[i] = w.clamp(0.0, 1.0).toDouble();
    }

    // Channel inside the guide lines, with a small inward margin so the
    // lines and their edge halos do not enter the strip.
    final bandWidth = resolvedBand.width;
    final inset = bandWidth * bandInsetFraction;
    final x0 = (resolvedBand.left + inset).clamp(0.0, size - 1.0).toDouble();
    final x1 = (resolvedBand.right - inset).clamp(0.0, size - 1.0).toDouble();
    if (x1 - x0 < 2) return null;

    final count = stripWidth * stripHeight;
    final values = Float64List(count);
    final weights = Float64List(count);
    var validWeight = 0.0;
    var validPixels = 0;
    var weightedValue = 0.0;

    double sampleBilinear(Float64List source, double fx, double fy) {
      final cx = fx.clamp(0.0, size - 1.0).toDouble();
      final cy = fy.clamp(0.0, size - 1.0).toDouble();
      final ix = cx.floor();
      final iy = cy.floor();
      final ix1 = math.min(ix + 1, size - 1);
      final iy1 = math.min(iy + 1, size - 1);
      final tx = cx - ix;
      final ty = cy - iy;
      final topLeft = source[iy * size + ix];
      final topRight = source[iy * size + ix1];
      final bottomLeft = source[iy1 * size + ix];
      final bottomRight = source[iy1 * size + ix1];
      final top = topLeft + (topRight - topLeft) * tx;
      final bottom = bottomLeft + (bottomRight - bottomLeft) * tx;
      return top + (bottom - top) * ty;
    }

    for (var sy = 0; sy < stripHeight; sy++) {
      final fy = (sy + 0.5) * size / stripHeight - 0.5;
      for (var sx = 0; sx < stripWidth; sx++) {
        final fx = x0 + (sx + 0.5) * (x1 - x0) / stripWidth - 0.5;
        final i = sy * stripWidth + sx;
        final v = sampleBilinear(luma, fx, fy);
        final w = sampleBilinear(weight, fx, fy).clamp(0.0, 1.0).toDouble();
        values[i] = v;
        weights[i] = w;
        if (w > 0.05) {
          validPixels++;
          validWeight += w;
          weightedValue += v * w;
        }
      }
    }
    if (validPixels < count * 0.35 || validWeight < 16) return null;
    final meanValue = weightedValue / validWeight;
    for (var i = 0; i < count; i++) {
      if (weights[i] <= 0.05) values[i] = meanValue;
    }

    // Remove slow brightness drift along the key before equalising contrast:
    // subtract each strip row's weighted mean (re-centred around mid-grey so
    // the histogram bins stay valid). Otherwise a lighting gradient along the
    // blade dominates the descriptor more than the dimple relief.
    for (var sy = 0; sy < stripHeight; sy++) {
      final rowStart = sy * stripWidth;
      var rowSum = 0.0;
      var rowWeight = 0.0;
      for (var sx = 0; sx < stripWidth; sx++) {
        final w = weights[rowStart + sx];
        if (w <= 0.05) continue;
        rowSum += values[rowStart + sx] * w;
        rowWeight += w;
      }
      if (rowWeight <= 0.0) continue;
      final rowMean = rowSum / rowWeight;
      for (var sx = 0; sx < stripWidth; sx++) {
        final i = rowStart + sx;
        if (weights[i] <= 0.05) continue;
        values[i] = (values[i] - rowMean + 128.0).clamp(0.0, 255.0).toDouble();
      }
    }

    final enhanced = _clahe(values, weights);

    // Per-row contrast normalisation of the equalised channel: scale each
    // strip row to unit standard deviation (re-centred around mid-grey) so a
    // row that happens to catch a specular highlight does not dominate the
    // gradient energy over rows where the dimples are clearly visible.
    final normalised = Float64List(count);
    for (var sy = 0; sy < stripHeight; sy++) {
      final rowStart = sy * stripWidth;
      var rowSum = 0.0;
      var rowWeight = 0.0;
      for (var sx = 0; sx < stripWidth; sx++) {
        final i = rowStart + sx;
        final w = weights[i];
        if (w <= 0.05) continue;
        rowSum += enhanced[i] * w;
        rowWeight += w;
      }
      if (rowWeight <= 0.0) {
        continue;
      }
      final rowMean = rowSum / rowWeight;
      var rowVariance = 0.0;
      for (var sx = 0; sx < stripWidth; sx++) {
        final i = rowStart + sx;
        final w = weights[i];
        if (w <= 0.05) continue;
        final d = enhanced[i] - rowMean;
        rowVariance += d * d * w;
      }
      final rowStd = math.sqrt(rowVariance / rowWeight);
      final scale = rowStd < 1.0 ? 1.0 : 32.0 / rowStd;
      for (var sx = 0; sx < stripWidth; sx++) {
        final i = rowStart + sx;
        normalised[i] = weights[i] > 0.05
            ? ((enhanced[i] - rowMean) * scale + 128.0)
                  .clamp(0.0, 255.0)
                  .toDouble()
            : 128.0;
      }
    }

    // Soft gradient-magnitude map of the contrast-normalised channel.
    final gradient = Float64List(count);
    var energySum = 0.0;
    var energyCount = 0;
    for (var y = 1; y < stripHeight - 1; y++) {
      for (var x = 1; x < stripWidth - 1; x++) {
        final i = y * stripWidth + x;
        if (weights[i] <= 0.05 ||
            weights[i - 1] <= 0.05 ||
            weights[i + 1] <= 0.05 ||
            weights[i - stripWidth] <= 0.05 ||
            weights[i + stripWidth] <= 0.05) {
          continue;
        }
        final gx = (normalised[i + 1] - normalised[i - 1]) * 0.5;
        final gy =
            (normalised[i + stripWidth] - normalised[i - stripWidth]) * 0.5;
        final magnitude = math.sqrt(gx * gx + gy * gy) * weights[i];
        gradient[i] = magnitude;
        energySum += magnitude;
        energyCount++;
      }
    }
    if (energyCount < count * 0.25) return null;
    final edgeEnergy = energySum / energyCount;
    if (!edgeEnergy.isFinite || edgeEnergy < 0.05) return null;

    // Area-weighted pooling into the descriptor grid. Row coverage is
    // accumulated in row units (a fully covered pixel row sums to 1), so a
    // fully covered cell has one unit of coverage per strip column inside it.
    const fullCellCoverage = stripWidth / columns;
    final gradientSum = Float64List(columns * rows);
    final coverageSum = Float64List(columns * rows);
    for (var sy = 0; sy < stripHeight; sy++) {
      final rowStart = sy * rows / stripHeight;
      final rowEnd = (sy + 1) * rows / stripHeight;
      final firstRow = rowStart.floor();
      final lastRow = (rowEnd - 1e-9).floor().clamp(firstRow, rows - 1);
      for (var r = firstRow; r <= lastRow; r++) {
        final lo = math.max(rowStart, r.toDouble());
        final hi = math.min(rowEnd, r + 1.0);
        final rowFraction = hi - lo;
        if (rowFraction <= 1e-9) continue;
        for (var sx = 0; sx < stripWidth; sx++) {
          final i = sy * stripWidth + sx;
          if (weights[i] <= 0.05) continue;
          final col = (sx * columns / stripWidth).floor().clamp(0, columns - 1);
          final cell = r * columns + col;
          gradientSum[cell] += gradient[i] * rowFraction;
          coverageSum[cell] += rowFraction;
        }
      }
    }
    final cells = Float64List(columns * rows);
    for (var i = 0; i < cells.length; i++) {
      if (coverageSum[i] < fullCellCoverage * 0.5) continue;
      cells[i] = gradientSum[i] / coverageSum[i];
    }
    // Ignore the head and tip ends of the blade: their geometry is shared by
    // unrelated keys, while the cut pattern lives in the central length. Only
    // the central rows take part in centring and normalisation, so the ends
    // stay exactly zero in the descriptor.
    final trimRows = (rows * verticalTrimFraction).round();
    final bool hasTrim = trimRows > 0 && rows > trimRows * 2;
    final activeStart = hasTrim ? trimRows * columns : 0;
    final activeEnd = hasTrim ? (rows - trimRows) * columns : cells.length;
    final activeCount = activeEnd - activeStart;

    // Soft outlier clipping keeps a single specular edge from dominating the
    // descriptor, then centre and normalise so cosine similarity measures the
    // correlation of the edge pattern rather than its overall energy.
    var mean = 0.0;
    for (var i = activeStart; i < activeEnd; i++) {
      mean += cells[i];
    }
    mean /= activeCount;
    var variance = 0.0;
    for (var i = activeStart; i < activeEnd; i++) {
      final d = cells[i] - mean;
      variance += d * d;
    }
    final std = math.sqrt(variance / activeCount);
    if (!std.isFinite || std < 1e-6) return null;
    final cap = mean + 2.5 * std;
    var clippedMean = 0.0;
    for (var i = activeStart; i < activeEnd; i++) {
      if (cells[i] > cap) cells[i] = cap;
      clippedMean += cells[i];
    }
    clippedMean /= activeCount;
    var normSquared = 0.0;
    for (var i = activeStart; i < activeEnd; i++) {
      final centered = cells[i] - clippedMean;
      cells[i] = centered;
      normSquared += centered * centered;
    }
    final norm = math.sqrt(normSquared);
    if (!norm.isFinite || norm < 1e-9) return null;
    final descriptor = List<double>.unmodifiable(<double>[
      for (var i = 0; i < cells.length; i++)
        if (i >= activeStart && i < activeEnd) cells[i] / norm else 0.0,
    ]);

    final preview = Uint8List(count);
    for (var i = 0; i < count; i++) {
      preview[i] = weights[i] > 0.05 ? enhanced[i].round().clamp(0, 255) : 0;
    }
    return DimpleChannelAnalysis(
      descriptor: descriptor,
      band: resolvedBand,
      enhancedStrip: preview,
      edgeEnergy: edgeEnergy,
    );
  }

  /// Contrast-limited adaptive histogram equalisation on weighted pixels,
  /// with bilinear interpolation between tile look-up tables.
  static Float64List _clahe(Float64List values, Float64List weights) {
    const bins = _claheBins;
    const tileWidth = stripWidth / _tilesX;
    const tileHeight = stripHeight / _tilesY;
    final luts = List<Float64List>.generate(
      _tilesX * _tilesY,
      (_) => Float64List(bins),
    );

    for (var ty = 0; ty < _tilesY; ty++) {
      final yStart = (ty * tileHeight).round();
      final yEnd = ((ty + 1) * tileHeight).round();
      for (var tx = 0; tx < _tilesX; tx++) {
        final xStart = (tx * tileWidth).round();
        final xEnd = ((tx + 1) * tileWidth).round();
        final histogram = Float64List(bins);
        var total = 0.0;
        for (var y = yStart; y < yEnd; y++) {
          for (var x = xStart; x < xEnd; x++) {
            final i = y * stripWidth + x;
            final w = weights[i];
            if (w <= 0.05) continue;
            final bin = (values[i] * (bins - 1) / 255).round().clamp(
              0,
              bins - 1,
            );
            histogram[bin] += w;
            total += w;
          }
        }
        final lut = luts[ty * _tilesX + tx];
        if (total < 32) {
          for (var b = 0; b < bins; b++) {
            lut[b] = b * 255 / (bins - 1);
          }
          continue;
        }
        final limit = _claheClipLimit * total / bins;
        var excess = 0.0;
        for (var b = 0; b < bins; b++) {
          if (histogram[b] > limit) {
            excess += histogram[b] - limit;
            histogram[b] = limit;
          }
        }
        final add = excess / bins;
        var cumulative = 0.0;
        for (var b = 0; b < bins; b++) {
          cumulative += histogram[b] + add;
          lut[b] = (cumulative / total * 255).clamp(0.0, 255.0).toDouble();
        }
      }
    }

    final output = Float64List(stripWidth * stripHeight);
    for (var y = 0; y < stripHeight; y++) {
      final fy = ((y + 0.5) / tileHeight - 0.5)
          .clamp(0.0, _tilesY - 1.0)
          .toDouble();
      final ty0 = fy.floor();
      final ty1 = math.min(ty0 + 1, _tilesY - 1);
      final wy = fy - ty0;
      for (var x = 0; x < stripWidth; x++) {
        final i = y * stripWidth + x;
        if (weights[i] <= 0.05) continue;
        final fx = ((x + 0.5) / tileWidth - 0.5)
            .clamp(0.0, _tilesX - 1.0)
            .toDouble();
        final tx0 = fx.floor();
        final tx1 = math.min(tx0 + 1, _tilesX - 1);
        final wx = fx - tx0;
        final binF = (values[i] * (bins - 1) / 255)
            .clamp(0.0, bins - 1.0)
            .toDouble();
        final b0 = binF.floor();
        final b1 = math.min(b0 + 1, bins - 1);
        final wb = binF - b0;
        double at(int txIndex, int tyIndex) {
          final lut = luts[tyIndex * _tilesX + txIndex];
          return lut[b0] + (lut[b1] - lut[b0]) * wb;
        }

        final top = at(tx0, ty0) * (1 - wx) + at(tx1, ty0) * wx;
        final bottom = at(tx0, ty1) * (1 - wx) + at(tx1, ty1) * wx;
        output[i] = (top * (1 - wy) + bottom * wy).clamp(0.0, 255.0).toDouble();
      }
    }
    return output;
  }
}
