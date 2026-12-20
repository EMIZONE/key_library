import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/matching/reference_matcher.dart';
import 'package:offline_key_identifier/services/matching/similarity_calibration.dart';

void main() {
  test('teeth calibration spreads the useful raw band into 0-100%', () {
    final close = strictSimilarity(0.98);
    final different = strictSimilarity(0.80);
    expect(close, closeTo(1.0, 1e-12));
    expect(
      different,
      closeTo((0.80 - floorRaw) / (ceilingRaw - floorRaw), 1e-12),
    );
    expect(close - different, greaterThan(0.35));
    expect(strictSimilarity(floorRaw), 0.0);
    expect(strictSimilarity(0.52), 0.0);
    expect(strictSimilarity(0.70), closeTo(0.18 / 0.46, 1e-12));
    expect(strictSimilarity(1.0), 1.0);
    expect(strictSimilarity(0.0), 0.0);
    expect(strictSimilarity(-0.2), 0.0);
    expect(strictSimilarity(double.nan), 0.0);
  });

  test('reference matcher applies the transformation consistently', () {
    const matcher = ReferenceMatcher(similarityTransform: strictSimilarity);
    final result = matcher.match(
      query: const <double>[1, 0, 0],
      centroid: const <double>[0.8, 0.6, 0],
      references: const <List<double>>[
        <double>[0.8, 0.6, 0],
      ],
    );
    expect(result.score, closeTo(strictSimilarity(0.8), 1e-12));
    expect(
      result.evidence.references.single.similarity,
      closeTo(strictSimilarity(0.8), 1e-12),
    );
    expect(
      result.evidence.centroidSimilarity,
      closeTo(strictSimilarity(0.8), 1e-12),
    );
  });
}
