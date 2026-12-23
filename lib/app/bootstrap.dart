import 'dart:io';

import 'package:sqflite/sqflite.dart' as sqflite;

import '../../data/repositories/sqlite_key_profile_repository.dart';
import '../../data/repositories/sqlite_scan_history_repository.dart';
import '../../data/sqlite/app_database.dart';
import '../../domain/use_cases/enroll_key.dart';
import '../../domain/use_cases/identify_key.dart';
import '../../services/camera/camera_capture_adapter.dart';
import '../../services/debug_log.dart';
import '../../services/diagnostics.dart';
import '../../services/matching/dimple_comparator.dart';
import '../../services/matching/enrollment_policy.dart';
import '../../services/matching/match_decision_policy.dart';
import '../../services/matching/reference_matcher.dart';
import '../../services/matching/similarity_calibration.dart';
import '../../services/ml/ml_worker_client.dart';
import '../../services/ml/pipeline_config.dart';
import '../../services/ml/pipeline_reprocess_service.dart';
import '../../services/ml/worker_dimple.dart';
import '../../services/ml/worker_embedding_extractor.dart';
import '../../services/ml/worker_image_preprocessor.dart';
import '../../services/ml/worker_vector_scorer.dart';
import '../../services/security/app_lock_service.dart';
import 'app_dependencies.dart';
import 'settings_controller.dart';

class AppBootstrap {
  const AppBootstrap._();

  static Future<AppDependencies> create() async {
    if (kKeyDiagnostics) {
      try {
        final directory = Directory(await sqflite.getDatabasesPath());
        DebugLog.install(directory: directory);
        final debugTemp = Directory(
          '${Directory.systemTemp.path}/key_library_debug',
        );
        if (await debugTemp.exists()) {
          await debugTemp.delete(recursive: true);
        }
      } on Object {
        // Diagnostics are optional and must never block startup.
      }
    }
    final appDatabase = AppDatabase();
    final database = await appDatabase.open();
    final repository = SqliteKeyProfileRepository(database);
    final scanHistoryRepository = SqliteScanHistoryRepository(database);
    try {
      await scanHistoryRepository.purgeExpired(
        nowMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      );
    } on Object {
      // A cleanup failure must never prevent the catalog from opening.
    }
    final workerClient = MlWorkerClient();
    final preprocessor = WorkerImagePreprocessor(workerClient);
    final extractor = WorkerEmbeddingExtractor(workerClient);
    final scorer = WorkerVectorScorer(workerClient);
    const policy = MatchDecisionPolicy(thresholds: MatchThresholds.provisional);
    final identifyKey = IdentifyKey(
      repository: repository,
      scorer: scorer,
      policy: policy,
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
      referenceMatcher: const ReferenceMatcher(
        similarityTransform: strictSimilarity,
      ),
    );
    final enrollKey = EnrollKey(
      repository: repository,
      policy: const EnrollmentPolicy(),
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
    );
    final dimplePreprocessor = WorkerDimpleImagePreprocessor(workerClient);
    final dimpleExtractor = WorkerDimpleEmbeddingExtractor(workerClient);
    final dimpleIdentifyKey = IdentifyKey(
      repository: repository,
      scorer: scorer,
      policy: const MatchDecisionPolicy(thresholds: MatchThresholds.dimple),
      pipelineId: PipelineContract.dimplePipelineId,
      dimensions: PipelineContract.dimpleDimensions,
      referenceMatcher: const ReferenceMatcher(
        comparator: DimpleComparator(),
        similarityTransform: dimpleSimilarity,
        useInlierConsensus: true,
      ),
    );
    final dimpleEnrollKey = EnrollKey(
      repository: repository,
      policy: const EnrollmentPolicy(
        thresholds: EnrollmentThresholds(minPairwiseSimilarity: 0.45),
        comparator: DimpleComparator(),
      ),
      pipelineId: PipelineContract.dimplePipelineId,
      dimensions: PipelineContract.dimpleDimensions,
    );
    final reprocessService = PipelineReprocessService(
      repository: repository,
      preprocessor: preprocessor,
      extractor: extractor,
      enrollKey: enrollKey,
    );
    final settingsController = SettingsController(repository: repository);
    await settingsController.load();
    final lockService = AppLockService();
    return AppDependencies(
      repository: repository,
      preprocessor: preprocessor,
      extractor: extractor,
      scorer: scorer,
      identifyKey: identifyKey,
      enrollKey: enrollKey,
      scanHistoryRepository: scanHistoryRepository,
      createCamera: () => CameraCaptureAdapter(),
      settings: settingsController,
      lockService: lockService,
      dimplePreprocessor: dimplePreprocessor,
      dimpleExtractor: dimpleExtractor,
      dimpleIdentifyKey: dimpleIdentifyKey,
      dimpleEnrollKey: dimpleEnrollKey,
      reprocessService: reprocessService,
      dispose: () async {
        await workerClient.dispose();
        await appDatabase.close();
        DebugLog.detach();
      },
    );
  }
}
