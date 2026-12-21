import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/app_page_route.dart';
import 'package:offline_key_identifier/app/motion.dart';

Widget _withReduceMotion({required bool reduce, required Widget child}) {
  return MaterialApp(
    theme: ThemeData(
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: SlideFadePageTransitionsBuilder(),
          TargetPlatform.iOS: SlideFadePageTransitionsBuilder(),
          TargetPlatform.macOS: SlideFadePageTransitionsBuilder(),
          TargetPlatform.windows: SlideFadePageTransitionsBuilder(),
          TargetPlatform.linux: SlideFadePageTransitionsBuilder(),
        },
      ),
    ),
    builder: (BuildContext context, Widget? navigator) {
      return MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
        child: navigator ?? const SizedBox.shrink(),
      );
    },
    home: child,
  );
}

void main() {
  test('motion tokens stay ordered and positive', () {
    expect(AppMotion.fast, greaterThan(Duration.zero));
    expect(
      AppMotion.fast.inMilliseconds,
      lessThan(AppMotion.medium.inMilliseconds),
    );
    expect(
      AppMotion.medium.inMilliseconds,
      lessThanOrEqualTo(AppMotion.slow.inMilliseconds),
    );
    expect(AppMotion.page, greaterThan(Duration.zero));
    expect(AppMotion.countUp, greaterThan(Duration.zero));
  });

  testWidgets('motionDuration collapses to zero with reduce motion', (
    tester,
  ) async {
    Duration? normal;
    Duration? reduced;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            normal = motionDuration(context, AppMotion.medium);
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: Builder(
                builder: (BuildContext context) {
                  reduced = motionDuration(context, AppMotion.medium);
                  return const SizedBox.shrink();
                },
              ),
            );
          },
        ),
      ),
    );
    expect(normal, AppMotion.medium);
    expect(reduced, Duration.zero);
  });

  testWidgets('AppPageRoute slides and fades pages by default', (tester) async {
    await tester.pumpWidget(
      _withReduceMotion(
        reduce: false,
        child: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  AppPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('DESTINO')),
                  ),
                ),
                child: const Text('ABRIR'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ABRIR'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      find.ancestor(
        of: find.text('DESTINO'),
        matching: find.byType(FadeTransition),
      ),
      findsWidgets,
    );
    expect(
      find.ancestor(
        of: find.text('DESTINO'),
        matching: find.byType(SlideTransition),
      ),
      findsWidgets,
    );
    await tester.pumpAndSettle();
    expect(find.text('DESTINO'), findsOneWidget);
  });

  testWidgets('AppPageRoute skips the transition when motion is reduced', (
    tester,
  ) async {
    await tester.pumpWidget(
      _withReduceMotion(
        reduce: true,
        child: Builder(
          builder: (BuildContext context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push<void>(
                  AppPageRoute<void>(
                    builder: (_) => const Scaffold(body: Text('DESTINO')),
                  ),
                ),
                child: const Text('ABRIR'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ABRIR'));
    await tester.pump();
    await tester.pump();
    expect(find.text('DESTINO'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('DESTINO'),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.text('DESTINO'),
        matching: find.byType(SlideTransition),
      ),
      findsNothing,
    );
  });

  testWidgets('MotionReveal renders its child directly when reduced', (
    tester,
  ) async {
    await tester.pumpWidget(
      _withReduceMotion(
        reduce: true,
        child: const MotionReveal(index: 0, child: Text('FILA')),
      ),
    );
    expect(find.text('FILA'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('FILA'),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(
      find.ancestor(
        of: find.text('FILA'),
        matching: find.byType(SlideTransition),
      ),
      findsNothing,
    );
  });
}
