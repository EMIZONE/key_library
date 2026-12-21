import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Shared motion tokens for the whole app.
///
/// Keeping durations and curves in one place makes the interface feel
/// consistent and lets every animation be disabled at once when the system
/// asks to reduce motion. Prefer [motionDuration] over reading a duration
/// directly so that accessibility setting is always honoured.
abstract final class AppMotion {
  /// Very small state changes (colour swaps, ripples, dots).
  static const Duration fast = Duration(milliseconds: 160);

  /// Default transition for in-place changes (pills, chips, cards).
  static const Duration medium = Duration(milliseconds: 220);

  /// Larger reveals (sheets, detail surfaces, empty/loaded swaps).
  static const Duration slow = Duration(milliseconds: 300);

  static const Duration page = Duration(milliseconds: 300);
  static const Duration pageReverse = Duration(milliseconds: 240);
  static const Duration sheet = Duration(milliseconds: 280);
  static const Duration sheetReverse = Duration(milliseconds: 200);

  /// Count-up animation for similarity percentages.
  static const Duration countUp = Duration(milliseconds: 650);

  /// Delay between staggered items (catalog rows, ranked results).
  static const Duration staggerStep = Duration(milliseconds: 28);

  /// Shake used when a PIN is rejected.
  static const Duration shake = Duration(milliseconds: 420);

  static const Curve standard = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutBack;
  static const Curve exit = Curves.easeInCubic;
}

/// True when the platform asks apps to minimise motion.
bool reduceMotionOf(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Returns [duration] unless the user asked the system to reduce motion, in
/// which case animations collapse to zero length.
Duration motionDuration(BuildContext context, Duration duration) =>
    reduceMotionOf(context) ? Duration.zero : duration;

/// Standard bottom-sheet timing.
const AnimationStyle kAppSheetAnimationStyle = AnimationStyle(
  duration: AppMotion.sheet,
  reverseDuration: AppMotion.sheetReverse,
);

/// Staggered fade + slide reveal used by catalog rows and ranked results.
///
/// Items whose [index] is above [maxStaggerIndex] (or with [enabled] false)
/// render their child directly, so long lazy lists do not pay for animation
/// wrappers while scrolling.
class MotionReveal extends StatefulWidget {
  const MotionReveal({
    super.key,
    required this.index,
    required this.child,
    this.offset = const Offset(0, 0.04),
    this.maxStaggerIndex = 8,
    this.stagger = AppMotion.staggerStep,
    this.duration = AppMotion.medium,
    this.enabled = true,
  });

  final int index;
  final Widget child;
  final Offset offset;
  final int maxStaggerIndex;
  final Duration stagger;
  final Duration duration;
  final bool enabled;

  @override
  State<MotionReveal> createState() => _MotionRevealState();
}

class _MotionRevealState extends State<MotionReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _curved;
  late final Animation<Offset> _slide;
  Timer? _delay;
  bool _immediate = false;

  bool get _skipped => !widget.enabled || widget.index > widget.maxStaggerIndex;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _curved = CurvedAnimation(parent: _controller, curve: AppMotion.standard);
    _slide = Tween<Offset>(
      begin: widget.offset,
      end: Offset.zero,
    ).animate(_curved);
    if (_skipped) {
      _immediate = true;
      _controller.value = 1;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_immediate || _controller.isAnimating || _controller.isCompleted) {
      return;
    }
    if (reduceMotionOf(context)) {
      _immediate = true;
      _controller.value = 1;
      return;
    }
    final delay =
        widget.stagger * widget.index.clamp(0, widget.maxStaggerIndex);
    if (delay <= Duration.zero) {
      _controller.forward();
      return;
    }
    _delay = Timer(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _curved.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_immediate) return widget.child;
    return FadeTransition(
      opacity: _curved,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
