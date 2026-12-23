import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/app_dependencies.dart';
import 'package:offline_key_identifier/domain/models/key_profile.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/features/catalog/catalog_screen.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

import '../support/fakes.dart';

List<double> _unitOf(int dimensions) => <double>[
  1.0,
  ...List<double>.filled(dimensions - 1, 0.0),
];

AppDependencies _dependencies(FakeKeyProfileRepository repository) {
  final camera = FakeCameraCapture();
  final preprocessor = FakeImagePreprocessor(
    PreprocessSuccess(testProcessedImage()),
  );
  final extractor = FakeEmbeddingExtractor(
    dimensions: PipelineContract.dimensions,
    vector: _unitOf(PipelineContract.dimensions),
  );
  final scorer = FakeVectorScorer();
  return AppDependencies(
    repository: repository,
    preprocessor: preprocessor,
    extractor: extractor,
    scorer: scorer,
    identifyKey: IdentifyKey(
      repository: repository,
      scorer: scorer,
      policy: const MatchDecisionPolicy(),
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
    ),
    enrollKey: EnrollKey(
      repository: repository,
      policy: const EnrollmentPolicy(),
      pipelineId: PipelineContract.pipelineId,
      dimensions: PipelineContract.dimensions,
    ),
    scanHistoryRepository: FakeScanHistoryRepository(),
    createCamera: () => camera,
    dispose: () async {},
  );
}

Future<KeyProfile> _saveKey(FakeKeyProfileRepository repository, String code) {
  return repository.saveProfileWithReferences(
    profile: KeyProfile(
      keywayCode: code,
      notes: '',
      createdAtMs: 1,
      updatedAtMs: 1,
    ),
    pipelineId: PipelineContract.pipelineId,
    dimensions: PipelineContract.dimensions,
    centroid: _unitOf(PipelineContract.dimensions),
    references: <List<double>>[
      _unitOf(PipelineContract.dimensions),
      _unitOf(PipelineContract.dimensions),
    ],
  );
}

void main() {
  testWidgets(
    'a key listed under two keyrings opens its detail with a unique hero',
    (tester) async {
      final repository = FakeKeyProfileRepository();
      final home = await _saveKey(repository, 'CASA');
      final casa = await repository.createKeyring(name: 'Casa');
      final trabajo = await repository.createKeyring(name: 'Trabajo');
      await repository.setProfileKeyrings(home.id!, <int>{
        casa.id!,
        trabajo.id!,
      });

      await tester.pumpWidget(
        MaterialApp(
          home: CatalogScreen(dependencies: _dependencies(repository)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey<String>('keyring-section-${casa.id}-header')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(ValueKey<String>('keyring-section-${trabajo.id}-header')),
      );
      await tester.pumpAndSettle();
      expect(find.text('CASA'), findsNWidgets(2));

      // Regression guard: the same profile appears in two sections, so hero
      // tags must be unique per section or the push throws a duplicate-tag
      // error. The detail header is drawn immediately from the catalog data.
      await tester.tap(find.text('CASA').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      expect(find.text('Detalle de la llave'), findsOneWidget);
      expect(find.text('CASA'), findsWidgets);
      await tester.pumpAndSettle();
      expect(find.text('Detalle de la llave'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Catálogo de llaves'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
