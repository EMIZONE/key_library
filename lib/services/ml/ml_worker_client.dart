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
  Future<void>? _startFuture;
  Future<void> _queue = Future<void>.value();
  final Map<int, Completer<Map<String, Object?>>> _pending =
      <int, Completer<Map<String, Object?>>>{};
  int _nextRequestId = 1;
  bool _disposed = false;

  Future<void> initialize() => _ensureStarted();

  Future<void> _ensureStarted() {
    if (_disposed) {
      return Future<void>.error(StateError('ML worker has been disposed.'));
    }
    return _startFuture ??= _startWorker();
  }

  Future<void> _startWorker() async {
    final receivePort = ReceivePort();
    _receivePort = receivePort;
    final ready = Completer<void>();
    receivePort.listen((Object? message) {
      _handleMessage(message, ready);
    });

    try {
      _isolate = await Isolate.spawn(
        keyMlWorkerMain,
        <Object?>[receivePort.sendPort],
        debugName: 'key_library_ml_worker',
        errorsAreFatal: false,
        onError: receivePort.sendPort,
        onExit: receivePort.sendPort,
      );
      await ready.future;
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

  void _handleMessage(Object? raw, Completer<void> ready) {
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
      if (!ready.isCompleted) ready.complete();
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

  /// Zero-copy send of a large byte buffer to the worker isolate.
  static Object _transfer(Uint8List bytes) =>
      TransferableTypedData.fromList(<Uint8List>[bytes]);

  /// Receives a worker byte buffer, transferring ownership when possible
  /// instead of copying it again.
  static Uint8List _bytes(Object? value) {
    if (value is TransferableTypedData) {
      return value.materialize().asUint8List();
    }
    if (value is Uint8List) return value;
    if (value is List<int>) return Uint8List.fromList(value);
    return Uint8List.fromList(normalizeByteList(value));
  }

  static Uint8List? _optionalBytes(Object? value) {
    final bytes = _bytes(value);
    return bytes.isEmpty ? null : bytes;
  }

  Future<PreprocessWorkerResult> preprocess(
    Uint8List jpegBytes, {
    CaptureRegion? region,
  }) async {
    final message = await _request('preprocess', <String, Object?>{
      'jpeg': _transfer(jpegBytes),
      if (region != null && region.isUsable) 'region': region.toJson(),
    });
    if (message['success'] == true) {
      final width = message['width'] as int;
      final height = message['height'] as int;
      final rgb = _bytes(message['rgb']);
      final mask = _bytes(message['mask']);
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
          cacheToken: message['token'] as int?,
        ),
        thumbnailJpeg: _optionalBytes(message['thumbnailJpeg']),
        diagnosticJpeg: _optionalBytes(message['diagnosticJpeg']),
        originalJpeg: _optionalBytes(message['originalJpeg']),
        originalWidth: message['originalWidth'] as int?,
        originalHeight: message['originalHeight'] as int?,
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
      'jpeg': _transfer(jpegBytes),
      if (region != null && region.isUsable) 'region': region.toJson(),
    });
    if (message['success'] == true) {
      final width = message['width'] as int;
      final height = message['height'] as int;
      final rgb = _bytes(message['rgb']);
      final mask = _bytes(message['mask']);
      return PreprocessWorkerResult.success(
        ProcessedKeyImage(
          width: width,
          height: height,
          rgb: rgb,
          mask: mask,
          spineSide: KeySpineSide.none,
          cacheToken: message['token'] as int?,
        ),
        thumbnailJpeg: _optionalBytes(message['thumbnailJpeg']),
        diagnosticJpeg: _optionalBytes(message['diagnosticJpeg']),
        originalJpeg: _optionalBytes(message['originalJpeg']),
        originalWidth: message['originalWidth'] as int?,
        originalHeight: message['originalHeight'] as int?,
      );
    }
    return PreprocessWorkerResult.failure(_parseIssues(message['issues']));
  }

  Future<List<double>> embedDimple(ProcessedKeyImage image) async {
    final token = image.cacheToken;
    final message = await _request('embedDimple', <String, Object?>{
      'width': image.width,
      'height': image.height,
      if (token != null)
        'token': token
      else ...<String, Object?>{
        'rgb': _transfer(image.rgb),
        'mask': _transfer(image.mask),
      },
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
    final token = image.cacheToken;
    final message = await _request('embed', <String, Object?>{
      'width': image.width,
      'height': image.height,
      'spineSide': image.spineSide.name,
      if (token != null)
        'token': token
      else ...<String, Object?>{
        'rgb': _transfer(image.rgb),
        'mask': _transfer(image.mask),
      },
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
