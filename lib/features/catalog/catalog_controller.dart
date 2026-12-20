import 'package:flutter/foundation.dart';

import '../../domain/models/key_profile.dart';
import '../../domain/models/keyring.dart';
import '../../domain/ports/key_profile_repository.dart';
import '../../services/ml/pipeline_config.dart';

class CatalogController extends ChangeNotifier {
  CatalogController({
    required KeyProfileRepository repository,
    // Kept for backwards compatibility; per-profile pipelines are resolved
    // from each key's KeyType when loading.
    required String pipelineId,
    required int dimensions,
  }) : _repository = repository;

  final KeyProfileRepository _repository;

  bool _loading = true;
  String? _error;
  List<KeyProfile> _profiles = const <KeyProfile>[];
  List<Keyring> _keyrings = const <Keyring>[];
  Map<int, Set<int>> _keyringsByProfile = const <int, Set<int>>{};
  int _missingEmbeddingCount = 0;
  int _requestId = 0;
  bool _disposed = false;

  bool get isLoading => _loading;

  String? get error => _error;

  List<KeyProfile> get profiles => _profiles;

  List<Keyring> get keyrings => _keyrings;

  /// Keyring ids that contain each profile id.
  Map<int, Set<int>> get keyringsByProfile => _keyringsByProfile;

  int get missingEmbeddingCount => _missingEmbeddingCount;

  KeyProfileRepository get repository => _repository;

  Future<void> load() async {
    final requestId = ++_requestId;
    _loading = true;
    _error = null;
    if (!_disposed) notifyListeners();
    try {
      final profiles = await _repository.listProfiles();
      final keyrings = await _repository.listKeyrings();
      final memberships = await _repository.readAllProfileKeyrings();
      // Each key must be checked against its own geometry pipeline: dimple
      // keys live under key-dimple-v4 while teeth keys use the blade pipeline.
      var missing = 0;
      for (final profile in profiles) {
        final id = profile.id;
        if (id == null) continue;
        final present = await _repository.hasEmbedding(
          id,
          pipelineId: pipelineIdForKeyType(profile.keyType),
          dimensions: dimensionsForKeyType(profile.keyType),
        );
        if (!present) missing++;
      }
      if (_disposed || requestId != _requestId) return;
      _profiles = List<KeyProfile>.unmodifiable(profiles);
      _keyrings = List<Keyring>.unmodifiable(keyrings);
      _keyringsByProfile = Map<int, Set<int>>.unmodifiable(
        memberships.map(
          (int profileId, Set<int> ids) =>
              MapEntry<int, Set<int>>(profileId, Set<int>.unmodifiable(ids)),
        ),
      );
      _missingEmbeddingCount = missing;
      _loading = false;
      notifyListeners();
    } on Object {
      if (_disposed || requestId != _requestId) return;
      _error = 'No se pudo cargar el catálogo de llaves.';
      _loading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }
}
