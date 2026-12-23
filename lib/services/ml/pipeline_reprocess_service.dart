import 'package:flutter/foundation.dart' show debugPrint;

import '../../domain/models/enrollment_result.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/reference_library_item.dart';
import '../../domain/ports/embedding_extractor.dart';
import '../../domain/ports/image_preprocessor.dart';
import '../../domain/ports/key_profile_repository.dart';
import '../../domain/use_cases/enroll_key.dart';
import '../diagnostics.dart';
import 'pipeline_config.dart';

class PipelineReprocessSummary {
  const PipelineReprocessSummary({
    required this.scanned,
    required this.migrated,
    required this.failed,
    required this.skipped,
  });

  final int scanned;
  final int migrated;
  final int failed;
  final int skipped;

  bool get changed => migrated > 0;
}

/// Re-processes profiles whose stored vectors belong to an older scanner
/// pipeline using their persistent high-quality originals.
///
/// Originals are immutable and re-scanned with the same capture region; a
/// profile is only updated after every new sample is valid and passes the
/// enrollment policy. On any failure the previous data is preserved and the
/// profile is marked so it is not retried on every launch.
class PipelineReprocessService {
  PipelineReprocessService({
    required KeyProfileRepository repository,
    required ImagePreprocessor preprocessor,
    required EmbeddingExtractor extractor,
    required EnrollKey enrollKey,
  }) : _repository = repository,
       _preprocessor = preprocessor,
       _extractor = extractor,
       _enrollKey = enrollKey;

  final KeyProfileRepository _repository;
  final ImagePreprocessor _preprocessor;
  final EmbeddingExtractor _extractor;
  final EnrollKey _enrollKey;

  String get _pipelineId => PipelineContract.pipelineId;
  int get _dimensions => PipelineContract.dimensions;

  static String _attemptKey(int profileId, String pipelineId) =>
      'reprocess_attempted_${profileId}_$pipelineId';

  Future<PipelineReprocessSummary>? _inFlight;

  Future<PipelineReprocessSummary> runIfNeeded({bool force = false}) {
    final current = _inFlight;
    if (current != null) return current;
    final future = _run(force: force);
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<PipelineReprocessSummary> _run({required bool force}) async {
    final profiles = await _repository.listProfiles();
    var scanned = 0;
    var migrated = 0;
    var failed = 0;
    var skipped = 0;
    final settings = force
        ? const <String, String>{}
        : await _repository.readAppSettings();
    for (final profile in profiles) {
      final id = profile.id;
      if (id == null) continue;
      // Dimple keys keep their own pipeline and are handled separately.
      if (profile.keyType != KeyType.teeth) {
        skipped++;
        continue;
      }
      final hasCurrent = await _repository.hasEmbedding(
        id,
        pipelineId: _pipelineId,
        dimensions: _dimensions,
      );
      if (hasCurrent) {
        skipped++;
        continue;
      }
      if (!force && settings.containsKey(_attemptKey(id, _pipelineId))) {
        skipped++;
        continue;
      }
      final originals = await _repository.readReferenceOriginals(id);
      if (originals.isEmpty) {
        skipped++;
        continue;
      }
      scanned++;
      try {
        final migratedProfile = await _reprocessProfile(profile, originals);
        if (migratedProfile) {
          migrated++;
          if (kKeyDiagnostics) {
            debugPrint(
              '[KeyReprocess] profile=$id keyway=${profile.keywayCode} '
              'result=migrated samples=${originals.length} '
              'pipeline=$_pipelineId',
            );
          }
        } else {
          failed++;
          await _repository.writeAppSetting(
            _attemptKey(id, _pipelineId),
            DateTime.now().toUtc().millisecondsSinceEpoch.toString(),
          );
          if (kKeyDiagnostics) {
            debugPrint(
              '[KeyReprocess] profile=$id keyway=${profile.keywayCode} '
              'result=failed pipeline=$_pipelineId',
            );
          }
        }
      } on Object catch (error) {
        failed++;
        try {
          await _repository.writeAppSetting(
            _attemptKey(id, _pipelineId),
            DateTime.now().toUtc().millisecondsSinceEpoch.toString(),
          );
        } on Object {}
        if (kKeyDiagnostics) {
          debugPrint(
            '[KeyReprocess] profile=$id keyway=${profile.keywayCode} '
            'result=error error=$error',
          );
        }
      }
    }
    return PipelineReprocessSummary(
      scanned: scanned,
      migrated: migrated,
      failed: failed,
      skipped: skipped,
    );
  }

  Future<bool> _reprocessProfile(
    KeyProfile profile,
    List<ReferenceOriginalData> originals,
  ) async {
    final samples = <List<double>>[];
    final photos = <ReferencePhotoData>[];
    final ordered = originals.toList()
      ..sort((a, b) => a.sampleIndex.compareTo(b.sampleIndex));
    for (final original in ordered) {
      final outcome = await _preprocessor.process(
        original.jpegBytes,
        region: original.captureRegion,
      );
      if (outcome is! PreprocessSuccess) {
        final issue = outcome is PreprocessFailure
            ? outcome.quality.primaryIssue?.name ?? 'unknown'
            : 'unknown';
        if (kKeyDiagnostics) {
          debugPrint(
            '[KeyReprocess] profile=${profile.id} sample=${original.sampleIndex} '
            'rejected issue=$issue',
          );
        }
        return false;
      }
      final embedding = await _extractor.embed(outcome.image);
      if (embedding.length != _dimensions) return false;
      samples.add(embedding);
      photos.add(
        ReferencePhotoData(
          sampleIndex: photos.length,
          createdAtMs: original.createdAtMs,
          thumbnailJpeg: outcome.thumbnailJpeg,
          diagnosticJpeg: outcome.diagnosticJpeg,
        ),
      );
    }
    if (samples.length < 2) return false;
    final evaluation = _enrollKey.policy.evaluate(
      samples: samples,
      dimensions: _dimensions,
    );
    if (evaluation is EnrollmentRejected) {
      if (kKeyDiagnostics) {
        debugPrint(
          '[KeyReprocess] profile=${profile.id} rejected enrollment '
          'issue=${evaluation.issue.name}',
        );
      }
      return false;
    }
    final accepted = evaluation as EnrollmentAccepted;
    final references = accepted.references.isEmpty
        ? List<List<double>>.generate(
            accepted.sampleCount,
            (_) => accepted.centroid,
            growable: false,
          )
        : accepted.references;
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final updatedProfile = profile.copyWith(updatedAtMs: now);
    // Saving the active pipeline replaces only its own rows and preserves the
    // immutable originals; existing keyring memberships are untouched.
    await _repository.saveProfileWithReferences(
      profile: updatedProfile,
      pipelineId: _pipelineId,
      dimensions: _dimensions,
      centroid: accepted.centroid,
      references: references,
      referencePhotos: photos,
    );
    return true;
  }
}
