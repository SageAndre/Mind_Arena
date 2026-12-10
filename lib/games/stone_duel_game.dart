import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

/// Pure game rules for Stone Duel, kept separate from the UI so they can be
/// unit-tested.
///
/// Players take turns removing 1–3 stones. Whoever takes the LAST stone wins.
/// Winning strategy: always leave your opponent a multiple of 4.
class StoneDuelRules {
  static const maxTake = 3;

  static bool isLosingPosition(int pile) => pile % (maxTake + 1) == 0;

  /// The best move for [pile]: the one that leaves a multiple of 4, if any.
  static int? winningMove(int pile) {
    final m = pile % (maxTake + 1);
    return m == 0 ? null : m;
  }

  /// AI move. With probability [skill] it plays perfectly; otherwise random.
  static int aiMove(int pile, double skill, Random rng) {
    final best = winningMove(pile);
    if (best != null && rng.nextDouble() < skill) return best;
    return 1 + rng.nextInt(min(maxTake, pile));
  }

  /// A starting pile the first player can win with perfect play.
  static int startingPile(Random rng) {
    while (true) {
      final n = 13 + rng.nextInt(11);
      if (!isLosingPosition(n)) return n;
    }
  }
}

/// Best-of-3 Stone Duel against the computer.
class StoneDuelGame extends StatefulWidget {
  const StoneDuelGame({
    super.key,
    required this.seed,
    required this.onFinished,
    this.aiSkill = 0.75,
    this.rounds = 3,
  });

  final int seed;
  final double aiSkill;
  final int rounds;
  final GameFinished onFinished;

  static const pointsPerWin = 300;
  static const pointsPerRound = 50;

  @override
  State<StoneDuelGame> createState() => _StoneDuelGameState();
}

class _StoneDuelGameState extends State<StoneDuelGame> {
  late final Random _rng = Random(widget.seed);
  late int _pile;
  int _round = 0;
  int _wins = 0;
  bool _playerTurn = true;
  bool _roundOver = false;
  String _log = 'Your move. Take 1, 2 or 3 stones.';
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _pile = StoneDuelRules.startingPile(_rng);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _take(int n) {
    if (!_playerTurn || _roundOver || n > _pile) return;
    setState(() {
      _pile -= n;
      _log = 'You took $n.';
      if (_pile == 0) {
        _wins++;
        _roundOver = true;
        _log = 'You took the last stone. You win this round! 🎉';
      } else {
        _playerTurn = false;
      }
    });
    if (!_roundOver) {
      _timer = Timer(const Duration(milliseconds: 750), _aiTurn);
    }
  }

  void _aiTurn() {
    if (!mounted) return;
    final n = StoneDuelRules.aiMove(_pile, widget.aiSkill, _rng);
    setState(() {
      _pile -= n;
      if (_pile == 0) {
        _roundOver = true;
        _log = 'Arena AI took the last $n. AI wins this round.';
      } else {
        _log = 'Arena AI took $n. Your move.';
        _playerTurn = true;
      }
    });
  }

  void _nextRound() {
    _round++;
    if (_round >= widget.rounds) {
      widget.onFinished(
        GameResult(
          gameId: 'stone_duel',
          title: 'Stone Duel',
          score:
              _wins * StoneDuelGame.pointsPerWin +
              widget.rounds * StoneDuelGame.pointsPerRound,
          summary: 'Won $_wins of ${widget.rounds} rounds',
          lessons: const [
            'The key: always leave your opponent a multiple of 4 stones. '
                'Whatever they take (1–3), you can take enough to make 4.',
            'Strategy games reward working backwards from the goal. Try this '
                'when planning essay answers too.',
          ],
        ),
      );
      return;
    }
    setState(() {
      _pile = StoneDuelRules.startingPile(_rng);
      _playerTurn = true;
      _roundOver = false;
      _log = 'Round ${_round + 1}. Your move.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final turnLabel = _roundOver
        ? 'Round over'
        : _playerTurn
        ? 'Your turn'
        : 'Arena AI is thinking…';
    final turnColor = _roundOver
        ? t.textMuted
        : _playerTurn
        ? Brand.amber
        : Brand.blue;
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
                  Expanded(
                    child: Text(
                      'Round ${_round + 1} / ${widget.rounds}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.titleSmall,
                    ),
                  ),
                  const SizedBox(width: Space.s),
                  Tag(
                    'Wins: $_wins',
                    color: Brand.amber,
                    icon: Icons.emoji_events_rounded,
                  ),
                ],
              ),
              const SizedBox(height: Space.s),
              Text(
                'Take turns removing 1–3 stones. Take the LAST stone to win.',
                style: context.type.bodySmall,
              ),
              const Spacer(),
              Center(
                child: AnimatedContainer(
                  duration: Motion.duration(context, Motion.standard),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.m,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: t.tint(turnColor, 1.2),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    turnLabel,
                    style: context.type.labelLarge!.copyWith(
                      color: t.ink(turnColor),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: Space.l),
              Semantics(
                key: const ValueKey('stonePile'),
                label: 'Stones left',
                value: '$_pile',
                excludeSemantics: true,
                child: AnimatedSwitcher(
                  duration: Motion.duration(context, Motion.standard),
                  transitionBuilder: (c, a) =>
                      ScaleTransition(scale: a, child: c),
                  child: Text(
                    '$_pile',
                    key: ValueKey(_pile),
                    textAlign: TextAlign.center,
                    style: context.type.displayLarge,
                  ),
                ),
              ),
              Text(
                'stones left',
                textAlign: TextAlign.center,
                style: context.type.bodySmall,
              ),
              const SizedBox(height: Space.xl),
              Container(
                padding: const EdgeInsets.all(Space.l),
                decoration: BoxDecoration(
                  color: t.tint(Brand.amber, 0.7),
                  borderRadius: BorderRadius.circular(Radii.xl),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < _pile; i++)
                      TweenAnimationBuilder<double>(
                        key: ValueKey('stone$i'),
                        tween: Tween(begin: 0, end: 1),
                        duration: Motion.duration(context, Motion.standard),
                        curve: Curves.easeOutBack,
                        builder: (context, v, child) =>
                            Transform.scale(scale: v, child: child),
                        child: Container(
                          width: 24,
                          height: 22,
                          decoration: BoxDecoration(
                            color: i.isEven
                                ? Brand.amber
                                : Color.lerp(Brand.amber, Colors.white, 0.25),
                            borderRadius: const BorderRadius.all(
                              Radius.elliptical(12, 11),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Spacer(),
              AnimatedSwitcher(
                duration: Motion.duration(context, Motion.standard),
                child: Text(
                  _log,
                  key: ValueKey(_log),
                  textAlign: TextAlign.center,
                  style: context.type.titleMedium,
                ),
              ),
              const SizedBox(height: Space.l),
              if (_roundOver)
                FilledButton(
                  onPressed: _nextRound,
                  child: Text(
                    _round + 1 >= widget.rounds ? 'See results' : 'Next round',
                  ),
                )
              else
                Row(
                  children: [
                    for (var n = 1; n <= StoneDuelRules.maxTake; n++) ...[
                      if (n > 1) const SizedBox(width: Space.m),
                      Expanded(
                        child: FilledButton(
                          key: ValueKey('take$n'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 64),
                            padding: const EdgeInsets.symmetric(
                              horizontal: Space.s,
                            ),
                            backgroundColor: Brand.amber,
                            foregroundColor: const Color(0xFF20243A),
                          ),
                          onPressed: _playerTurn && n <= _pile
                              ? () => _take(n)
                              : null,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text('Take $n'),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
