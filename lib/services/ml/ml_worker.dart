import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import '../../domain/models/capture_region.dart';
import '../../domain/models/processed_key_image.dart';
import '../../domain/ports/image_preprocessor.dart';
import '../../domain/ports/vector_scorer.dart';
import '../matching/cosine_ranker.dart';
import 'dimple/dimple_engine.dart';
import 'key_image_preprocessor.dart';
import 'pipeline_config.dart';
import 'teeth_profile_extractor.dart';
import 'worker_protocol.dart';

void keyMlWorkerMain(List<Object?> args) {
  final mainSendPort = args[0] as SendPort;
  final workerPort = ReceivePort();

  // Forward worker diagnostics to the main isolate so they pass through the
  // same debug printer (logcat plus the persistent rotating debug log).
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message == null) return;
    try {
      mainSendPort.send(<String, Object?>{'type': 'log', 'message': message});
    } on Object {
      // The main isolate may already be shutting down.
    }
  };

  // The active pipeline builds its descriptor deterministically from teeth
  // geometry. No LiteRT interpreter is created or required here; the bundled
  // neural model is validated separately by its asset contract tests and can
  // be reintroduced as an explicit engine choice later.
  mainSendPort.send(<String, Object?>{
    'type': 'ready',
    'sendPort': workerPort.sendPort,
    'modelAvailable': true,
    'modelError': null,
  });

  workerPort.listen((Object? raw) async {
    if (raw is! Map) return;
    final message = Map<Object?, Object?>.from(raw);
    final id = message['id'] as int?;
    final type = message['type'] as String?;
    final payload = message['payload'] is Map
        ? Map<Object?, Object?>.from(message['payload'] as Map)
        : const <Object?, Object?>{};

    void sendOk(Map<String, Object?> fields) {
      mainSendPort.send(<String, Object?>{'id': id, 'ok': true, ...fields});
    }

    void sendError(String code, String text) {
      mainSendPort.send(<String, Object?>{
        'id': id,
        'ok': false,
        'code': code,
        'message': text,
      });
    }

    try {
      if (type == 'shutdown') {
        sendOk(const <String, Object?>{});
        workerPort.close();
        return;
      }
      if (type == 'preprocess') {
        final bytes = Uint8List.fromList(normalizeByteList(payload['jpeg']));
        final region = CaptureRegion.fromJson(payload['region']);
        final outcome = const KeyImagePreprocessor().processBytes(
          bytes,
          region: region,
        );
        if (outcome is PreprocessSuccess) {
          sendOk(<String, Object?>{
            'success': true,
            'width': outcome.image.width,
            'height': outcome.image.height,
            'rgb': outcome.image.rgb,
            'mask': outcome.image.mask,
            'thumbnailJpeg': outcome.thumbnailJpeg ?? Uint8List(0),
            'diagnosticJpeg': outcome.diagnosticJpeg ?? Uint8List(0),
            'spineSide': outcome.image.spineSide.name,
          });
        } else if (outcome is PreprocessFailure) {
          sendOk(<String, Object?>{
            'success': false,
            'issues': outcome.quality.issues
                .map((issue) => issue.name)
                .toList(growable: false),
          });
        } else {
          sendError('internal', 'Unexpected preprocessing outcome.');
        }
        return;
      }
      if (type == 'preprocessDimple') {
        final bytes = Uint8List.fromList(normalizeByteList(payload['jpeg']));
        final region = CaptureRegion.fromJson(payload['region']);
        final outcome = const DimpleEngine().processJpeg(bytes, region: region);
        if (outcome.success) {
          sendOk(<String, Object?>{
            'success': true,
            'width': PipelineContract.dimpleFaceSize,
            'height': PipelineContract.dimpleFaceSize,
            'rgb': outcome.rgb!,
            'mask': outcome.mask!,
            'thumbnailJpeg': outcome.thumbnailJpeg ?? Uint8List(0),
            'diagnosticJpeg': outcome.diagnosticJpeg ?? Uint8List(0),
          });
        } else {
          sendOk(<String, Object?>{
            'success': false,
            'issues': outcome.issues
                .map((issue) => issue.name)
                .toList(growable: false),
          });
        }
        return;
      }
      if (type == 'embedDimple') {
        final width = payload['width'] as int? ?? 0;
        final height = payload['height'] as int? ?? 0;
        final rgb = normalizeByteList(payload['rgb']);
        final mask = normalizeByteList(payload['mask']);
        const faceSize = PipelineContract.dimpleFaceSize;
        if (width != faceSize ||
            height != faceSize ||
            rgb.length != width * height * 3 ||
            mask.length != width * height) {
          sendError(
            'degenerateEmbedding',
            'Processed dimple face does not match the input size.',
          );
          return;
        }
        final vector = DimpleEngine.descriptorFromFace(
          Uint8List.fromList(rgb),
          Uint8List.fromList(mask),
        );
        if (vector == null) {
          sendError(
            'degenerateEmbedding',
            'No dimples were detected on this face.',
          );
          return;
        }
        sendOk(<String, Object?>{'vector': Float64List.fromList(vector)});
        return;
      }
      if (type == 'embed') {
        final width = payload['width'] as int? ?? 0;
        final height = payload['height'] as int? ?? 0;
        final rgb = normalizeByteList(payload['rgb']);
        final mask = normalizeByteList(payload['mask']);
        final bladeSize = PipelineContract.bladeInputSize;
        if (width != bladeSize ||
            height != bladeSize ||
            rgb.length != width * height * 3 ||
            mask.length != width * height) {
          sendError(
            'degenerateEmbedding',
            'Processed image does not match the blade input size.',
          );
          return;
        }
        KeySpineSide spineSide;
        try {
          spineSide = KeySpineSide.values.byName(
            payload['spineSide'] as String? ?? KeySpineSide.none.name,
          );
        } on ArgumentError {
          spineSide = KeySpineSide.none;
        }
        final image = ProcessedKeyImage(
          width: width,
          height: height,
          rgb: Uint8List.fromList(rgb),
          mask: Uint8List.fromList(mask),
          spineSide: spineSide,
        );
        final List<double> profile;
        try {
          profile = const TeethProfileExtractor(
            columns: PipelineContract.teethProfileColumns,
          ).extract(image);
        } on Object catch (error) {
          sendError('degenerateEmbedding', 'Teeth profile failed: $error');
          return;
        }
        if (profile.length != PipelineContract.dimensions) {
          sendError(
            'degenerateEmbedding',
            'Teeth profile dimensions do not match the pipeline.',
          );
          return;
        }
        sendOk(<String, Object?>{'vector': Float64List.fromList(profile)});
        return;
      }
      if (type == 'score') {
        final queryRaw = payload['query'];
        final batchRaw = payload['batch'];
        final topK = payload['topK'] as int? ?? 0;
        if (queryRaw is! List || batchRaw is! List || topK <= 0) {
          sendError('badRequest', 'Invalid scoring request.');
          return;
        }
        final query = <double>[
          for (final value in queryRaw) (value as num).toDouble(),
        ];
        final batch = <IdVector>[];
        for (final entry in batchRaw) {
          final item = Map<Object?, Object?>.from(entry as Map);
          final profileId = item['id'] as int;
          final vectorRaw = item['vector'] as List;
          final vector = <double>[
            for (final value in vectorRaw) (value as num).toDouble(),
          ];
          if (vector.length != query.length) {
            sendError('badRequest', 'Vector dimensions differ in score batch.');
            return;
          }
          batch.add(IdVector(id: profileId, vector: vector));
        }
        final scored = topKInBatch(query: query, batch: batch, topK: topK);
        sendOk(<String, Object?>{
          'ids': scored.map((item) => item.profileId).toList(growable: false),
          'scores': Float64List.fromList(
            scored.map((item) => item.score).toList(growable: false),
          ),
        });
        return;
      }
      sendError('badRequest', 'Unknown worker request: $type');
    } on Object catch (error) {
      if (id != null) sendError('internal', error.toString());
    }
  });
}
