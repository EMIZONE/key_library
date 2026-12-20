import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/reference_library_item.dart';
import 'package:offline_key_identifier/features/catalog/reference_library_view.dart';

Uint8List _png() {
  return Uint8List.fromList(
    base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
    ),
  );
}

List<double> _vector() {
  return <double>[
    for (var i = 0; i < 768; i++)
      i.isEven ? 0.02 * ((i % 20) / 20.0) : -0.01 * ((i % 13) / 13.0),
  ];
}

void main() {
  testWidgets(
    'reference library shows thumbnails, placeholders, and profile/detection tabs',
    (tester) async {
      final png = _png();
      final items = <ReferenceLibraryItem>[
        ReferenceLibraryItem(
          sampleIndex: 0,
          vector: _vector(),
          createdAtMs: 1000,
          thumbnailJpeg: png,
          diagnosticJpeg: png,
        ),
        ReferenceLibraryItem(
          sampleIndex: 1,
          vector: _vector(),
          createdAtMs: 2000,
        ),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReferenceLibraryCard(items: items, referenceCount: 2),
            ),
          ),
        ),
      );
      expect(find.text('Ref 1'), findsOneWidget);
      expect(find.text('Ref 2'), findsOneWidget);
      expect(find.text('Sin foto'), findsOneWidget);
      expect(
        find.text(
          '1 de 2 fotos de referencia guardadas de forma privada en este dispositivo para esta llave. Toca una para revisar la foto y su perfil de dientes.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey<String>('reference-photo-0')));
      await tester.pumpAndSettle();
      expect(find.text('Referencia 1'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('reference-tab-photo')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('reference-tab-profile')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('reference-tab-detection')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('reference-photo-image')),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('reference-tab-profile')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('single-teeth-profile-chart')),
        findsOneWidget,
      );
      expect(
        find.textContaining(
          'Geometría derivada del descriptor de referencia guardado',
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('reference-tab-detection')),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('reference-detection-image')),
        findsOneWidget,
      );
      expect(find.textContaining('Overlay de detección'), findsOneWidget);
    },
  );

  testWidgets(
    'legacy reference without a photo opens directly on its teeth profile',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: ReferencePhotoViewerScreen(
            item: ReferenceLibraryItem(
              sampleIndex: 2,
              vector: _vector(),
              createdAtMs: 1000,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Referencia 3'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('single-teeth-profile-chart')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('reference-tab-detection')),
        findsNothing,
      );
    },
  );
}
