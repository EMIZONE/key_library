import '../../domain/ports/vector_scorer.dart';
import 'ml_worker_client.dart';

class WorkerVectorScorer implements VectorScorer {
  const WorkerVectorScorer(this._client);

  final MlWorkerClient _client;

  @override
  Future<List<ScoredVector>> scoreBatch({
    required List<double> query,
    required List<IdVector> batch,
    required int topK,
  }) {
    return _client.score(query: query, batch: batch, topK: topK);
  }
}
