import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/match_result.dart';
import 'package:offline_key_identifier/domain/models/teeth_profile.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';

import '../support/fakes.dart';

const int _columns = 288;

List<double> _edge(List<int> bumps) {
  final values = List<double>.filled(_columns, 0.0);
  for (final center in bumps) {
    for (var d = -4; d <= 4; d++) {
      final index = center + d;
      if (index < 0 || index >= _columns) continue;
      values[index] += 1.0 - d.abs() / 5.0;
    }
  }
  return values;
}

List<double> _profile(List<int> top, List<int> bottom) {
  final result = <double>[..._edge(top), ..._edge(bottom)];
  var sum = 0.0;
  for (final value in result) {
    sum += value * value;
  }
  final norm = sum <= 0 ? 1.0 : math.sqrt(sum);
  return <double>[for (final value in result) value / norm];
}

List<double> _swapped(List<double> profile) => <double>[
  ...profile.sublist(_columns),
  ...profile.sublist(0, _columns),
];

void main() {
  test('reranks a face-flipped query using saved references', () async {
    final repository = FakeKeyProfileRepository();
    final scorer = FakeVectorScorer();
    final a = _profile(<int>[42, 110, 180, 238], <int>[70, 145, 214]);
    final b = _profile(<int>[20, 88, 160, 260], <int>[54, 128, 200]);
    await repository.saveProfileWithReferences(
      profile: const KeyProfile(
        id: 1,
        keywayCode: 'KW-A',
        notes: '',
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
      pipelineId: 'pipeline',
      dimensions: a.length,
      centroid: a,
      references: <List<double>>[a, _swapped(a)],
    );
    await repository.saveProfileWithReferences(
      profile: const KeyProfile(
        id: 2,
        keywayCode: 'KW-B',
        notes: '',
        createdAtMs: 1,
        updatedAtMs: 1,
      ),
      pipelineId: 'pipeline',
      dimensions: b.length,
      centroid: b,
      references: <List<double>>[b, b],
    );

    final identify = IdentifyKey(
      repository: repository,
      scorer: scorer,
      policy: const MatchDecisionPolicy(
        thresholds: MatchThresholds.provisional,
      ),
      pipelineId: 'pipeline',
      dimensions: a.length,
    );
    final result = await identify.execute(_swapped(a));
    expect(result.candidates, hasLength(2));
    expect(result.topCandidate!.profile.id, 1);
    expect(result.topCandidate!.score, greaterThan(0.98));
    expect(result.candidates[1].profile.id, 2);
    expect(result.candidates[1].score, lessThan(0.9));
    expect(result.topScore, greaterThan(0.90));
    expect(result.status, MatchStatus.matched);

    final evidence = result.topCandidate!.evidence;
    expect(evidence, isNotNull);
    expect(evidence!.references, hasLength(2));
    expect(evidence.references.every((item) => item.profile != null), isTrue);
    final closest = evidence.closestReference!;
    expect(closest.index, 0);
    expect(closest.similarity, closeTo(1.0, 1e-9));
    expect(closest.alignment.flipped, isTrue);
    expect(
      TeethProfile.fromDescriptor(_swapped(a)).columns,
      closest.profile!.columns,
    );
    final second = result.candidates[1].evidence!;
    expect(second.references, hasLength(2));
    expect(second.closestReference!.similarity, lessThan(0.9));
  });
}
