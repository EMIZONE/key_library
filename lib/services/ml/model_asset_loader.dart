import 'dart:convert';

import 'package:flutter/services.dart';

import '../../domain/models/pipeline_manifest.dart';
import 'model_manifest_validator.dart';
import 'pipeline_config.dart';

class LoadedModelAsset {
  const LoadedModelAsset({required this.manifest, required this.modelBytes});

  final ModelManifest manifest;
  final Uint8List modelBytes;
}

class ModelAssetLoader {
  ModelAssetLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Future<LoadedModelAsset> load() async {
    final manifestData = await _bundle.load(PipelineContract.manifestAsset);
    final manifestBytes = manifestData.buffer.asUint8List(
      manifestData.offsetInBytes,
      manifestData.lengthInBytes,
    );
    final manifestJson = utf8.decode(manifestBytes);
    final modelData = await _bundle.load(PipelineContract.modelAsset);
    final modelBytes = modelData.buffer.asUint8List(
      modelData.offsetInBytes,
      modelData.lengthInBytes,
    );
    final manifest = ModelManifestValidator.validate(
      manifestJson: manifestJson,
      modelBytes: modelBytes,
    );
    return LoadedModelAsset(manifest: manifest, modelBytes: modelBytes);
  }
}
