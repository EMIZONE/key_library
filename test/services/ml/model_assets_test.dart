import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_litert/flutter_litert.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/vector_math.dart';
import 'package:offline_key_identifier/services/ml/model_asset_loader.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';
import 'package:path/path.dart' as p;

/// On Windows the LiteRT DLLs sit in the package, not on the test PATH.
void _preloadWindowsLiteRt() {
  if (!Platform.isWindows) return;
  final config =
      jsonDecode(
            File(
              p.join('.dart_tool', 'package_config.json'),
            ).readAsStringSync(),
          )
          as Map<String, dynamic>;
  final packages = config['packages'] as List<dynamic>;
  final entry = packages.cast<Map<String, dynamic>>().firstWhere(
    (item) => item['name'] == 'flutter_litert',
  );
  final rootUri = Uri.parse(entry['rootUri'] as String);
  final root = rootUri.scheme == 'file'
      ? rootUri.toFilePath()
      : Directory.current.uri.resolveUri(rootUri).toFilePath();
  final windowsDir = p.join(root, 'windows');
  DynamicLibrary.open(p.join(windowsDir, 'libLiteRt.dll'));
  DynamicLibrary.open(p.join(windowsDir, 'libtensorflowlite_c-win.dll'));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('bundled embedding model matches its manifest and pipeline', () async {
    final loaded = await ModelAssetLoader().load();
    expect(loaded.manifest.isExportComplete, isTrue);
    expect(loaded.manifest.status, 'exported');
    expect(loaded.manifest.pipelineId, NeuralModelContract.pipelineId);
    expect(loaded.manifest.dimensions, NeuralModelContract.dimensions);
    expect(loaded.modelBytes.length, greaterThan(1000000));
  });

  test(
    'bundled embedding model runs in LiteRT with the expected tensors',
    () async {
      _preloadWindowsLiteRt();
      final loaded = await ModelAssetLoader().load();
      final interpreter = Interpreter.fromBuffer(
        Uint8List.fromList(loaded.modelBytes),
      );
      addTearDown(interpreter.close);

      final input = interpreter.getInputTensor(0);
      final output = interpreter.getOutputTensor(0);
      expect(input.shape, <int>[1, 224, 224, 3]);
      expect(input.type, TensorType.float32);
      expect(output.shape, <int>[1, 576]);
      expect(output.type, TensorType.float32);

      final inputData = Float32List(224 * 224 * 3);
      for (var i = 0; i < inputData.length; i++) {
        inputData[i] = (i % 256).toDouble();
      }
      final outputData = Float32List(576);
      interpreter.run(inputData, outputData);

      expect(hasOnlyFiniteValues(outputData), isTrue);
      expect(l2Norm(outputData), greaterThan(1e-6));
      expect(isUnitNorm(outputData), isFalse);
      final normalized = normalizeVectorOrThrow(outputData);
      expect(isUnitNorm(normalized), isTrue);
    },
    skip: Platform.isWindows
        ? false
        : 'The native test loader is configured for Windows DLL lookup.',
  );
}
