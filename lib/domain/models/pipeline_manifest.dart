class TensorContract {
  const TensorContract({
    required this.name,
    required this.shape,
    required this.dtype,
  });

  final String name;
  final List<int> shape;
  final String dtype;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'shape': shape,
    'dtype': dtype,
  };

  factory TensorContract.fromJson(Map<String, dynamic> json) {
    final shapeRaw = json['shape'];
    if (shapeRaw is! List) {
      throw const FormatException('Tensor shape must be a list.');
    }
    final shape = shapeRaw
        .map((dynamic v) {
          if (v is! int) {
            throw const FormatException(
              'Tensor shape entries must be integers.',
            );
          }
          return v;
        })
        .toList(growable: false);
    return TensorContract(
      name: json['name'] as String? ?? '',
      shape: shape,
      dtype: json['dtype'] as String? ?? '',
    );
  }

  bool matches(TensorContract other) {
    if (name != other.name || dtype != other.dtype) return false;
    if (shape.length != other.shape.length) return false;
    for (var i = 0; i < shape.length; i++) {
      if (shape[i] != other.shape[i]) return false;
    }
    return true;
  }
}

class ModelManifest {
  const ModelManifest({
    required this.schemaVersion,
    required this.status,
    required this.pipelineId,
    required this.preprocessingVersion,
    required this.modelAsset,
    required this.weights,
    required this.provenance,
    required this.exportCommand,
    required this.assetSha256,
    required this.input,
    required this.output,
    required this.preprocessing,
  });

  final int schemaVersion;
  final String status;
  final String pipelineId;
  final String preprocessingVersion;
  final String modelAsset;
  final String weights;
  final String provenance;
  final String exportCommand;
  final String assetSha256;
  final TensorContract input;
  final TensorContract output;
  final Map<String, dynamic> preprocessing;

  bool get isExportComplete =>
      status == 'exported' && assetSha256.trim().isNotEmpty;

  factory ModelManifest.fromJson(Map<String, dynamic> json) {
    final input = json['input'];
    final output = json['output'];
    if (input is! Map<String, dynamic> || output is! Map<String, dynamic>) {
      throw const FormatException('Manifest input/output must be objects.');
    }
    final preprocessing = json['preprocessing'];
    return ModelManifest(
      schemaVersion: json['schemaVersion'] as int? ?? 0,
      status: json['status'] as String? ?? '',
      pipelineId: json['pipelineId'] as String? ?? '',
      preprocessingVersion: json['preprocessingVersion'] as String? ?? '',
      modelAsset: json['modelAsset'] as String? ?? '',
      weights: json['weights'] as String? ?? '',
      provenance: json['provenance'] as String? ?? '',
      exportCommand: json['exportCommand'] as String? ?? '',
      assetSha256: json['assetSha256'] as String? ?? '',
      input: TensorContract.fromJson(input),
      output: TensorContract.fromJson(output),
      preprocessing: preprocessing is Map<String, dynamic>
          ? Map<String, dynamic>.unmodifiable(preprocessing)
          : const <String, dynamic>{},
    );
  }

  int get dimensions {
    if (output.shape.isEmpty) return 0;
    return output.shape.last;
  }
}
