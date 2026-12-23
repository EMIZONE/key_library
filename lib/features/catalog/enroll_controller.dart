import 'package:flutter/foundation.dart';

import 'dart:math' as math;

import '../../domain/models/capture_quality.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/models/enrollment_result.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/reference_library_item.dart';
import '../../domain/use_cases/enroll_key.dart';
import '../../services/diagnostics.dart';
import '../../services/matching/enrollment_policy.dart';

class EnrollController extends ChangeNotifier {
  EnrollController({
    required EnrollKey enrollKey,
    required int dimensions,
    KeyProfile? existingProfile,
    List<List<double>> initialSamples = const <List<double>>[],
    List<ReferencePhotoData> initialReferencePhotos =
        const <ReferencePhotoData>[],
    this.keyType = KeyType.teeth,
  }) : _enrollKey = enrollKey,
       _dimensions = dimensions,
       _existingProfile = existingProfile {
    final byIndex = <int, ReferencePhotoData>{
      for (final photo in initialReferencePhotos) photo.sampleIndex: photo,
    };
    final samples = initialSamples
        .take(EnrollmentConfig.maximumSamples)
        .toList(growable: false);
    for (var index = 0; index < samples.length; index++) {
      final sample = samples[index];
      if (sample.length != _dimensions) continue;
      final photo = byIndex[index];
      _samples.add(List<double>.unmodifiable(sample));
      _sampleThumbnails.add(photo?.thumbnailJpeg);
      _sampleDiagnostics.add(photo?.diagnosticJpeg);
      _sampleOriginals.add(null);
      _sampleOriginalWidths.add(0);
      _sampleOriginalHeights.add(0);
      _sampleRegions.add(null);
      _samplePhotoCreatedAt.add(photo?.createdAtMs);
      _sampleForced.add(false);
    }
    _initialSampleCount = _samples.length;
  }

  final EnrollKey _enrollKey;
  final int _dimensions;
  final KeyProfile? _existingProfile;
  final KeyType keyType;

  final List<List<double>> _samples = <List<double>>[];
  final List<Uint8List?> _sampleThumbnails = <Uint8List?>[];
  final List<Uint8List?> _sampleDiagnostics = <Uint8List?>[];
  final List<Uint8List?> _sampleOriginals = <Uint8List?>[];
  final List<int> _sampleOriginalWidths = <int>[];
  final List<int> _sampleOriginalHeights = <int>[];
  final List<CaptureRegion?> _sampleRegions = <CaptureRegion?>[];
  final List<int?> _samplePhotoCreatedAt = <int?>[];
  final List<bool> _sampleForced = <bool>[];
  late final int _initialSampleCount;
  bool _saving = false;
  String? _message;
  CaptureIssue? _lastRejectionIssue;
  double? _lastRejectionSimilarity;
  String? _lastAcceptanceNote;
  bool _disposed = false;

  List<List<double>> get samples => List<List<double>>.unmodifiable(_samples);

  /// Review thumbnails captured for new samples; initial saved samples and
  /// captures without a thumbnail are null.
  List<Uint8List?> get sampleThumbnails =>
      List<Uint8List?>.unmodifiable(_sampleThumbnails);

  List<Uint8List?> get sampleDiagnostics =>
      List<Uint8List?>.unmodifiable(_sampleDiagnostics);

  int get sampleCount => _samples.length;

  bool get isSaving => _saving;

  String? get message => _message;

  /// Issue associated with the most recent refused candidate.
  CaptureIssue get lastRejectionIssue =>
      _lastRejectionIssue ?? CaptureIssue.inconsistentCaptures;

  /// Raw similarity of the most recent refused candidate to the existing
  /// references, when the enrollment policy provided one.
  double? get lastRejectionSimilarity => _lastRejectionSimilarity;

  /// Whether the user may still force-keep the last rejected shot. Dimple
  /// keys block the override when the candidate does not even reach the
  /// enrollment similarity to the existing references (a forced inconsistent
  /// reference was shown to poison matching). A shot that does reach it but
  /// fails the per-reference agreement can still be kept. Teeth keys keep the
  /// unrestricted override.
  bool get canForceLastRejection {
    if (keyType != KeyType.dimple) return true;
    final similarity = _lastRejectionSimilarity;
    if (similarity == null) return false;
    final required = math.max(
      EnrollmentConfig.dimpleForceGuardSimilarity,
      _enrollKey.policy.thresholds.minPairwiseSimilarity,
    );
    return similarity >= required;
  }

  /// Non-blocking note when the most recent accepted shot looked nearly
  /// identical to an earlier reference.
  String? get lastAcceptanceNote => _lastAcceptanceNote;

  KeyProfile? get existingProfile => _existingProfile;

  bool get canCaptureMore =>
      _samples.length < EnrollmentConfig.maximumSamples && !_saving;

  bool get canSave =>
      _samples.length >= EnrollmentConfig.minimumSamples &&
      _samples.length <= EnrollmentConfig.maximumSamples &&
      !_saving;

  bool get hasEnoughSamples =>
      _samples.length >= EnrollmentConfig.minimumSamples;

  bool addSample(
    List<double> embedding, {
    Uint8List? thumbnailJpeg,
    Uint8List? diagnosticJpeg,
    Uint8List? originalJpeg,
    int? originalWidth,
    int? originalHeight,
    CaptureRegion? captureRegion,
    bool force = false,
  }) {
    if (_samples.length >= EnrollmentConfig.maximumSamples || _saving) {
      return false;
    }
    if (embedding.length != _dimensions) {
      _message =
          'No se pudo añadir esta toma porque el descriptor tuvo un tamaño '
          'inesperado. Las tomas aceptadas se conservaron; repite la foto.';
      _lastRejectionIssue = CaptureIssue.degenerateEmbedding;
      _lastAcceptanceNote = null;
      if (!_disposed) notifyListeners();
      return false;
    }
    final sample = List<double>.unmodifiable(embedding);
    final threshold = _enrollKey.policy.thresholds.minPairwiseSimilarity;
    if (force && _samples.isNotEmpty) {
      _lastAcceptanceNote = 'Capturada ✓ · Conservada';
      _lastRejectionSimilarity = null;
      _lastRejectionIssue = null;
      if (kKeyDiagnostics) {
        final align = _enrollKey.policy.comparator.compare(
          _samples.first,
          sample,
        );
        debugPrint(
          '[KeyEnroll] candidate force-accepted by user '
          'samples=${_samples.length + 1} forced=true '
          'alignShift=${align.shift} '
          'alignScale=${align.scale.toStringAsFixed(3)} '
          'flip=${align.flipped} reversed=${align.reversed} '
          'similarity=${align.similarity.toStringAsFixed(3)}',
        );
      }
    } else if (_samples.isNotEmpty) {
      final evaluation = _enrollKey.policy.evaluate(
        samples: <List<double>>[..._samples, sample],
        dimensions: _dimensions,
      );
      if (evaluation is EnrollmentRejected) {
        _message =
            'Esta nueva toma no coincidió con tus tomas anteriores, así que no '
            'se añadió. Las tomas aceptadas se conservaron. ${evaluation.message}';
        _lastRejectionIssue = evaluation.issue;
        _lastRejectionSimilarity = evaluation.minPairwiseSimilarity;
        _lastAcceptanceNote = null;
        if (kKeyDiagnostics) {
          final align = _enrollKey.policy.comparator.compare(
            _samples.first,
            sample,
          );
          debugPrint(
            '[KeyEnroll] candidate rejected: issue=${evaluation.issue.name} '
            'centroidSimilarity=${evaluation.minPairwiseSimilarity} '
            'best=${evaluation.bestReferenceSimilarity} '
            'agreeing=${evaluation.agreeingReferences}/'
            '${evaluation.comparedReferences} threshold=$threshold '
            'samplesKept=${_samples.length} forced=false '
            'alignShift=${align.shift} '
            'alignScale=${align.scale.toStringAsFixed(3)} '
            'flip=${align.flipped} reversed=${align.reversed}',
          );
        }
        if (!_disposed) notifyListeners();
        return false;
      }
      final accepted = evaluation as EnrollmentAccepted;
      final duplicate =
          (accepted.bestReferenceSimilarity ?? 0.0) >=
          EnrollmentConfig.duplicateSimilarityThreshold;
      final health = _enrollKey.policy.referenceHealth(<List<double>>[
        ..._samples,
        sample,
      ]);
      _lastAcceptanceNote = duplicate
          ? 'Capturada ✓ · Ángulo similar'
          : health.hasSevereOutlier
          ? 'Capturada ✓ · Una toma difiere'
          : null;
      if (kKeyDiagnostics) {
        final align = _enrollKey.policy.comparator.compare(
          _samples.first,
          sample,
        );
        debugPrint(
          '[KeyEnroll] candidate accepted: '
          'centroidSimilarity=${accepted.minPairwiseSimilarity} '
          'best=${accepted.bestReferenceSimilarity} '
          'agreeing=${accepted.agreeingReferences}/'
          '${accepted.comparedReferences} threshold=$threshold '
          'duplicate=$duplicate samples=${_samples.length + 1} '
          'forced=false alignShift=${align.shift} '
          'alignScale=${align.scale.toStringAsFixed(3)} '
          'flip=${align.flipped} reversed=${align.reversed}',
        );
        debugPrint(
          '[KeyEnroll] reference health: samples=${_samples.length + 1} '
          'minPair=${health.minPairwiseSimilarity.toStringAsFixed(3)} '
          'meanPair=${health.meanPairwiseSimilarity.toStringAsFixed(3)} '
          'worstPair=${health.worstFirstIndex}-${health.worstSecondIndex} '
          'lowPairs=${health.lowPairCount}/${health.pairCount}',
        );
      }
    } else {
      _lastAcceptanceNote = null;
      if (kKeyDiagnostics) {
        debugPrint('[KeyEnroll] candidate accepted: first reference');
      }
    }
    _samples.add(sample);
    _sampleThumbnails.add(thumbnailJpeg);
    _sampleDiagnostics.add(diagnosticJpeg);
    _sampleOriginals.add(originalJpeg);
    _sampleOriginalWidths.add(originalWidth ?? 0);
    _sampleOriginalHeights.add(originalHeight ?? 0);
    _sampleRegions.add(captureRegion);
    _samplePhotoCreatedAt.add(
      thumbnailJpeg == null
          ? null
          : DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    _sampleForced.add(force);
    _message = null;
    _lastRejectionIssue = null;
    _lastRejectionSimilarity = null;
    if (!_disposed) notifyListeners();
    return true;
  }

  void removeLast() {
    if (_saving || _samples.length <= _initialSampleCount) return;
    _samples.removeLast();
    if (_sampleThumbnails.length > _samples.length) {
      _sampleThumbnails.removeLast();
    }
    if (_sampleDiagnostics.length > _samples.length) {
      _sampleDiagnostics.removeLast();
    }
    if (_sampleOriginals.length > _samples.length) {
      _sampleOriginals.removeLast();
    }
    if (_sampleOriginalWidths.length > _samples.length) {
      _sampleOriginalWidths.removeLast();
    }
    if (_sampleOriginalHeights.length > _samples.length) {
      _sampleOriginalHeights.removeLast();
    }
    if (_sampleRegions.length > _samples.length) {
      _sampleRegions.removeLast();
    }
    if (_samplePhotoCreatedAt.length > _samples.length) {
      _samplePhotoCreatedAt.removeLast();
    }
    if (_sampleForced.length > _samples.length) {
      _sampleForced.removeLast();
    }
    _message = null;
    _lastRejectionIssue = null;
    _lastRejectionSimilarity = null;
    _lastAcceptanceNote = null;
    if (!_disposed) notifyListeners();
  }

  void clearSamples() {
    if (_saving) return;
    _samples.clear();
    _sampleThumbnails.clear();
    _sampleDiagnostics.clear();
    _sampleOriginals.clear();
    _sampleOriginalWidths.clear();
    _sampleOriginalHeights.clear();
    _sampleRegions.clear();
    _samplePhotoCreatedAt.clear();
    _sampleForced.clear();
    _message = null;
    _lastRejectionIssue = null;
    _lastRejectionSimilarity = null;
    _lastAcceptanceNote = null;
    if (!_disposed) notifyListeners();
  }

  /// Discards only shots captured in this session, keeping references that
  /// were loaded from an already-saved profile.
  void clearNewSamples() {
    if (_saving || _samples.length <= _initialSampleCount) return;
    _samples.removeRange(_initialSampleCount, _samples.length);
    if (_sampleThumbnails.length > _initialSampleCount) {
      _sampleThumbnails.removeRange(
        _initialSampleCount,
        _sampleThumbnails.length,
      );
    }
    if (_sampleDiagnostics.length > _initialSampleCount) {
      _sampleDiagnostics.removeRange(
        _initialSampleCount,
        _sampleDiagnostics.length,
      );
    }
    if (_sampleOriginals.length > _initialSampleCount) {
      _sampleOriginals.removeRange(
        _initialSampleCount,
        _sampleOriginals.length,
      );
    }
    if (_sampleOriginalWidths.length > _initialSampleCount) {
      _sampleOriginalWidths.removeRange(
        _initialSampleCount,
        _sampleOriginalWidths.length,
      );
    }
    if (_sampleOriginalHeights.length > _initialSampleCount) {
      _sampleOriginalHeights.removeRange(
        _initialSampleCount,
        _sampleOriginalHeights.length,
      );
    }
    if (_sampleRegions.length > _initialSampleCount) {
      _sampleRegions.removeRange(_initialSampleCount, _sampleRegions.length);
    }
    if (_samplePhotoCreatedAt.length > _initialSampleCount) {
      _samplePhotoCreatedAt.removeRange(
        _initialSampleCount,
        _samplePhotoCreatedAt.length,
      );
    }
    if (_sampleForced.length > _initialSampleCount) {
      _sampleForced.removeRange(_initialSampleCount, _sampleForced.length);
    }
    _message = null;
    _lastRejectionIssue = null;
    _lastRejectionSimilarity = null;
    _lastAcceptanceNote = null;
    if (!_disposed) notifyListeners();
  }

  int get initialSampleCount => _initialSampleCount;

  Future<KeyProfile?> save({
    required String keywayCode,
    String? manufacturer,
    required String notes,
    int? colorValue,
    Set<int> keyringIds = const <int>{},
  }) async {
    if (_saving) return null;
    final trimmedKeyway = keywayCode.trim();
    if (trimmedKeyway.isEmpty) {
      _message = 'Escribe un código de llave.';
      if (!_disposed) notifyListeners();
      return null;
    }
    if (_samples.length < 2) {
      _message = 'Captura al menos dos fotos de la misma llave.';
      if (!_disposed) notifyListeners();
      return null;
    }
    final trimmedManufacturer = manufacturer?.trim();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final profile = KeyProfile(
      id: _existingProfile?.id,
      keywayCode: trimmedKeyway,
      manufacturer: trimmedManufacturer == null || trimmedManufacturer.isEmpty
          ? null
          : trimmedManufacturer,
      notes: notes,
      colorValue: colorValue ?? _existingProfile?.colorValue,
      keyType: _existingProfile?.keyType ?? keyType,
      createdAtMs: _existingProfile?.createdAtMs ?? now,
      updatedAtMs: now,
    );
    _saving = true;
    _message = null;
    _lastRejectionIssue = null;
    _lastRejectionSimilarity = null;
    _lastAcceptanceNote = null;
    if (!_disposed) notifyListeners();
    try {
      final nowMs = DateTime.now().toUtc().millisecondsSinceEpoch;
      final photos = <ReferencePhotoData>[];
      for (var i = 0; i < _samples.length; i++) {
        final thumbnail = i < _sampleThumbnails.length
            ? _sampleThumbnails[i]
            : null;
        if (thumbnail == null) continue;
        final diagnostic = i < _sampleDiagnostics.length
            ? _sampleDiagnostics[i]
            : null;
        final createdAt = i < _samplePhotoCreatedAt.length
            ? _samplePhotoCreatedAt[i]
            : null;
        photos.add(
          ReferencePhotoData(
            sampleIndex: i,
            createdAtMs: createdAt ?? nowMs,
            thumbnailJpeg: thumbnail,
            diagnosticJpeg: diagnostic,
          ),
        );
      }
      final originals = <ReferenceOriginalData>[];
      for (var i = 0; i < _samples.length; i++) {
        final bytes = i < _sampleOriginals.length ? _sampleOriginals[i] : null;
        if (bytes == null) continue;
        originals.add(
          ReferenceOriginalData(
            sampleIndex: i,
            jpegBytes: bytes,
            width: i < _sampleOriginalWidths.length
                ? _sampleOriginalWidths[i]
                : 0,
            height: i < _sampleOriginalHeights.length
                ? _sampleOriginalHeights[i]
                : 0,
            captureRegion: i < _sampleRegions.length ? _sampleRegions[i] : null,
            createdAtMs: nowMs,
          ),
        );
      }
      final evaluation = await _enrollKey.execute(
        profile: profile,
        samples: List<List<double>>.from(_samples),
        force: _sampleForced.any((forced) => forced),
        referencePhotos: List<ReferencePhotoData>.unmodifiable(photos),
        referenceOriginals: List<ReferenceOriginalData>.unmodifiable(originals),
        keyringIds: keyringIds,
      );
      if (_disposed) return null;
      if (evaluation is EnrollmentRejected) {
        _message =
            '${evaluation.message} Tus tomas aceptadas se conservaron; repite '
            'la última toma o borra las muestras para empezar de nuevo.';
        _saving = false;
        notifyListeners();
        if (kKeyDiagnostics) {
          debugPrint(
            '[KeyEnroll] save rejected: forceSave=${_sampleForced.any((forced) => forced)} '
            'issue=${evaluation.issue.name} '
            'centroidSimilarity=${evaluation.minPairwiseSimilarity} '
            'best=${evaluation.bestReferenceSimilarity} '
            'agreeing=${evaluation.agreeingReferences}/'
            '${evaluation.comparedReferences} '
            'threshold=${_enrollKey.policy.thresholds.minPairwiseSimilarity} '
            'samplesKept=${_samples.length}',
          );
        }
        return null;
      }
      final accepted = evaluation as EnrollmentAccepted;
      if (kKeyDiagnostics) {
        final health = _enrollKey.policy.referenceHealth(_samples);
        debugPrint(
          '[KeyEnroll] save accepted: forceSave=${_sampleForced.any((forced) => forced)} '
          'sampleCount=${accepted.sampleCount} '
          'profileId=${accepted.profile?.id} '
          'minPair=${health.minPairwiseSimilarity.toStringAsFixed(3)} '
          'meanPair=${health.meanPairwiseSimilarity.toStringAsFixed(3)} '
          'worstPair=${health.worstFirstIndex}-${health.worstSecondIndex} '
          'lowPairs=${health.lowPairCount}/${health.pairCount}',
        );
      }
      _saving = false;
      notifyListeners();
      return accepted.profile;
    } on Object {
      if (_disposed) return null;
      _message =
          'No se pudo guardar esta llave de referencia. Inténtalo de nuevo.';
      _saving = false;
      notifyListeners();
      return null;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
