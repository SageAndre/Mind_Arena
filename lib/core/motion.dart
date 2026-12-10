import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

/// Mind Arena motion tokens. Every animation takes its duration and curve
/// from here, so the app moves with one rhythm:
///
/// * [quick]: direct feedback to a touch (press, select, toggle).
/// * [standard]: something on screen changing (tabs, panels, answers).
/// * [gentle]: things arriving or filling (entrances, progress, counters).
///
/// When the phone asks for reduced motion (accessibility settings),
/// [duration] returns zero, so things appear in their final state at once.
abstract final class Motion {
  static const quick = Duration(milliseconds: 120);
  static const standard = Duration(milliseconds: 260);
  static const gentle = Duration(milliseconds: 520);
  static const fill = Duration(milliseconds: 900);

  /// Delay between items of a staggered entrance.
  static const stagger = Duration(milliseconds: 45);

  /// Most motion: quick to start, settles softly.
  static const ease = Curves.easeOutCubic;

  /// Arrivals with a little life (answer feedback, rewards). Overshoots
  /// slightly; never used for layout that must not overshoot.
  static const lively = Curves.easeOutBack;

  /// True when the phone asks for less motion.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d], or zero when the phone asks for less motion.
  static Duration duration(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;

  /// A light tap felt on selection changes (tabs, options).
  static void selectionTick() => HapticFeedback.selectionClick();

  /// Felt when an answer is marked: light for right, heavier for wrong.
  static void answerTick({required bool correct}) =>
      correct ? HapticFeedback.lightImpact() : HapticFeedback.mediumImpact();
}

/// Fades and lifts its child into place the first time it is shown. Pass
/// an [index] to stagger a list of items; later items wait a little longer,
/// up to a cap so long lists never feel slow.
class Reveal extends StatefulWidget {
  const Reveal({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  /// Items after this many all start together.
  static const maxStagger = 6;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin {
  // The stagger delay is the start of the curve, not a timer, so nothing is
  // left pending if the item goes away first.
  late final Duration _wait =
      Motion.stagger * widget.index.clamp(0, Reveal.maxStagger);
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Motion.gentle + _wait,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Interval(
      _wait.inMicroseconds / _c.duration!.inMicroseconds,
      1,
      curve: Motion.ease,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, 14 * (1 - _t.value)),
          child: child,
        ),
      ),
    );
  }
}

/// A whole number that counts up to [value] when it first appears and
/// whenever it changes. [format] turns the number into text.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    this.style,
    this.format,
    this.semanticsLabel,
  });

  final int value;
  final TextStyle? style;
  final String Function(int)? format;
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final show = format ?? (v) => '$v';
    return Semantics(
      label: semanticsLabel ?? show(value),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: Motion.duration(context, Motion.fill),
        curve: Motion.ease,
        builder: (context, v, _) => Text(show(v.round()), style: style),
      ),
    );
  }
}
