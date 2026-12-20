import 'dart:convert';
import 'dart:typed_data';

import '../../domain/models/pipeline_manifest.dart';
import 'pipeline_config.dart';
import 'sha256.dart';

class ModelAssetException implements Exception {
  const ModelAssetException(this.message);

  final String message;

  @override
  String toString() => 'ModelAssetException: $message';
}

class ModelManifestValidator {
  const ModelManifestValidator._();

  static ModelManifest validate({
    required String manifestJson,
    required Uint8List modelBytes,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(manifestJson);
    } on FormatException catch (error) {
      throw ModelAssetException('Manifest is not valid JSON: ${error.message}');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ModelAssetException('Manifest root must be a JSON object.');
    }

    final ModelManifest manifest;
    try {
      manifest = ModelManifest.fromJson(decoded);
    } on Object catch (error) {
      throw ModelAssetException('Manifest is malformed: $error');
    }

    if (manifest.schemaVersion != 1) {
      throw ModelAssetException(
        'Unsupported manifest schema ${manifest.schemaVersion}.',
      );
    }
    if (!manifest.isExportComplete) {
      throw const ModelAssetException(
        'The bundled embedding model has not been exported.',
      );
    }
    if (manifest.pipelineId != NeuralModelContract.pipelineId) {
      throw const ModelAssetException('Manifest pipeline ID does not match.');
    }
    if (manifest.preprocessingVersion !=
        NeuralModelContract.preprocessingVersion) {
      throw const ModelAssetException(
        'Manifest preprocessing version does not match.',
      );
    }
    if (manifest.modelAsset != PipelineContract.modelAsset) {
      throw const ModelAssetException(
        'Manifest model asset path does not match.',
      );
    }
    if (!manifest.input.matches(NeuralModelContract.expectedInput)) {
      throw const ModelAssetException(
        'Manifest input tensor contract is invalid.',
      );
    }
    if (!manifest.output.matches(NeuralModelContract.expectedOutput)) {
      throw const ModelAssetException(
        'Manifest output tensor contract is invalid.',
      );
    }
    _validateInputDescription(decoded['input']);
    _validatePreprocessing(manifest, decoded['preprocessing']);
    _validateModelBytes(modelBytes);

    final expectedHash = manifest.assetSha256.trim().toLowerCase();
    final actualHash = sha256Hex(modelBytes);
    if (expectedHash != actualHash) {
      throw const ModelAssetException(
        'Bundled model SHA-256 does not match the manifest.',
      );
    }
    return manifest;
  }

  static void _validateInputDescription(Object? input) {
    if (input is! Map<String, dynamic>) {
      throw const ModelAssetException('Manifest input description is missing.');
    }
    if (input['layout'] != 'NHWC' ||
        input['colorspace'] != 'RGB' ||
        input['range'] is! List ||
        (input['range'] as List).length != 2 ||
        (input['range'] as List)[0] != 0 ||
        (input['range'] as List)[1] != 255) {
      throw const ModelAssetException(
        'Manifest input must declare RGB NHWC values from 0 to 255.',
      );
    }
  }

  static void _validatePreprocessing(
    ModelManifest manifest,
    Object? preprocessing,
  ) {
    if (preprocessing is! Map<String, dynamic>) {
      throw const ModelAssetException('Manifest preprocessing is missing.');
    }
    if (preprocessing['version'] != NeuralModelContract.preprocessingVersion ||
        preprocessing['analysisSize'] != NeuralModelContract.analysisSize ||
        preprocessing['bladeInputSize'] != NeuralModelContract.bladeInputSize ||
        preprocessing['guideCropFraction'] !=
            NeuralModelContract.guideCropFraction ||
        preprocessing['keyFrameFraction'] !=
            NeuralModelContract.keyFrameFraction ||
        preprocessing['teethProfileColumns'] !=
            NeuralModelContract.teethProfileColumns ||
        preprocessing['outputSize'] != PipelineContract.inputSize) {
      throw const ModelAssetException(
        'Manifest preprocessing settings do not match the pipeline contract.',
      );
    }
    final background = preprocessing['maskedBackgroundRgb'];
    if (background is! List ||
        background.length != 3 ||
        background[0] != NeuralModelContract.maskedBackgroundRgb[0] ||
        background[1] != NeuralModelContract.maskedBackgroundRgb[1] ||
        background[2] != NeuralModelContract.maskedBackgroundRgb[2]) {
      throw const ModelAssetException(
        'Manifest masked background color does not match.',
      );
    }
    if (manifest.dimensions != NeuralModelContract.dimensions) {
      throw const ModelAssetException(
        'Manifest embedding dimensions do not match.',
      );
    }
  }

  static void _validateModelBytes(Uint8List bytes) {
    if (bytes.length < 16) {
      throw const ModelAssetException('Model asset is empty or truncated.');
    }
    final identifier = String.fromCharCodes(bytes.sublist(4, 8));
    if (identifier != 'TFL3') {
      throw const ModelAssetException(
        'Model asset is not a TFLite flatbuffer.',
      );
    }
  }
}
