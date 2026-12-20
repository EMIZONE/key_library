import 'dart:math' as math;

import '../models/embedding_math.dart';
import '../models/key_profile.dart';
import '../models/match_result.dart';
import '../ports/key_profile_repository.dart';
import '../ports/vector_scorer.dart';
import '../../services/matching/cosine_ranker.dart';
import '../../services/matching/match_decision_policy.dart';
import '../../services/matching/reference_matcher.dart';

class IdentifyKey {
  const IdentifyKey({
    required this.repository,
    required this.scorer,
    required this.policy,
    required this.pipelineId,
    required this.dimensions,
    this.pageSize = 256,
    this.candidatePoolSize = 12,
    this.referenceMatcher = const ReferenceMatcher(),
  }) : assert(pageSize > 0),
       assert(candidatePoolSize > 0);

  final KeyProfileRepository repository;
  final VectorScorer scorer;
  final MatchDecisionPolicy policy;
  final String pipelineId;
  final int dimensions;
  final int pageSize;

  /// Number of centroid candidates retrieved in the fast first pass before
  /// detailed orientation-aware verification.
  final int candidatePoolSize;
  final ReferenceMatcher referenceMatcher;

  Future<MatchResult> execute(List<double> query) async {
    if (query.length != dimensions) {
      throw ArgumentError.value(
        query.length,
        'query',
        'Expected $dimensions values.',
      );
    }
    if (!isUnitNorm(query)) {
      throw ArgumentError('Query embedding must have finite unit norm.');
    }

    final catalogCount = await repository.countProfiles();
    if (catalogCount == 0) {
      return policy.decide(
        ranked: const <ScoredVector>[],
        profilesById: const <int, KeyProfile>{},
        catalogCount: 0,
        searchableCount: 0,
      );
    }

    final searchableCount = await repository.countEmbeddings(
      pipelineId: pipelineId,
      dimensions: dimensions,
    );
    if (searchableCount == 0) {
      return policy.decide(
        ranked: const <ScoredVector>[],
        profilesById: const <int, KeyProfile>{},
        catalogCount: catalogCount,
        searchableCount: 0,
      );
    }

    // Stage 1: fast centroid retrieval. The pool is intentionally larger than
    // the final list so a small shift, scale, or face flip can be recovered.
    final retrievalLimit = math.max(policy.maxCandidates, candidatePoolSize);
    final batches = <List<ScoredVector>>[];
    final centroidById = <int, List<double>>{};
    var afterProfileId = 0;
    while (true) {
      final page = await repository.readEmbeddingPage(
        pipelineId: pipelineId,
        dimensions: dimensions,
        afterProfileId: afterProfileId,
        limit: pageSize,
      );
      if (page.rows.isNotEmpty) {
        final batch = page.rows
            .map((row) => IdVector(id: row.profileId, vector: row.vector))
            .toList(growable: false);
        for (final row in page.rows) {
          centroidById[row.profileId] = row.vector;
        }
        final scored = await scorer.scoreBatch(
          query: query,
          batch: batch,
          topK: retrievalLimit,
        );
        batches.add(scored);
      }
      if (!page.hasMore ||
          page.rows.isEmpty ||
          page.nextAfterProfileId <= afterProfileId) {
        break;
      }
      afterProfileId = page.nextAfterProfileId;
    }

    final retrieved = mergeTopK(batches: batches, topK: retrievalLimit);
    // Stage 2: verify each pooled profile against all accepted references
    // with bounded alignment and flip handling.
    final candidateIds = retrieved
        .map((row) => row.profileId)
        .toList(growable: false);
    final referencesById = await repository.readReferenceVectors(
      profileIds: candidateIds,
      pipelineId: pipelineId,
      dimensions: dimensions,
    );
    final refined = <ScoredVector>[];
    final evidenceById = <int, MatchEvidence>{};
    for (final row in retrieved) {
      final centroid = centroidById[row.profileId];
      if (centroid == null) continue;
      final references = referencesById[row.profileId];
      final matched = referenceMatcher.match(
        query: query,
        centroid: centroid,
        references: references ?? const <List<double>>[],
      );
      refined.add(ScoredVector(profileId: row.profileId, score: matched.score));
      evidenceById[row.profileId] = matched.evidence;
    }
    refined.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.profileId.compareTo(b.profileId);
    });
    final ranked = refined.length > retrievalLimit
        ? refined.sublist(0, retrievalLimit)
        : refined;

    final profiles = await repository.getProfilesByIds(
      ranked.map((row) => row.profileId).toList(growable: false),
    );
    return policy.decide(
      ranked: ranked,
      profilesById: profiles,
      catalogCount: catalogCount,
      searchableCount: searchableCount,
      evidenceById: evidenceById,
    );
  }
}
