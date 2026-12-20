class IdVector {
  const IdVector({required this.id, required this.vector});

  final int id;
  final List<double> vector;
}

class ScoredVector {
  const ScoredVector({required this.profileId, required this.score});

  final int profileId;
  final double score;

  @override
  String toString() => 'ScoredVector($profileId, ${score.toStringAsFixed(4)})';
}

abstract class VectorScorer {
  Future<List<ScoredVector>> scoreBatch({
    required List<double> query,
    required List<IdVector> batch,
    required int topK,
  });
}
