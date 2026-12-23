import '../../domain/ports/camera_capture.dart';
import '../../domain/ports/embedding_extractor.dart';
import '../../domain/ports/image_preprocessor.dart';
import '../../domain/ports/key_profile_repository.dart';
import '../../domain/ports/scan_history_repository.dart';
import '../../domain/ports/vector_scorer.dart';
import '../../domain/use_cases/enroll_key.dart';
import '../../domain/use_cases/identify_key.dart';
import '../../services/ml/pipeline_config.dart';
import '../../services/ml/pipeline_reprocess_service.dart';
import '../../services/security/app_lock_service.dart';
import 'settings_controller.dart';

class AppDependencies {
  const AppDependencies({
    required this.repository,
    required this.preprocessor,
    required this.extractor,
    required this.scorer,
    required this.identifyKey,
    required this.enrollKey,
    required this.scanHistoryRepository,
    required this.createCamera,
    required this.dispose,
    this.settings,
    this.lockService,
    this.dimplePreprocessor,
    this.dimpleExtractor,
    this.dimpleIdentifyKey,
    this.dimpleEnrollKey,
    this.reprocessService,
  });

  final KeyProfileRepository repository;
  final ScanHistoryRepository scanHistoryRepository;
  final ImagePreprocessor preprocessor;
  final EmbeddingExtractor extractor;
  final VectorScorer scorer;
  final IdentifyKey identifyKey;
  final EnrollKey enrollKey;
  final CameraCapture Function() createCamera;
  final Future<void> Function() dispose;
  final SettingsController? settings;
  final AppLockService? lockService;

  // Optional dimple-key ("llave de puntos") pipeline.
  final ImagePreprocessor? dimplePreprocessor;
  final EmbeddingExtractor? dimpleExtractor;
  final IdentifyKey? dimpleIdentifyKey;
  final EnrollKey? dimpleEnrollKey;

  /// Re-scans stored high-quality originals when the active pipeline changes.
  final PipelineReprocessService? reprocessService;

  bool get hasDimplePipeline =>
      dimplePreprocessor != null &&
      dimpleExtractor != null &&
      dimpleIdentifyKey != null &&
      dimpleEnrollKey != null;

  bool get betaFeaturesEnabled => settings?.betaFeaturesEnabled ?? false;

  /// Dimple keys are experimental and stay hidden from the capture UI until
  /// the user enables beta features in Settings.
  bool get showDimpleFeatures => hasDimplePipeline && betaFeaturesEnabled;

  String get pipelineId => PipelineContract.pipelineId;

  int get dimensions => PipelineContract.dimensions;
}
