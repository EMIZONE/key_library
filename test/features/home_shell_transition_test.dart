import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/app_dependencies.dart';
import 'package:offline_key_identifier/app/home_shell.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/features/capture/capture_view.dart';
import 'package:offline_key_identifier/features/catalog/catalog_screen.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

import '../support/fakes.dart';

AppDependencies _dependencies() {
  final repository = FakeKeyProfileRepository();
  final scorer = FakeVectorScorer();
  final extractor = FakeEmbeddingExtractor(
    dimensions: PipelineContract.dimensions,
  );
  return AppDependencies(
    repository: repository,
    preprocessor: FakeImagePreprocessor(
      PreprocessSuccess(testProcessedImage()),
    ),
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
    createCamera: () => FakeCameraCapture(),
    dispose: () async {},
  );
}

void main() {
  testWidgets('catalog slides in from the right and leaves the same way', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: HomeShell(dependencies: _dependencies())),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(KeyCaptureView), findsOneWidget);
    expect(find.text('Identificar'), findsWidgets);

    // Open catalog from the bottom key button on Identify.
    await tester.tap(find.byKey(const ValueKey<String>('catalog-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final incoming = find.ancestor(
      of: find.byType(CatalogScreen),
      matching: find.byType(SlideTransition),
    );
    expect(incoming, findsWidgets);
    expect(
      tester.widget<SlideTransition>(incoming.first).position.value.dx,
      greaterThan(0),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CatalogScreen), findsOneWidget);
    expect(find.text('Catálogo de llaves'), findsOneWidget);

    // Selecting Identify slides the catalog out to the right.
    await tester.tap(find.text('Identificar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final outgoing = find.ancestor(
      of: find.byType(CatalogScreen),
      matching: find.byType(SlideTransition),
    );
    expect(outgoing, findsWidgets);
    expect(
      tester.widget<SlideTransition>(outgoing.first).position.value.dx,
      greaterThan(0),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CatalogScreen), findsNothing);
    expect(find.text('Identificar'), findsWidgets);
  });
}
