import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/app_dependencies.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/domain/ports/camera_capture.dart';
import 'package:offline_key_identifier/domain/ports/image_preprocessor.dart';
import 'package:offline_key_identifier/domain/use_cases/enroll_key.dart';
import 'package:offline_key_identifier/domain/use_cases/identify_key.dart';
import 'package:offline_key_identifier/features/catalog/enroll_screen.dart';
import 'package:offline_key_identifier/l10n/app_strings.dart';
import 'package:offline_key_identifier/services/matching/enrollment_policy.dart';
import 'package:offline_key_identifier/services/matching/match_decision_policy.dart';
import 'package:offline_key_identifier/services/ml/pipeline_config.dart';

import '../support/fakes.dart';

List<double> _unitVector(int dimensions) {
  return <double>[1.0, ...List<double>.filled(dimensions - 1, 0.0)];
}

RawPreviewFrame _texturedPreviewFrame() {
  const width = 16;
  const height = 16;
  final bytes = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final value = (x + y).isEven ? 60 : 180;
      final offset = (y * width + x) * 4;
      bytes[offset] = value;
      bytes[offset + 1] = value;
      bytes[offset + 2] = value;
      bytes[offset + 3] = 255;
    }
  }
  return RawPreviewFrame(
    width: width,
    height: height,
    format: CameraPixelFormat.bgra8888,
    planes: <Uint8List>[bytes],
    bytesPerRow: const <int>[width * 4],
    bytesPerPixel: const <int>[4],
    timestampMs: 1,
  );
}

RawPreviewFrame _previewFrame() {
  const width = 4;
  const height = 4;
  final bytes = Uint8List(width * height * 4);
  for (var i = 0; i < bytes.length; i += 4) {
    bytes[i] = 120;
    bytes[i + 1] = 120;
    bytes[i + 2] = 125;
    bytes[i + 3] = 255;
  }
  return RawPreviewFrame(
    width: width,
    height: height,
    format: CameraPixelFormat.bgra8888,
    planes: <Uint8List>[bytes],
    bytesPerRow: const <int>[width * 4],
    bytesPerPixel: const <int>[4],
    timestampMs: 1,
  );
}

AppDependencies _dependencies({
  required FakeCameraCapture camera,
  required FakeImagePreprocessor preprocessor,
  required FakeEmbeddingExtractor extractor,
  required FakeKeyProfileRepository repository,
  required FakeVectorScorer scorer,
}) {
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

Future<void> _pumpCapture(
  WidgetTester tester,
  FakeCameraCapture camera,
  AppDependencies dependencies, {
  Locale? locale,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: locale == null
          ? null
          : const <LocalizationsDelegate<Object>>[AppStringsDelegate()],
      home: EnrollScreen(dependencies: dependencies),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

Future<void> _takeShot(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey<String>('capture-button')));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  testWidgets(
    'status pill stays above the capture button and says framing ready',
    (tester) async {
      final camera = FakeCameraCapture();
      final dependencies = _dependencies(
        camera: camera,
        preprocessor: FakeImagePreprocessor(
          PreprocessSuccess(testProcessedImage()),
        ),
        extractor: FakeEmbeddingExtractor(
          dimensions: PipelineContract.dimensions,
          vector: _unitVector(PipelineContract.dimensions),
        ),
        repository: FakeKeyProfileRepository(),
        scorer: FakeVectorScorer(),
      );

      await _pumpCapture(tester, camera, dependencies);
      await tester.pump();
      camera.emitFrame(_texturedPreviewFrame());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Encuadre listo'), findsOneWidget);
      final pill = tester.getRect(
        find.byKey(const ValueKey<String>('camera-feedback')),
      );
      final shutter = tester.getRect(
        find.byKey(const ValueKey<String>('capture-button')),
      );
      expect(pill.bottom, lessThan(shutter.top - 80));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('capture feedback and help switch to English', (tester) async {
    final camera = FakeCameraCapture(
      photos: <CapturedPhoto>[
        CapturedPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3])),
      ],
    );
    final preprocessor = FakeImagePreprocessor(
      PreprocessFailure(qualityWith(CaptureIssue.keyNotFound)),
    );
    final dependencies = _dependencies(
      camera: camera,
      preprocessor: preprocessor,
      extractor: FakeEmbeddingExtractor(
        dimensions: PipelineContract.dimensions,
        vector: _unitVector(PipelineContract.dimensions),
      ),
      repository: FakeKeyProfileRepository(),
      scorer: FakeVectorScorer(),
    );

    await _pumpCapture(
      tester,
      camera,
      dependencies,
      locale: const Locale('en'),
    );
    expect(find.text('Capture reference key'), findsOneWidget);
    await _takeShot(tester);
    expect(find.text('Position blade'), findsOneWidget);
    expect(find.text('Coloca la pala'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('camera-feedback')));
    await tester.pumpAndSettle();
    expect(find.textContaining('No blade was found'), findsOneWidget);
    expect(find.text('How to capture a key'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('framing ready pill is translated to English', (tester) async {
    final camera = FakeCameraCapture();
    final dependencies = _dependencies(
      camera: camera,
      preprocessor: FakeImagePreprocessor(
        PreprocessSuccess(testProcessedImage()),
      ),
      extractor: FakeEmbeddingExtractor(
        dimensions: PipelineContract.dimensions,
        vector: _unitVector(PipelineContract.dimensions),
      ),
      repository: FakeKeyProfileRepository(),
      scorer: FakeVectorScorer(),
    );
    await _pumpCapture(
      tester,
      camera,
      dependencies,
      locale: const Locale('en'),
    );
    await tester.pump();
    camera.emitFrame(_texturedPreviewFrame());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('Framing ready'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets(
    'rejection stays visible as one compact pill until a retry succeeds',
    (tester) async {
      final camera = FakeCameraCapture(
        photos: <CapturedPhoto>[
          CapturedPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3])),
          CapturedPhoto(bytes: Uint8List.fromList(<int>[4, 5, 6])),
        ],
      );
      final preprocessor = FakeImagePreprocessor(
        PreprocessFailure(qualityWith(CaptureIssue.keyNotFound)),
      );
      final extractor = FakeEmbeddingExtractor(
        dimensions: PipelineContract.dimensions,
        vector: _unitVector(PipelineContract.dimensions),
      );
      final repository = FakeKeyProfileRepository();
      final scorer = FakeVectorScorer();
      final dependencies = _dependencies(
        camera: camera,
        preprocessor: preprocessor,
        extractor: extractor,
        repository: repository,
        scorer: scorer,
      );

      await _pumpCapture(tester, camera, dependencies);
      expect(
        find.byKey(const ValueKey<String>('reference-counter')),
        findsOneWidget,
      );
      expect(find.text('0 / 5'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('enrollment-form')),
        findsNothing,
      );

      await _takeShot(tester);
      expect(camera.captureCalls, 1);
      expect(
        find.byKey(const ValueKey<String>('shot-rejected-banner')),
        findsOneWidget,
      );
      expect(find.text('Coloca la pala'), findsOneWidget);
      expect(find.text('0 / 5'), findsOneWidget);

      // A live preview update must not overwrite the persistent rejection.
      camera.emitFrame(_previewFrame());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.byKey(const ValueKey<String>('shot-rejected-banner')),
        findsOneWidget,
      );
      expect(find.text('Coloca la pala'), findsOneWidget);
      expect(find.text('0 / 5'), findsOneWidget);

      preprocessor.outcome = PreprocessSuccess(testProcessedImage());
      await _takeShot(tester);
      expect(camera.captureCalls, 2);
      expect(
        find.byKey(const ValueKey<String>('shot-rejected-banner')),
        findsNothing,
      );
      expect(find.text('1 / 5'), findsOneWidget);
      expect(find.text('Capturada ✓'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    },
  );

  testWidgets('long rejection explanation lives behind the status pill', (
    tester,
  ) async {
    final camera = FakeCameraCapture(
      photos: <CapturedPhoto>[
        CapturedPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3])),
      ],
    );
    final preprocessor = FakeImagePreprocessor(
      PreprocessSuccess(testProcessedImage()),
    );
    final extractor = FakeEmbeddingExtractor(
      dimensions: 3,
      vector: const <double>[1, 0, 0],
    );
    final repository = FakeKeyProfileRepository();
    final scorer = FakeVectorScorer();
    final dependencies = _dependencies(
      camera: camera,
      preprocessor: preprocessor,
      extractor: extractor,
      repository: repository,
      scorer: scorer,
    );

    await _pumpCapture(tester, camera, dependencies);
    await _takeShot(tester);

    expect(
      find.byKey(const ValueKey<String>('shot-rejected-banner')),
      findsOneWidget,
    );
    expect(find.text('Dientes ilegibles · Tomas conservadas'), findsOneWidget);
    expect(find.text('Prueba otro ángulo · Tomas conservadas'), findsNothing);
    expect(find.text('0 / 5'), findsOneWidget);
    expect(find.textContaining('tamaño inesperado'), findsNothing);

    await tester.tap(find.byKey(const ValueKey<String>('camera-feedback')));
    await tester.pumpAndSettle();
    expect(find.textContaining('tamaño inesperado'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('details stage keeps accepted shots and returns to capture', (
    tester,
  ) async {
    final camera = FakeCameraCapture(
      photos: <CapturedPhoto>[
        CapturedPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3])),
        CapturedPhoto(bytes: Uint8List.fromList(<int>[4, 5, 6])),
      ],
    );
    final preprocessor = FakeImagePreprocessor(
      PreprocessSuccess(testProcessedImage()),
    );
    final extractor = FakeEmbeddingExtractor(
      dimensions: PipelineContract.dimensions,
      vector: _unitVector(PipelineContract.dimensions),
    );
    final repository = FakeKeyProfileRepository();
    final scorer = FakeVectorScorer();
    final dependencies = _dependencies(
      camera: camera,
      preprocessor: preprocessor,
      extractor: extractor,
      repository: repository,
      scorer: scorer,
    );

    await _pumpCapture(tester, camera, dependencies);
    await _takeShot(tester);
    await _takeShot(tester);
    expect(find.text('2 / 5'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey<String>('continue-button')));
    await tester.pumpAndSettle();
    expect(find.text('2 capturas listas'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('save-key-button')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('capture-button')), findsNothing);
    // Let the offstage camera finish cancelling its preview subscription.
    await tester.pump(const Duration(milliseconds: 50));
    expect(camera.pauseCalls, 1);

    await tester.dragUntilVisible(
      find.text('Añadir otra toma'),
      find.byType(ListView),
      const Offset(0, -120),
    );
    await tester.tap(find.text('Añadir otra toma'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('2 / 5'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('capture-button')),
      findsOneWidget,
    );
    expect(camera.initializeCalls, greaterThanOrEqualTo(2));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('captures all five shots and saves every reference', (
    tester,
  ) async {
    final camera = FakeCameraCapture(
      photos: <CapturedPhoto>[
        for (var i = 0; i < 5; i++)
          CapturedPhoto(bytes: Uint8List.fromList(<int>[i + 1, 2, 3])),
      ],
    );
    final preprocessor = FakeImagePreprocessor(
      PreprocessSuccess(testProcessedImage()),
    );
    final extractor = FakeEmbeddingExtractor(
      dimensions: PipelineContract.dimensions,
      vector: _unitVector(PipelineContract.dimensions),
    );
    final repository = FakeKeyProfileRepository();
    final scorer = FakeVectorScorer();
    final dependencies = _dependencies(
      camera: camera,
      preprocessor: preprocessor,
      extractor: extractor,
      repository: repository,
      scorer: scorer,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            return Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<Object?>(
                        builder: (_) =>
                            EnrollScreen(dependencies: dependencies),
                      ),
                    );
                  },
                  child: const Text('Open enrollment'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.text('Open enrollment'));
    await tester.pumpAndSettle();
    for (var shot = 1; shot <= 5; shot++) {
      await _takeShot(tester);
      expect(find.text('$shot / 5'), findsOneWidget, reason: 'shot $shot');
    }
    expect(camera.captureCalls, 5);
    // The fifth shot is a similar angle: accepted with a non-blocking note.
    expect(find.text('Capturada ✓ · Ángulo similar'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('shot-rejected-banner')),
      findsNothing,
    );
    // At five references the shutter no longer captures.
    await tester.tap(
      find.byKey(const ValueKey<String>('capture-button')),
      warnIfMissed: false,
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(camera.captureCalls, 5);

    await tester.tap(find.byKey(const ValueKey<String>('continue-button')));
    await tester.pumpAndSettle();
    expect(find.text('5 capturas listas'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'KW-42');
    await tester.pump();
    final saveButton = find.byKey(const ValueKey<String>('save-key-button'));
    await tester.ensureVisible(saveButton);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(find.text('Open enrollment'), findsOneWidget);
    expect(repository.profiles, hasLength(1));
    expect(repository.profiles.values.single.keywayCode, 'KW-42');
    expect(repository.embeddings.values.single.values.single.sampleCount, 5);
    final refs = repository.referenceSamples.values.single.values.single;
    expect(refs, hasLength(5));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('capture fills a phone viewport and forwards the guide region', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final camera = FakeCameraCapture(
      photos: <CapturedPhoto>[
        CapturedPhoto(bytes: Uint8List.fromList(<int>[1, 2, 3])),
      ],
    );
    final preprocessor = FakeImagePreprocessor(
      PreprocessSuccess(testProcessedImage()),
    );
    final extractor = FakeEmbeddingExtractor(
      dimensions: PipelineContract.dimensions,
      vector: _unitVector(PipelineContract.dimensions),
    );
    final dependencies = _dependencies(
      camera: camera,
      preprocessor: preprocessor,
      extractor: extractor,
      repository: FakeKeyProfileRepository(),
      scorer: FakeVectorScorer(),
    );

    await _pumpCapture(tester, camera, dependencies);
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey<String>('capture-button')),
      findsOneWidget,
    );
    expect(find.text('0 / 5'), findsOneWidget);

    await _takeShot(tester);
    expect(tester.takeException(), isNull);
    expect(preprocessor.lastRegion, isNotNull);
    expect(preprocessor.lastRegion!.isUsable, isTrue);
    expect(preprocessor.lastRegion!.width, greaterThan(0.2));
    expect(find.text('1 / 5'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
