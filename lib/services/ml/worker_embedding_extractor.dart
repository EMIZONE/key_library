import '../../domain/models/processed_key_image.dart';
import '../../domain/ports/embedding_extractor.dart';
import 'ml_worker_client.dart';
import 'pipeline_config.dart';
import 'worker_protocol.dart';

class WorkerEmbeddingExtractor implements EmbeddingExtractor {
  WorkerEmbeddingExtractor(this._client);

  final MlWorkerClient _client;

  @override
  String get pipelineId => PipelineContract.pipelineId;

  @override
  int get dimensions => PipelineContract.dimensions;

  @override
  Future<void> initialize() => _client.initialize();

  @override
  Future<List<double>> embed(ProcessedKeyImage image) async {
    try {
      return await _client.embed(image);
    } on WorkerException catch (error) {
      throw StateError(error.message);
    }
  }

  @override
  Future<void> dispose() async {}
}
