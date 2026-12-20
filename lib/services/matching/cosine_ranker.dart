import '../../domain/models/vector_math.dart';
import '../../domain/ports/vector_scorer.dart';

export '../../domain/models/vector_math.dart'
    show cosineFromUnitVectors, dotProduct;

int compareScoredVectors(ScoredVector a, ScoredVector b) {
  final byScore = b.score.compareTo(a.score);
  if (byScore != 0) return byScore;
  return a.profileId.compareTo(b.profileId);
}

List<ScoredVector> topKInBatch({
  required List<double> query,
  required List<IdVector> batch,
  required int topK,
}) {
  if (topK <= 0 || batch.isEmpty) return const <ScoredVector>[];
  final scored = List<ScoredVector>.generate(batch.length, (index) {
    final item = batch[index];
    return ScoredVector(
      profileId: item.id,
      score: cosineFromUnitVectors(query, item.vector),
    );
  });
  scored.sort(compareScoredVectors);
  if (scored.length <= topK) return scored;
  return scored.sublist(0, topK);
}

List<ScoredVector> mergeTopK({
  required Iterable<List<ScoredVector>> batches,
  required int topK,
}) {
  if (topK <= 0) return const <ScoredVector>[];
  final bestById = <int, ScoredVector>{};
  for (final batch in batches) {
    for (final candidate in batch) {
      final existing = bestById[candidate.profileId];
      if (existing == null || compareScoredVectors(candidate, existing) < 0) {
        bestById[candidate.profileId] = candidate;
      }
    }
  }
  final merged = bestById.values.toList()..sort(compareScoredVectors);
  if (merged.length <= topK) return merged;
  return merged.sublist(0, topK);
}
