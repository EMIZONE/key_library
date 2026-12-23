import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/models/keyring.dart';
import 'package:offline_key_identifier/domain/models/match_result.dart';
import 'package:offline_key_identifier/domain/models/teeth_profile.dart';
import 'package:offline_key_identifier/features/identify/match_results_sheet.dart';

const int _profileColumns = 96;

TeethProfile _teeth(int seed) {
  return TeethProfile(
    top: <double>[
      for (var i = 0; i < _profileColumns; i++)
        0.25 +
            0.12 * math.sin(i * 0.31 + seed) +
            0.04 * math.cos(i * 0.83 + seed * 2),
    ],
    bottom: <double>[
      for (var i = 0; i < _profileColumns; i++)
        0.22 +
            0.11 * math.cos(i * 0.27 + seed) +
            0.05 * math.sin(i * 0.71 + seed),
    ],
  );
}

KeyProfile _profile(int id) {
  return KeyProfile(
    id: id,
    keywayCode: 'KW-$id',
    notes: '',
    createdAtMs: 1,
    updatedAtMs: 1,
  );
}

Future<void> _pumpSheet(
  WidgetTester tester,
  MatchResult result, {
  TeethProfile? queryProfile,
  Map<int, List<Keyring>> keyringsByProfile = const <int, List<Keyring>>{},
  Future<void> Function(KeyProfile profile)? onViewKey,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MatchResultsSheet(
          result: result,
          queryProfile: queryProfile,
          keyringsByProfile: keyringsByProfile,
          onViewKey: onViewKey,
          onAddReference: () {},
        ),
      ),
    ),
  );
}

MatchResult _comparisonResult() {
  final referenceA = _teeth(1);
  final referenceB = _teeth(2);
  return MatchResult(
    status: MatchStatus.matched,
    candidates: <MatchCandidate>[
      MatchCandidate(
        profile: _profile(1),
        score: 0.913,
        evidence: MatchEvidence(
          centroidSimilarity: 0.84,
          references: <ReferenceEvidence>[
            ReferenceEvidence(
              index: 0,
              similarity: 0.812,
              profile: referenceA,
              alignment: const TeethAlignment(shift: -1),
            ),
            ReferenceEvidence(
              index: 1,
              similarity: 0.954,
              profile: referenceB,
              alignment: const TeethAlignment(
                flipped: true,
                reversed: true,
                shift: 3,
              ),
            ),
          ],
        ),
      ),
      MatchCandidate(
        profile: _profile(2),
        score: 0.72,
        evidence: MatchEvidence(
          references: <ReferenceEvidence>[
            ReferenceEvidence(
              index: 0,
              similarity: 0.72,
              profile: referenceA,
              alignment: const TeethAlignment(),
            ),
          ],
        ),
      ),
    ],
  );
}

void main() {
  testWidgets('confident result shows Best match and similarity percentage', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      MatchResult(
        status: MatchStatus.matched,
        ambiguousMargin: 0.04,
        candidates: <MatchCandidate>[
          MatchCandidate(profile: _profile(1), score: 0.937),
          MatchCandidate(profile: _profile(2), score: 0.72),
        ],
      ),
    );
    expect(find.text('Mejor coincidencia'), findsOneWidget);
    expect(find.text('94%'), findsOneWidget);
    expect(find.text('Similitud'), findsOneWidget);
    expect(find.text('KW-2'), findsNothing);
    expect(find.text('Ver similares (1)'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('match-percentage-1')),
      findsOneWidget,
    );
    // No geometry evidence was supplied, so no comparison controls appear.
    expect(find.text('Comparar dientes'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('teeth-comparison-chart')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('toggle-similar-candidates')),
    );
    await tester.pump();
    expect(find.text('KW-2'), findsOneWidget);
    expect(find.text('72%'), findsOneWidget);
    expect(find.text('Ocultar similares'), findsOneWidget);
  });

  testWidgets(
    'top result opens with aligned teeth chart and selectable references',
    (tester) async {
      await _pumpSheet(tester, _comparisonResult(), queryProfile: _teeth(0));

      expect(find.text('Mejor coincidencia'), findsOneWidget);
      expect(find.text('91%'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('teeth-comparison-chart')),
        findsOneWidget,
      );
      expect(find.text('Ocultar dientes'), findsOneWidget);
      // The second candidate stays folded behind "Ver similares".
      expect(find.text('Comparar dientes'), findsNothing);
      expect(find.text('Ver similares (1)'), findsOneWidget);
      expect(find.text('Referencia más cercana: Ref 2 · 95%'), findsOneWidget);
      expect(
        find.text(
          'Escaneo ajustado a la referencia guardada: flipped · reversed · shift +3',
        ),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('teeth-orientation-toggle')),
        findsOneWidget,
      );
      expect(find.text('Llave escaneada'), findsOneWidget);
      expect(find.text('Referencia guardada'), findsOneWidget);
      expect(find.text('Mayores diferencias'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('teeth-comparison-note')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('teeth-reference-0')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('teeth-reference-1')),
        findsOneWidget,
      );

      final firstReference = find.byKey(
        const ValueKey<String>('teeth-reference-0'),
      );
      await tester.ensureVisible(firstReference);
      await tester.tap(firstReference);
      await tester.pump();
      expect(find.text('Referencia más cercana: Ref 1 · 81%'), findsOneWidget);
      expect(
        find.text('Escaneo ajustado a la referencia guardada: shift -1'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'other candidates expand on request and enlarge opens zoom view',
    (tester) async {
      await _pumpSheet(tester, _comparisonResult(), queryProfile: _teeth(0));

      expect(
        find.byKey(const ValueKey<String>('teeth-comparison-2')),
        findsNothing,
      );
      // Additional similar keys stay folded behind the toggle when the top
      // candidate is a confident match.
      final similarToggle = find.byKey(
        const ValueKey<String>('toggle-similar-candidates'),
      );
      await tester.ensureVisible(similarToggle);
      await tester.tap(similarToggle);
      await tester.pumpAndSettle();
      final secondToggle = find.byKey(
        const ValueKey<String>('toggle-teeth-comparison-2'),
      );
      await tester.ensureVisible(secondToggle);
      await tester.tap(secondToggle);
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('teeth-comparison-2')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('teeth-comparison-chart')),
        findsNWidgets(2),
      );

      final enlarge = find
          .byKey(const ValueKey<String>('enlarge-teeth-comparison'))
          .first;
      await tester.ensureVisible(enlarge);
      await tester.tap(enlarge);
      await tester.pumpAndSettle();
      expect(find.text('KW-1 · Perfil de dientes'), findsOneWidget);
      expect(
        find.text('Pellizca para acercar y arrastra para mover.'),
        findsOneWidget,
      );
      expect(
        find.text('Referencia más cercana: Ref 2 · 95%'),
        findsNWidgets(2),
      );

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Pinch to zoom and drag to pan.'), findsNothing);
    },
  );

  testWidgets('legacy evidence without drawable references stays compact', (
    tester,
  ) async {
    final result = MatchResult(
      status: MatchStatus.noConfidentMatch,
      candidates: <MatchCandidate>[
        MatchCandidate(
          profile: _profile(1),
          score: 0.4,
          evidence: MatchEvidence(
            references: const <ReferenceEvidence>[
              ReferenceEvidence(
                index: 0,
                similarity: 0.4,
                profile: null,
                alignment: TeethAlignment(aligned: false),
              ),
            ],
          ),
        ),
      ],
    );
    await _pumpSheet(tester, result, queryProfile: _teeth(0));
    expect(find.text('Sugerencias ordenadas'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('Comparar dientes'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('teeth-comparison-chart')),
      findsNothing,
    );
  });

  testWidgets('close candidates are labeled Possible matches with scores', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      const MatchResult(
        status: MatchStatus.noConfidentMatch,
        ambiguousMargin: 0.04,
        candidates: <MatchCandidate>[
          MatchCandidate(
            profile: KeyProfile(
              id: 1,
              keywayCode: 'KW-1',
              notes: '',
              createdAtMs: 1,
              updatedAtMs: 1,
            ),
            score: 0.93,
          ),
          MatchCandidate(
            profile: KeyProfile(
              id: 2,
              keywayCode: 'KW-2',
              notes: '',
              createdAtMs: 1,
              updatedAtMs: 1,
            ),
            score: 0.91,
          ),
        ],
      ),
    );
    expect(find.text('Coincidencias posibles'), findsOneWidget);
    expect(find.text('93%'), findsOneWidget);
    expect(find.text('91%'), findsOneWidget);
    expect(find.textContaining('Varias llaves de referencia'), findsOneWidget);
  });

  testWidgets('weak near-ties stay ranked suggestions, not possible matches', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      const MatchResult(
        status: MatchStatus.noConfidentMatch,
        ambiguousMargin: 0.04,
        candidates: <MatchCandidate>[
          MatchCandidate(
            profile: KeyProfile(
              id: 1,
              keywayCode: 'KW-1',
              notes: '',
              createdAtMs: 1,
              updatedAtMs: 1,
            ),
            score: 0.05,
          ),
          MatchCandidate(
            profile: KeyProfile(
              id: 2,
              keywayCode: 'KW-2',
              notes: '',
              createdAtMs: 1,
              updatedAtMs: 1,
            ),
            score: 0.04,
          ),
        ],
      ),
    );
    expect(find.text('Sugerencias ordenadas'), findsOneWidget);
    expect(find.text('Coincidencias posibles'), findsNothing);
    expect(find.textContaining('Varias llaves de referencia'), findsNothing);
    expect(find.textContaining('Sin coincidencia fiable'), findsOneWidget);
  });

  testWidgets('view key button opens the candidate key for photo review', (
    tester,
  ) async {
    KeyProfile? opened;
    await _pumpSheet(
      tester,
      MatchResult(
        status: MatchStatus.noConfidentMatch,
        candidates: <MatchCandidate>[
          MatchCandidate(profile: _profile(1), score: 0.52),
          MatchCandidate(profile: _profile(2), score: 0.48),
        ],
      ),
      onViewKey: (KeyProfile profile) async {
        opened = profile;
      },
    );
    expect(find.text('Ver llave'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey<String>('view-key-1')));
    await tester.pump();
    expect(opened?.id, 1);
  });

  testWidgets('best match shows the keyring names of the winning key', (
    tester,
  ) async {
    await _pumpSheet(
      tester,
      MatchResult(
        status: MatchStatus.matched,
        candidates: <MatchCandidate>[
          MatchCandidate(profile: _profile(1), score: 0.91),
        ],
      ),
      keyringsByProfile: <int, List<Keyring>>{
        1: const <Keyring>[
          Keyring(
            id: 1,
            name: 'Casa',
            colorValue: 0xFF1E88E5,
            createdAtMs: 1,
            updatedAtMs: 1,
          ),
          Keyring(id: 2, name: 'Trabajo', createdAtMs: 1, updatedAtMs: 1),
        ],
      },
    );
    expect(find.text('Mejor coincidencia'), findsOneWidget);
    expect(find.text('Casa'), findsOneWidget);
    expect(find.text('Trabajo'), findsOneWidget);
  });
}
