import '../models/processed_key_image.dart';

abstract class EmbeddingExtractor {
  String get pipelineId;

  int get dimensions;

  Future<void> initialize();

  Future<List<double>> embed(ProcessedKeyImage image);

  Future<void> dispose();
}
