import '../../services/matching/enrollment_policy.dart';
import '../models/enrollment_result.dart';
import '../models/key_profile.dart';
import '../models/reference_library_item.dart';
import '../ports/key_profile_repository.dart';

class EnrollKey {
  const EnrollKey({
    required this.repository,
    required this.policy,
    required this.pipelineId,
    required this.dimensions,
  });

  final KeyProfileRepository repository;
  final EnrollmentPolicy policy;
  final String pipelineId;
  final int dimensions;

  Future<EnrollmentEvaluation> execute({
    required KeyProfile profile,
    required List<List<double>> samples,
    bool force = false,
    List<ReferencePhotoData> referencePhotos = const <ReferencePhotoData>[],
    List<ReferenceOriginalData> referenceOriginals =
        const <ReferenceOriginalData>[],
    Set<int> keyringIds = const <int>{},
  }) async {
    final evaluation = policy.evaluate(
      samples: samples,
      dimensions: dimensions,
      ignoreSimilarity: force,
    );
    if (evaluation is EnrollmentRejected) return evaluation;
    final accepted = evaluation as EnrollmentAccepted;
    final references = accepted.references.isEmpty
        ? List<List<double>>.generate(
            accepted.sampleCount,
            (_) => accepted.centroid,
            growable: false,
          )
        : accepted.references;
    final saved = await repository.saveProfileWithReferences(
      profile: profile,
      pipelineId: pipelineId,
      dimensions: dimensions,
      centroid: accepted.centroid,
      references: references,
      referencePhotos: referencePhotos,
      referenceOriginals: referenceOriginals,
    );
    final savedId = saved.id;
    if (savedId != null) {
      await repository.setProfileKeyrings(savedId, keyringIds);
    }
    return EnrollmentAccepted(
      centroid: accepted.centroid,
      sampleCount: accepted.sampleCount,
      minPairwiseSimilarity: accepted.minPairwiseSimilarity,
      profile: saved,
      references: references,
    );
  }
}
