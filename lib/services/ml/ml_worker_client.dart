import 'dart:async';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;

import '../../domain/models/capture_quality.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/models/processed_key_image.dart';
import '../../domain/ports/vector_scorer.dart';
import 'ml_worker.dart';
import 'pipeline_config.dart';
import 'worker_protocol.dart';

class MlWorkerClient {
  MlWorkerClient();

  ReceivePort? _receivePort;
  Isolate? _isolate;
  SendPort? _workerSendPort;
  Future<MlWorkerStartResult>? _startFuture;
  Future<void> _queue = Future<void>.value();
  final Map<int, Completer<Map<String, Object?>>> _pending =
      <int, Completer<Map<String, Object?>>>{};
  int _nextRequestId = 1;
  bool _modelAvailable = false;
  String? _modelError;
  bool _disposed = false;

  bool get modelAvailable => _modelAvailable;

  String? get modelError => _modelError;

  Future<MlWorkerStartResult> initialize() => _ensureStarted();

  Future<MlWorkerStartResult> _ensureStarted() {
    if (_disposed) {
      return Future<MlWorkerStartResult>.error(
        StateError('ML worker has been disposed.'),
      );
    }
    return _startFuture ??= _startWorker();
  }

  Future<MlWorkerStartResult> _startWorker() async {
    final receivePort = ReceivePort();
    _receivePort = receivePort;
    final ready = Completer<MlWorkerStartResult>();
    receivePort.listen((Object? message) {
      _handleMessage(message, ready);
    });

    try {
      _isolate = await Isolate.spawn(
        keyMlWorkerMain,
        <Object?>[
          receivePort.sendPort,
          <String, Object?>{
            'engine': 'teethGeometry',
            'inputSize': PipelineContract.inputSize,
            'dimensions': PipelineContract.dimensions,
          },
        ],
        debugName: 'key_library_ml_worker',
        errorsAreFatal: false,
        onError: receivePort.sendPort,
        onExit: receivePort.sendPort,
      );
      final result = await ready.future;
      _modelAvailable = result.modelAvailable;
      _modelError = result.modelError;
      return result;
    } on Object {
      _startFuture = null;
      _isolate?.kill(priority: Isolate.immediate);
      _isolate = null;
      _receivePort?.close();
      _receivePort = null;
      _workerSendPort = null;
      rethrow;
    }
  }

  void _handleMessage(Object? raw, Completer<MlWorkerStartResult> ready) {
    if (raw == null) {
      final error = StateError('ML worker exited unexpectedly.');
      if (!ready.isCompleted) ready.completeError(error);
      _failPending(error);
      return;
    }
    if (raw is List) {
      final detail = raw.isNotEmpty ? raw.first : raw;
      final error = StateError('ML worker failed: $detail');
      if (!ready.isCompleted) ready.completeError(error);
      _failPending(error);
      return;
    }
    if (raw is! Map) return;
    final message = Map<Object?, Object?>.from(raw);
    if (message['type'] == 'log') {
      final text = message['message'];
      if (text is String) debugPrint(text);
      return;
    }
    if (message['type'] == 'ready') {
      _workerSendPort = message['sendPort'] as SendPort?;
      final result = MlWorkerStartResult(
        modelAvailable: message['modelAvailable'] == true,
        modelError: message['modelError'] as String?,
      );
      _modelAvailable = result.modelAvailable;
      _modelError = result.modelError;
      if (!ready.isCompleted) ready.complete(result);
      return;
    }
    final id = message['id'];
    if (id is int) {
      final completer = _pending.remove(id);
      if (completer != null && !completer.isCompleted) {
        completer.complete(Map<String, Object?>.from(message));
      }
    }
  }

  void _failPending(Object error) {
    final pending = _pending.values.toList(growable: false);
    _pending.clear();
    for (final completer in pending) {
      if (!completer.isCompleted) completer.completeError(error);
    }
  }

  Future<Map<String, Object?>> _request(
    String type,
    Map<String, Object?> payload,
  ) {
    if (_disposed) {
      return Future<Map<String, Object?>>.error(
        StateError('ML worker has been disposed.'),
      );
    }
    final result = Completer<Map<String, Object?>>();
    _queue = _queue.then((_) async {
      try {
        await _ensureStarted();
        final sendPort = _workerSendPort;
        if (sendPort == null) {
          throw StateError('ML worker is not ready.');
        }
        final id = _nextRequestId++;
        final response = Completer<Map<String, Object?>>();
        _pending[id] = response;
        sendPort.send(<String, Object?>{
          'id': id,
          'type': type,
          'payload': payload,
        });
        final message = await response.future;
        if (message['ok'] != true) {
          throw WorkerException(
            message['code'] as String? ?? 'workerError',
            message['message'] as String? ?? 'ML worker request failed.',
          );
        }
        result.complete(message);
      } on Object catch (error, stackTrace) {
        if (!result.isCompleted) result.completeError(error, stackTrace);
      }
    });
    return result.future;
  }

  Future<PreprocessWorkerResult> preprocess(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    final message = await _request('preprocess', <String, Object?>{
      'jpeg': jpegBytes,
      if (region != null && region.isUsable) 'region': region.toJson(),
    });
    if (message['success'] == true) {
      final width = message['width'] as int;
      final height = message['height'] as int;
      final rgb = Uint8List.fromList(normalizeByteList(message['rgb']));
      final mask = Uint8List.fromList(normalizeByteList(message['mask']));
      final thumbnailBytes = normalizeByteList(message['thumbnailJpeg']);
      final diagnosticBytes = normalizeByteList(message['diagnosticJpeg']);
      KeySpineSide spineSide;
      try {
        spineSide = KeySpineSide.values.byName(
          message['spineSide'] as String? ?? KeySpineSide.none.name,
        );
      } on ArgumentError {
        spineSide = KeySpineSide.none;
      }
      return PreprocessWorkerResult.success(
        ProcessedKeyImage(
          width: width,
          height: height,
          rgb: rgb,
          mask: mask,
          spineSide: spineSide,
        ),
        thumbnailJpeg: thumbnailBytes.isEmpty
            ? null
            : Uint8List.fromList(thumbnailBytes),
        diagnosticJpeg: diagnosticBytes.isEmpty
            ? null
            : Uint8List.fromList(diagnosticBytes),
      );
    }
    final rawIssues = message['issues'];
    final issues = <CaptureIssue>[];
    if (rawIssues is List) {
      for (final name in rawIssues) {
        CaptureIssue? matched;
        for (final issue in CaptureIssue.values) {
          if (issue.name == name) {
            matched = issue;
            break;
          }
        }
        issues.add(matched ?? CaptureIssue.decodeFailed);
      }
    }
    if (issues.isEmpty) issues.add(CaptureIssue.decodeFailed);
    return PreprocessWorkerResult.failure(
      List<CaptureIssue>.unmodifiable(issues),
    );
  }

  Future<PreprocessWorkerResult> preprocessDimple(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    final message = await _request('preprocessDimple', <String, Object?>{
      'jpeg': jpegBytes,
      if (region != null && region.isUsable) 'region': region.toJson(),
    });
    if (message['success'] == true) {
      final width = message['width'] as int;
      final height = message['height'] as int;
      final rgb = Uint8List.fromList(normalizeByteList(message['rgb']));
      final mask = Uint8List.fromList(normalizeByteList(message['mask']));
      final thumbnailBytes = normalizeByteList(message['thumbnailJpeg']);
      final diagnosticBytes = normalizeByteList(message['diagnosticJpeg']);
      return PreprocessWorkerResult.success(
        ProcessedKeyImage(
          width: width,
          height: height,
          rgb: rgb,
          mask: mask,
          spineSide: KeySpineSide.none,
        ),
        thumbnailJpeg: thumbnailBytes.isEmpty
            ? null
            : Uint8List.fromList(thumbnailBytes),
        diagnosticJpeg: diagnosticBytes.isEmpty
            ? null
            : Uint8List.fromList(diagnosticBytes),
      );
    }
    return PreprocessWorkerResult.failure(_parseIssues(message['issues']));
  }

  Future<List<double>> embedDimple(ProcessedKeyImage image) async {
    final message = await _request('embedDimple', <String, Object?>{
      'width': image.width,
      'height': image.height,
      'rgb': image.rgb,
      'mask': image.mask,
    });
    final vectorRaw = message['vector'];
    if (vectorRaw is! List) {
      throw const WorkerException('degenerateEmbedding', 'Missing embedding.');
    }
    final vector = <double>[
      for (final value in vectorRaw) (value as num).toDouble(),
    ];
    if (vector.length != PipelineContract.dimpleDimensions) {
      throw const WorkerException(
        'degenerateEmbedding',
        'Dimple embedding dimensions do not match the pipeline.',
      );
    }
    return List<double>.unmodifiable(vector);
  }

  List<CaptureIssue> _parseIssues(Object? rawIssues) {
    final issues = <CaptureIssue>[];
    if (rawIssues is List) {
      for (final name in rawIssues) {
        CaptureIssue? matched;
        for (final issue in CaptureIssue.values) {
          if (issue.name == name) {
            matched = issue;
            break;
          }
        }
        issues.add(matched ?? CaptureIssue.decodeFailed);
      }
    }
    if (issues.isEmpty) issues.add(CaptureIssue.decodeFailed);
    return List<CaptureIssue>.unmodifiable(issues);
  }

  Future<List<double>> embed(ProcessedKeyImage image) async {
    final message = await _request('embed', <String, Object?>{
      'width': image.width,
      'height': image.height,
      'rgb': image.rgb,
      'mask': image.mask,
      'spineSide': image.spineSide.name,
    });
    final vectorRaw = message['vector'];
    if (vectorRaw is! List) {
      throw const WorkerException('degenerateEmbedding', 'Missing embedding.');
    }
    final vector = <double>[
      for (final value in vectorRaw) (value as num).toDouble(),
    ];
    if (vector.length != PipelineContract.dimensions) {
      throw const WorkerException(
        'degenerateEmbedding',
        'Embedding dimensions do not match the model.',
      );
    }
    return List<double>.unmodifiable(vector);
  }

  Future<List<ScoredVector>> score({
    required List<double> query,
    required List<IdVector> batch,
    required int topK,
  }) async {
    if (batch.isEmpty || topK <= 0) return const <ScoredVector>[];
    final message = await _request('score', <String, Object?>{
      'query': Float64List.fromList(query),
      'batch': <Map<String, Object?>>[
        for (final item in batch)
          <String, Object?>{
            'id': item.id,
            'vector': Float64List.fromList(item.vector),
          },
      ],
      'topK': topK,
    });
    final ids = message['ids'] as List?;
    final scoresRaw = message['scores'] as List?;
    if (ids == null || scoresRaw == null || ids.length != scoresRaw.length) {
      throw const WorkerException('internal', 'Invalid scoring response.');
    }
    final result = <ScoredVector>[];
    for (var i = 0; i < ids.length; i++) {
      final score = (scoresRaw[i] as num).toDouble();
      if (!score.isFinite) {
        throw const WorkerException('internal', 'Non-finite score returned.');
      }
      result.add(ScoredVector(profileId: ids[i] as int, score: score));
    }
    return List<ScoredVector>.unmodifiable(result);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _queue;
    final sendPort = _workerSendPort;
    if (sendPort != null) {
      sendPort.send(<String, Object?>{
        'id': 0,
        'type': 'shutdown',
        'payload': const <String, Object?>{},
      });
      await Future<void>.delayed(const Duration(milliseconds: 40));
    }
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _workerSendPort = null;
    _receivePort?.close();
    _receivePort = null;
    _failPending(StateError('ML worker has been disposed.'));
  }
}
