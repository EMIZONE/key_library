import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/ports/vector_scorer.dart';
import 'package:offline_key_identifier/services/matching/cosine_ranker.dart';

void main() {
  group('cosine ranking', () {
    test('computes dot product of unit vectors', () {
      expect(
        cosineFromUnitVectors(<double>[1, 0], <double>[1, 0]),
        closeTo(1.0, 1e-12),
      );
      expect(
        cosineFromUnitVectors(<double>[1, 0], <double>[0, 1]),
        closeTo(0.0, 1e-12),
      );
      expect(
        cosineFromUnitVectors(<double>[1, 0], <double>[-1, 0]),
        closeTo(-1.0, 1e-12),
      );
    });

    test('rejects dimension mismatches', () {
      expect(
        () => cosineFromUnitVectors(<double>[1, 0], <double>[1, 0, 0]),
        throwsArgumentError,
      );
    });

    test('sorts by descending score then ascending profile id', () {
      final batch = <IdVector>[
        const IdVector(id: 9, vector: <double>[1, 0]),
        const IdVector(id: 2, vector: <double>[1, 0]),
        const IdVector(id: 5, vector: <double>[0.6, 0.8]),
      ];
      final result = topKInBatch(query: <double>[1, 0], batch: batch, topK: 3);
      expect(result.map((item) => item.profileId).toList(), <int>[2, 9, 5]);
      expect(result[2].score, closeTo(0.6, 1e-12));
    });

    test('merges batch top-K deterministically', () {
      final merged = mergeTopK(
        batches: <List<ScoredVector>>[
          const <ScoredVector>[
            ScoredVector(profileId: 4, score: 0.9),
            ScoredVector(profileId: 1, score: 0.5),
          ],
          const <ScoredVector>[
            ScoredVector(profileId: 2, score: 0.9),
            ScoredVector(profileId: 3, score: 0.7),
          ],
        ],
        topK: 3,
      );
      expect(merged.map((item) => item.profileId).toList(), <int>[2, 4, 3]);
    });
  });
}
