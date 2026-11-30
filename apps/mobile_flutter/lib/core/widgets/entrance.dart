import 'package:event_tree/core/theme/tokens.dart';
import 'package:flutter/material.dart';

/// Fades [child] in while it rises a little, [index] steps after the
/// screen opens, so a form builds itself top to bottom.
///
/// Plays once. Skipped when the phone asks for less motion.
class Entrance extends StatelessWidget {
  /// Animates [child] in after [index] steps of [step].
  const new({
    required this.child,
    this.index = 0,
    this.step = const Duration(milliseconds: 60),
    this.offset = 24,
    super.key,
  });

  /// What comes in.
  final Widget child;

  /// Its place in the order; later items wait longer.
  final int index;

  /// The wait between one item and the next.
  final Duration step;

  /// How far below its place it starts, in logical pixels.
  final double offset;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    const run = Duration(milliseconds: 420);
    final total = run + step * index;
    final start = (step * index).inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: AppMotion.easeOut),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, offset * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// Springs [child] up from small with a little overshoot, once.
class PopIn extends StatelessWidget {
  /// Pops [child] in after [delay].
  const new({required this.child, this.delay = Duration.zero, super.key});

  /// What pops in.
  final Widget child;

  /// How long to wait first.
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    const run = Duration(milliseconds: 700);
    final total = run + delay;
    final start = delay.inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.elasticOut),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0, 1),
        child: Transform.scale(scale: 0.4 + 0.6 * t, child: child),
      ),
      child: child,
    );
  }
}

/// Shrinks [child] a touch while it is pressed, so buttons feel pushed.
class PressScale extends StatefulWidget {
  /// Wraps a tappable [child].
  const new({required this.child, super.key});

  /// The button.
  final Widget child;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _set(true),
    onPointerUp: (_) => _set(false),
    onPointerCancel: (_) => _set(false),
    child: AnimatedScale(
      scale: _down ? 0.96 : 1,
      duration: AppMotion.fast,
      curve: AppMotion.easeOut,
      child: widget.child,
    ),
  );
}
