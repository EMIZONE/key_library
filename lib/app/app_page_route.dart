import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// Slide + fade page transition used across the app. Honors the system
/// "reduce motion" accessibility setting.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder, super.settings})
    : super(
        transitionDuration: AppMotion.page,
        reverseTransitionDuration: AppMotion.pageReverse,
        pageBuilder: (BuildContext context, _, _) => builder(context),
        transitionsBuilder:
            (
              BuildContext context,
              Animation<double> animation,
              Animation<double> secondaryAnimation,
              Widget child,
            ) {
              return SlideFadePageTransitionsBuilder.buildSlideFade(
                context,
                animation,
                child,
                begin: const Offset(0.06, 0.025),
              );
            },
      );
}

/// Applies the same slide + fade to imperative Navigator pushes.
class SlideFadePageTransitionsBuilder extends PageTransitionsBuilder {
  const SlideFadePageTransitionsBuilder();

  static Widget buildSlideFade(
    BuildContext context,
    Animation<double> animation,
    Widget child, {
    Offset begin = const Offset(0.055, 0.02),
  }) {
    if (reduceMotionOf(context)) return child;
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppMotion.standard,
      reverseCurve: AppMotion.exit,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(begin: begin, end: Offset.zero).animate(curved),
        child: child,
      ),
    );
  }

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return buildSlideFade(context, animation, child);
  }
}
