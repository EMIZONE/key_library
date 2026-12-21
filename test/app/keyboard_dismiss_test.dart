import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/keyboard_dismiss.dart';

void main() {
  testWidgets('tocar fuera de un campo de texto le quita el foco', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: <Widget>[
              TextField(
                controller: controller,
                focusNode: focusNode,
                onTapOutside: dismissKeyboardOnTapOutside,
              ),
              const SizedBox(height: 200),
              const Text('fuera del campo'),
            ],
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    await tester.tap(find.text('fuera del campo'));
    await tester.pump();
    expect(focusNode.hasFocus, isFalse);
  });

  testWidgets('tocar dentro del campo de texto conserva el foco', (
    tester,
  ) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              onTapOutside: dismissKeyboardOnTapOutside,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);

    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);
  });
}
