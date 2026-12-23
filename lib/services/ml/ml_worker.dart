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

class _CachedWorkerImage {
  const _CachedWorkerImage({
    required this.width,
    required this.height,
    required this.rgb,
    required this.mask,
    required this.spineSide,
  });

  final int width;
  final int height;
  final Uint8List rgb;
  final Uint8List mask;
  final KeySpineSide spineSide;
}

/// Reads a byte buffer sent either zero-copy ([TransferableTypedData]) or as
/// a plain typed list.
Uint8List _workerBytes(Object? value) {
  if (value is TransferableTypedData) {
    return value.materialize().asUint8List();
  }
  if (value is Uint8List) return value;
  return Uint8List.fromList(normalizeByteList(value));
}

/// Sends a byte buffer to the main isolate without copying it again.
Object _workerTransfer(Uint8List bytes) =>
    TransferableTypedData.fromList(<Uint8List>[bytes]);

void keyMlWorkerMain(List<Object?> args) {
  final mainSendPort = args[0] as SendPort;
  final workerPort = ReceivePort();
  // Last preprocessed images, keyed by the token handed to the main isolate.
  // The descriptor extractor reuses them instead of receiving rgb and mask
  // again (and without re-running the channel analysis).
  final cachedImages = <int, _CachedWorkerImage>{};
  var nextCacheToken = 1;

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

  // Both active pipelines build their descriptors deterministically from key
  // geometry, so the worker is ready as soon as its port is open.
  mainSendPort.send(<String, Object?>{
    'type': 'ready',
    'sendPort': workerPort.sendPort,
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
        final bytes = _workerBytes(payload['jpeg']);
        final region = CaptureRegion.fromJson(payload['region']);
        final outcome = const KeyImagePreprocessor().processBytes(
          bytes,
          region: region,
        );
        if (outcome is PreprocessSuccess) {
          final token = nextCacheToken++;
          cachedImages[token] = _CachedWorkerImage(
            width: outcome.image.width,
            height: outcome.image.height,
            rgb: outcome.image.rgb,
            mask: outcome.image.mask,
            spineSide: outcome.image.spineSide,
          );
          while (cachedImages.length > 2) {
            cachedImages.remove(cachedImages.keys.first);
          }
          sendOk(<String, Object?>{
            'success': true,
            'width': outcome.image.width,
            'height': outcome.image.height,
            'rgb': _workerTransfer(outcome.image.rgb),
            'mask': _workerTransfer(outcome.image.mask),
            'thumbnailJpeg': _workerTransfer(
              outcome.thumbnailJpeg ?? Uint8List(0),
            ),
            'diagnosticJpeg': _workerTransfer(
              outcome.diagnosticJpeg ?? Uint8List(0),
            ),
            'originalJpeg': _workerTransfer(
              outcome.originalJpeg ?? Uint8List(0),
            ),
            'originalWidth': outcome.originalWidth,
            'originalHeight': outcome.originalHeight,
            'spineSide': outcome.image.spineSide.name,
            'token': token,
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
        final bytes = _workerBytes(payload['jpeg']);
        final region = CaptureRegion.fromJson(payload['region']);
        final outcome = const DimpleEngine().processJpeg(bytes, region: region);
        if (outcome.success) {
          final rgb = outcome.rgb!;
          final mask = outcome.mask!;
          final token = nextCacheToken++;
          cachedImages[token] = _CachedWorkerImage(
            width: PipelineContract.dimpleFaceSize,
            height: PipelineContract.dimpleFaceSize,
            rgb: rgb,
            mask: mask,
            spineSide: KeySpineSide.none,
          );
          while (cachedImages.length > 2) {
            cachedImages.remove(cachedImages.keys.first);
          }
          sendOk(<String, Object?>{
            'success': true,
            'width': PipelineContract.dimpleFaceSize,
            'height': PipelineContract.dimpleFaceSize,
            'rgb': _workerTransfer(rgb),
            'mask': _workerTransfer(mask),
            'thumbnailJpeg': _workerTransfer(
              outcome.thumbnailJpeg ?? Uint8List(0),
            ),
            'diagnosticJpeg': _workerTransfer(
              outcome.diagnosticJpeg ?? Uint8List(0),
            ),
            'originalJpeg': _workerTransfer(
              outcome.originalJpeg ?? Uint8List(0),
            ),
            'originalWidth': outcome.originalWidth,
            'originalHeight': outcome.originalHeight,
            'token': token,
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
        final token = payload['token'];
        final cached = token is int ? cachedImages[token] : null;
        final int width;
        final int height;
        final Uint8List rgb;
        final Uint8List mask;
        if (cached != null) {
          width = cached.width;
          height = cached.height;
          rgb = cached.rgb;
          mask = cached.mask;
        } else {
          width = payload['width'] as int? ?? 0;
          height = payload['height'] as int? ?? 0;
          rgb = _workerBytes(payload['rgb']);
          mask = _workerBytes(payload['mask']);
        }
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
        final vector = DimpleEngine.descriptorFromFace(rgb, mask);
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
        final token = payload['token'];
        final cached = token is int ? cachedImages[token] : null;
        final int width;
        final int height;
        final Uint8List rgb;
        final Uint8List mask;
        final KeySpineSide spineSide;
        if (cached != null) {
          width = cached.width;
          height = cached.height;
          rgb = cached.rgb;
          mask = cached.mask;
          spineSide = cached.spineSide;
        } else {
          width = payload['width'] as int? ?? 0;
          height = payload['height'] as int? ?? 0;
          rgb = _workerBytes(payload['rgb']);
          mask = _workerBytes(payload['mask']);
          KeySpineSide parsedSpine;
          try {
            parsedSpine = KeySpineSide.values.byName(
              payload['spineSide'] as String? ?? KeySpineSide.none.name,
            );
          } on ArgumentError {
            parsedSpine = KeySpineSide.none;
          }
          spineSide = parsedSpine;
        }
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
        final image = ProcessedKeyImage(
          width: width,
          height: height,
          rgb: rgb,
          mask: mask,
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
