// Offline evaluation of the dimple-key channel descriptor on real photos.
//
// Expected layout:
//   samples/puntos/llave_A/01.jpg
//   samples/puntos/llave_A/02.jpg
//   samples/puntos/llave_B/01.jpg
//   ...
//
// Run from the project root with:
//   flutter test tool/dimple_eval.dart --reporter expanded
//
// Every folder inside samples/puntos is treated as a different key. The tool
// prints the raw and displayed similarity for every pair of photos, the
// same-key vs different-key separation, and a suggested calibration so
// floorRaw/ceilingRaw in similarity_calibration.dart can be adjusted with
// real data instead of guesses. Original camera photos are best; the 384 px
// thumbnails stored by the app are too small for reliable calibration.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/matching/dimple_comparator.dart';
import 'package:offline_key_identifier/services/matching/similarity_calibration.dart';
import 'package:offline_key_identifier/services/ml/dimple/dimple_channel_descriptor.dart';
import 'package:offline_key_identifier/services/ml/dimple/dimple_engine.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

class _Sample {
  _Sample(this.label, this.descriptor, this.band, this.fromLines, this.edge);

  final String label;
  final List<double> descriptor;
  final String band;
  final bool fromLines;
  final double edge;
}

String _pct(double raw) =>
    '${(dimpleSimilarity(raw) * 100).round().toString().padLeft(3)} %';

double _median(List<double> values) {
  if (values.isEmpty) return 0;
  final sorted = <double>[...values]..sort();
  final middle = sorted.length ~/ 2;
  if (sorted.length.isOdd) return sorted[middle];
  return (sorted[middle - 1] + sorted[middle]) / 2;
}

void main() {
  test('evalúa las fotos de samples/puntos con el descriptor de canal', () {
    print(
      'Pipeline: ${PipelineContract.dimplePipelineId} '
      '(${PipelineContract.dimplePreprocessingVersion})',
    );
    final root = Directory('samples/puntos');
    if (!root.existsSync()) {
      print(
        'No existe samples/puntos/. Guarda fotos originales de 2–3 llaves en '
        'samples/puntos/llave_A/, samples/puntos/llave_B/, ... (3–4 por '
        'llave, con y sin flash) y vuelve a ejecutar este análisis.',
      );
      return;
    }
    const engine = DimpleEngine();
    const comparator = DimpleComparator();
    final keyDirectories = root.listSync().whereType<Directory>().toList(
      growable: false,
    )..sort((a, b) => a.path.compareTo(b.path));
    final samplesByKey = <String, List<_Sample>>{};
    for (final directory in keyDirectories) {
      final key = directory.uri.pathSegments.where((s) => s.isNotEmpty).last;
      final files =
          directory
              .listSync()
              .whereType<File>()
              .where((file) {
                final lower = file.path.toLowerCase();
                return lower.endsWith('.jpg') ||
                    lower.endsWith('.jpeg') ||
                    lower.endsWith('.png');
              })
              .toList(growable: false)
            ..sort((a, b) => a.path.compareTo(b.path));
      if (files.isEmpty) continue;
      final samples = <_Sample>[];
      for (final file in files) {
        final name = file.uri.pathSegments.last;
        final result = engine.processJpeg(file.readAsBytesSync());
        if (!result.success) {
          print('$key/$name: descartada (${result.issues.join(', ')})');
          continue;
        }
        final analysis = DimpleChannelDescriptor.analyze(
          result.rgb!,
          result.mask!,
          DimpleEngine.faceSize,
        );
        if (analysis == null) {
          print('$key/$name: sin canal utilizable');
          continue;
        }
        final band =
            '${analysis.band.leftFraction.toStringAsFixed(2)}-'
            '${analysis.band.rightFraction.toStringAsFixed(2)}';
        print(
          '$key/$name: puntos=${result.points.length} banda=$band '
          'lineas=${analysis.band.fromLines} '
          'borde=${analysis.edgeEnergy.toStringAsFixed(2)}',
        );
        samples.add(
          _Sample(
            '$key/$name',
            analysis.descriptor,
            band,
            analysis.band.fromLines,
            analysis.edgeEnergy,
          ),
        );
      }
      if (samples.isNotEmpty) samplesByKey[key] = samples;
    }
    if (samplesByKey.isEmpty) {
      print(
        'No hay fotos válidas en samples/puntos/. Usa subcarpetas por llave '
        '(llave_A, llave_B, ...) con fotos originales de la cámara.',
      );
      return;
    }
    print('\n--- Misma llave (raw / % mostrado) ---');
    final same = <double>[];
    for (final entry in samplesByKey.entries) {
      final samples = entry.value;
      for (var i = 0; i < samples.length; i++) {
        for (var j = i + 1; j < samples.length; j++) {
          final raw = comparator
              .compare(samples[i].descriptor, samples[j].descriptor)
              .similarity;
          same.add(raw);
          print(
            '${samples[i].label} vs ${samples[j].label}: '
            '${raw.toStringAsFixed(3)} / ${_pct(raw)}',
          );
        }
      }
    }
    print('\n--- Llaves distintas (raw / % mostrado) ---');
    final keys = samplesByKey.keys.toList(growable: false);
    final cross = <double>[];
    for (var a = 0; a < keys.length; a++) {
      for (var b = a + 1; b < keys.length; b++) {
        for (final first in samplesByKey[keys[a]]!) {
          for (final second in samplesByKey[keys[b]]!) {
            final raw = comparator
                .compare(first.descriptor, second.descriptor)
                .similarity;
            cross.add(raw);
            print(
              '${first.label} vs ${second.label}: '
              '${raw.toStringAsFixed(3)} / ${_pct(raw)}',
            );
          }
        }
      }
    }
    if (same.isEmpty) {
      print('\nHacen falta al menos 2 fotos válidas por llave para comparar.');
    }
    if (same.isNotEmpty) {
      final sameMin = same.reduce(math.min);
      final sameMax = same.reduce(math.max);
      print(
        '\nMisma llave: min=${sameMin.toStringAsFixed(3)} '
        'mediana=${_median(same).toStringAsFixed(3)} '
        'max=${sameMax.toStringAsFixed(3)} (${same.length} pares)',
      );
    }
    if (cross.isNotEmpty) {
      final crossMax = cross.reduce(math.max);
      print(
        'Llaves distintas: max=${crossMax.toStringAsFixed(3)} '
        'mediana=${_median(cross).toStringAsFixed(3)} '
        '(${cross.length} pares)',
      );
    }
    if (same.isNotEmpty && cross.isNotEmpty) {
      final sameMin = same.reduce(math.min);
      final crossMax = cross.reduce(math.max);
      final floor = (crossMax + 0.05).clamp(0.0, 0.9).toDouble();
      final ceiling = sameMin.clamp(floor + 0.1, 1.0).toDouble();
      print(
        'Sugerencia provisional: floor≈${floor.toStringAsFixed(2)} '
        'ceiling≈${ceiling.toStringAsFixed(2)} '
        '(${sameMin > crossMax ? 'separable' : 'solapamiento: revisar fotos'})',
      );
    }
  });
}
