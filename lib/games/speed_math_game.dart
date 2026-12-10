import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

class MathProblem {
  MathProblem(this.text, this.answer, this.options);
  final String text;
  final int answer;
  final List<int> options;

  /// Problems get harder as [level] rises (0-based).
  factory MathProblem.generate(Random rng, int level) {
    final op = level < 2 ? rng.nextInt(2) : rng.nextInt(3);
    final size = 10 + level * 8;
    late int a, b, ans;
    late String sym;
    switch (op) {
      case 0:
        a = rng.nextInt(size) + 1;
        b = rng.nextInt(size) + 1;
        ans = a + b;
        sym = '+';
      case 1:
        a = rng.nextInt(size) + 5;
        b = rng.nextInt(a) + 1;
        ans = a - b;
        sym = '−';
      default:
        a = rng.nextInt(4 + level) + 2;
        b = rng.nextInt(9) + 2;
        ans = a * b;
        sym = '×';
    }
    final opts = <int>{ans};
    while (opts.length < 4) {
      final delta = rng.nextInt(10) - 5;
      final candidate = ans + (delta == 0 ? 10 : delta);
      if (candidate >= 0) opts.add(candidate);
    }
    final list = opts.toList()..shuffle(rng);
    return MathProblem('$a $sym $b', ans, list);
  }
}

/// Answer as many arithmetic problems as possible before time runs out.
/// Consecutive correct answers build a combo multiplier.
class SpeedMathGame extends StatefulWidget {
  const SpeedMathGame({
    super.key,
    required this.seed,
    required this.onFinished,
    this.duration = const Duration(seconds: 45),
  });

  final int seed;
  final Duration duration;
  final GameFinished onFinished;

  @override
  State<SpeedMathGame> createState() => _SpeedMathGameState();
}

class _SpeedMathGameState extends State<SpeedMathGame> {
  late final Random _rng = Random(widget.seed);
  late MathProblem _problem = MathProblem.generate(_rng, 0);
  int _score = 0;
  int _correct = 0;
  int _wrong = 0;
  int _combo = 0;
  bool _done = false;
  int? _flash; // option value that was just picked wrong

  void _pick(int value) {
    if (_done) return;
    setState(() {
      if (value == _problem.answer) {
        _correct++;
        _combo++;
        _score += 50 + 10 * min(_combo - 1, 5);
        _flash = null;
        _problem = MathProblem.generate(_rng, _correct ~/ 4);
      } else {
        _wrong++;
        _combo = 0;
        _flash = value;
      }
    });
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onFinished(
      GameResult(
        gameId: 'speed_math',
        title: 'Speed Maths',
        score: _score,
        summary: '$_correct solved, $_wrong missed',
        lessons: [
          if (_wrong > _correct ~/ 3)
            'Accuracy beats speed: a wrong answer resets your combo. Take half '
                'a second to check.',
          'Mental maths shortcut: for 9 × n, work out 10 × n − n.',
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final combo = min(_combo + 1, 6);
    return SafeArea(
      top: false,
      child: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.page,
            Space.s,
            Space.page,
            Space.l,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AnimatedSwitcher(
                    duration: Motion.duration(context, Motion.standard),
                    transitionBuilder: (c, a) =>
                        ScaleTransition(scale: a, child: c),
                    child: Tag(
                      'Combo ×$combo',
                      key: ValueKey(combo),
                      color: combo > 1 ? Brand.coral : t.textMuted,
                      icon: Icons.local_fire_department_rounded,
                      solid: combo > 1,
                    ),
                  ),
                  const SizedBox(width: Space.s),
                  Expanded(
                    child: Text(
                      '$_correct solved',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySmall,
                    ),
                  ),
                  const SizedBox(width: Space.s),
                  ScoreChip(score: _score),
                ],
              ),
              const SizedBox(height: Space.m),
              CountdownBar(
                duration: widget.duration,
                onExpired: _finish,
                showSeconds: true,
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(vertical: Space.xxxl),
                decoration: BoxDecoration(
                  color: t.tint(Brand.coral, 0.8),
                  borderRadius: BorderRadius.circular(Radii.xl),
                ),
                child: AnimatedSwitcher(
                  duration: Motion.duration(context, Motion.standard),
                  transitionBuilder: (child, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.25),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  ),
                  child: FittedBox(
                    key: ValueKey(_correct),
                    fit: BoxFit.scaleDown,
                    child: Text(
                      _problem.text,
                      textAlign: TextAlign.center,
                      style: context.type.displayLarge!.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ),
              const Spacer(),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                mainAxisSpacing: Space.m,
                crossAxisSpacing: Space.m,
                childAspectRatio: 1.9,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final o in _problem.options)
                    _AnswerButton(
                      key: ValueKey('opt$o'),
                      value: o,
                      wrong: o == _flash,
                      onTap: () => _pick(o),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnswerButton extends StatelessWidget {
  const _AnswerButton({
    super.key,
    required this.value,
    required this.wrong,
    required this.onTap,
  });

  final int value;
  final bool wrong;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Pressable(
      onTap: onTap,
      semanticLabel: '$value',
      child: AnimatedContainer(
        duration: Motion.duration(context, Motion.quick),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: wrong ? t.tint(t.wrong, 1.6) : t.surface,
          borderRadius: BorderRadius.circular(Radii.lg),
          border: Border.all(
            color: wrong ? t.wrong : t.border,
            width: wrong ? 2 : 1.5,
          ),
        ),
        child: Text(
          '$value',
          style: context.type.headlineMedium!.copyWith(
            color: wrong ? t.wrongInk : t.text,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
