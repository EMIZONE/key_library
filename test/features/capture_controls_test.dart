import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/features/capture/camera_feedback.dart';
import 'package:offline_key_identifier/features/capture/capture_view.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

import '../support/fakes.dart';

Widget _captureView({
  bool identify = true,
  VoidCallback? onCatalog,
  VoidCallback? onUndo,
  VoidCallback? onContinue,
}) {
  return MaterialApp(
    home: Scaffold(
      body: KeyCaptureView(
        camera: FakeCameraCapture(),
        preprocessor: FakeImagePreprocessor(
          PreprocessSuccess(testProcessedImage()),
        ),
        extractor: FakeEmbeddingExtractor(
          dimensions: PipelineContract.dimensions,
        ),
        onCaptured: (_) async => const CaptureAccepted(),
        header: identify ? 'Identificar una llave' : 'Capturar',
        allowAutoCapture: identify,
        onOpenCatalog: identify ? (onCatalog ?? () {}) : null,
        onUndo: identify ? null : onUndo,
        onContinue: identify ? null : onContinue,
      ),
    ),
  );
}

void main() {
  testWidgets('identify places flash left, shutter centre and catalog right', (
    tester,
  ) async {
    await tester.pumpWidget(_captureView());
    await tester.pump(const Duration(milliseconds: 100));

    final shutter = find.byKey(const ValueKey<String>('capture-button'));
    final torch = find.byKey(const ValueKey<String>('torch-button'));
    final catalog = find.byKey(const ValueKey<String>('catalog-button'));
    expect(shutter, findsOneWidget);
    expect(catalog, findsOneWidget);
    // Fake camera has no manual torch; real device keeps the same slot.
    if (torch.evaluate().isNotEmpty) {
      expect(
        tester.getCenter(torch).dx,
        lessThan(tester.getCenter(shutter).dx),
      );
    }
    expect(
      tester.getCenter(catalog).dx,
      greaterThan(tester.getCenter(shutter).dx),
    );
    expect(find.byKey(const ValueKey<String>('auto-toggle')), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('help-button')), findsOneWidget);
    expect(find.text('Catálogo'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('enrollment keeps undo left and continue right', (tester) async {
    await tester.pumpWidget(
      _captureView(identify: false, onUndo: () {}, onContinue: () {}),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final shutter = find.byKey(const ValueKey<String>('capture-button'));
    final undo = find.byKey(const ValueKey<String>('undo-button'));
    final keep = find.byKey(const ValueKey<String>('continue-button'));
    expect(undo, findsOneWidget);
    expect(keep, findsOneWidget);
    expect(find.byKey(const ValueKey<String>('catalog-button')), findsNothing);
    expect(tester.getCenter(undo).dx, lessThan(tester.getCenter(shutter).dx));
    expect(
      tester.getCenter(keep).dx,
      greaterThan(tester.getCenter(shutter).dx),
    );
    expect(find.text('Deshacer'), findsOneWidget);
    expect(find.text('Continuar'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
