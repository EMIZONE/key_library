import 'package:flutter/foundation.dart';

import '../../domain/models/match_result.dart';
import '../../domain/models/teeth_profile.dart';
import '../../domain/use_cases/identify_key.dart';
import '../../services/diagnostics.dart';

class IdentifyController extends ChangeNotifier {
  IdentifyController({required IdentifyKey identifyKey})
    : _identifyKey = identifyKey;

  final IdentifyKey _identifyKey;

  bool _busy = false;
  String? _error;
  MatchResult? _result;
  TeethProfile? _queryProfile;
  int _requestId = 0;
  bool _disposed = false;

  bool get isBusy => _busy;

  String? get error => _error;

  MatchResult? get result => _result;

  /// The scanned teeth profile, kept in memory only while its result is shown.
  TeethProfile? get queryProfile => _queryProfile;

  Future<MatchResult?> identify(List<double> embedding) async {
    if (_busy) return null;
    _busy = true;
    _error = null;
    _result = null;
    _queryProfile = TeethProfile.tryFromDescriptor(embedding);
    final requestId = ++_requestId;
    notifyListeners();
    try {
      final identifyWatch = Stopwatch()..start();
      final result = await _identifyKey.execute(embedding);
      final identifyMs = identifyWatch.elapsedMilliseconds;
      if (_disposed || requestId != _requestId) return null;
      _result = result;
      _busy = false;
      if (kKeyDiagnostics) {
        final top = result.candidates.isEmpty
            ? null
            : result.candidates[0].score;
        final second = result.candidates.length < 2
            ? null
            : result.candidates[1].score;
        final margin = top != null && second != null ? top - second : null;
        final topCandidate = result.topCandidate;
        final secondCandidate = result.candidates.length > 1
            ? result.candidates[1]
            : null;
        final evidence = topCandidate?.evidence;
        final closest = evidence?.closestReference;
        final alignment = closest?.alignment;
        final referenceScores = evidence?.references
            .map((reference) => reference.similarity.toStringAsFixed(3))
            .join(',');
        final ranked = result.candidates
            .map(
              (candidate) =>
                  '${candidate.profile.id}:${candidate.score.toStringAsFixed(3)}',
            )
            .join(',');
        final thresholds = _identifyKey.policy.thresholds;
        debugPrint(
          '[KeyMatch] identifyMs=$identifyMs '
          'candidates=${result.candidates.length} top=$top '
          'second=$second margin=$margin status=${result.status.name} '
          'ambiguous=${result.isAmbiguous} '
          'threshold=${thresholds?.minTopScore} '
          'minMargin=${thresholds?.minTopTwoMargin} '
          'ranked=[$ranked] '
          'topProfileId=${topCandidate?.profile.id} '
          'secondProfileId=${secondCandidate?.profile.id} '
          'topRefScores=[${referenceScores ?? ''}] '
          'centroidScore=${evidence?.centroidSimilarity} '
          'topRefIndex=${closest?.index} '
          'topRefScore=${closest?.similarity} '
          'teethRaw=${closest?.rawSimilarity} '
          'globalRaw=${closest?.rawGlobalSimilarity} '
          'alignShift=${alignment?.shift} '
          'alignScale=${alignment?.scale.toStringAsFixed(3)} '
          'flip=${alignment?.flipped} reversed=${alignment?.reversed} '
          'alignAtLimit=${_atSearchLimit(alignment)}',
        );
      }
      notifyListeners();
      return result;
    } on Object {
      if (_disposed || requestId != _requestId) return null;
      _error = 'No se pudo comparar esta llave con el catálogo local.';
      _queryProfile = null;
      _busy = false;
      notifyListeners();
      return null;
    }
  }

  /// True when the chosen alignment sits on the boundary of the comparator's
  /// search grid, which means a better alignment may exist just outside it.
  bool _atSearchLimit(TeethAlignment? alignment) {
    if (alignment == null || !alignment.aligned) return false;
    final comparator = _identifyKey.referenceMatcher.comparator;
    if (alignment.shift.abs() >= comparator.maxShift) return true;
    if (comparator.scales.isEmpty) return false;
    var minScale = comparator.scales.first;
    var maxScale = comparator.scales.first;
    for (final scale in comparator.scales) {
      if (scale < minScale) minScale = scale;
      if (scale > maxScale) maxScale = scale;
    }
    const epsilon = 1e-9;
    return alignment.scale <= minScale + epsilon ||
        alignment.scale >= maxScale - epsilon;
  }

  void clear() {
    _requestId++;
    _busy = false;
    _error = null;
    _result = null;
    _queryProfile = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    super.dispose();
  }
}
