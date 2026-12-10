import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/theme.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

enum _Phase { showing, recalling, feedback }

/// Memorise the lit tiles, then tap them from memory. Each round adds a tile.
class MemoryGridGame extends StatefulWidget {
  const MemoryGridGame({
    super.key,
    required this.seed,
    required this.onFinished,
    this.rounds = 5,
    this.lives = 2,
  });

  final int seed;
  final int rounds;
  final int lives;
  final GameFinished onFinished;

  static const gridSize = 4;
  static const pointsPerTile = 40;
  static const perfectBonus = 100;

  @override
  State<MemoryGridGame> createState() => _MemoryGridGameState();
}

class _MemoryGridGameState extends State<MemoryGridGame> {
  late final Random _rng = Random(widget.seed);
  late int _lives = widget.lives;
  int _round = 0;
  int _level = 0; // extra tiles beyond the starting 3
  int _score = 0;
  int _perfectRounds = 0;
  Set<int> _targets = {};
  final Set<int> _hits = {};
  int? _miss;
  final _roundPerfect = <bool>[]; // for the progress indicator only
  _Phase _phase = _Phase.showing;
  Timer? _timer;

  int get _cells => MemoryGridGame.gridSize * MemoryGridGame.gridSize;

  @override
  void initState() {
    super.initState();
    _startRound();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startRound() {
    final count = 3 + _level;
    final cells = List.generate(_cells, (i) => i)..shuffle(_rng);
    setState(() {
      _targets = cells.take(count).toSet();
      _hits.clear();
      _miss = null;
      _phase = _Phase.showing;
    });
    _timer = Timer(Duration(milliseconds: 1200 + 200 * count), () {
      if (mounted) setState(() => _phase = _Phase.recalling);
    });
  }

  void _tap(int cell) {
    if (_phase != _Phase.recalling || _hits.contains(cell)) return;
    if (_targets.contains(cell)) {
      setState(() {
        _hits.add(cell);
        _score += MemoryGridGame.pointsPerTile;
      });
      if (_hits.length == _targets.length) {
        _score += MemoryGridGame.perfectBonus;
        _perfectRounds++;
        _level++;
        _endRound();
      }
    } else {
      setState(() {
        _miss = cell;
        _lives--;
      });
      _endRound();
    }
  }

  void _endRound() {
    setState(() {
      _phase = _Phase.feedback;
      _roundPerfect.add(_miss == null);
    });
    _timer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted) return;
      _round++;
      if (_round >= widget.rounds || _lives <= 0) {
        widget.onFinished(
          GameResult(
            gameId: 'memory_grid',
            title: 'Memory Grid',
            score: _score,
            summary:
                '$_perfectRounds of $_round rounds perfect '
                '(up to ${3 + _level} tiles)',
            lessons: const [
              'Chunking: group tiles into shapes or lines ("an L in the '
                  'corner") instead of remembering single squares.',
              'The same trick works for revision: group facts into meaningful '
                  'clusters.',
            ],
          ),
        );
      } else {
        _startRound();
      }
    });
  }

  Color _tileColor(ArenaTokens t, int i) {
    switch (_phase) {
      case _Phase.showing:
        return _targets.contains(i) ? Brand.teal : t.surface;
      case _Phase.recalling:
        return _hits.contains(i) ? Brand.teal : t.surface;
      case _Phase.feedback:
        if (i == _miss) return t.wrong;
        if (_hits.contains(i)) return Brand.teal;
        if (_targets.contains(i)) return t.tint(Brand.teal, 3);
        return t.surface;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final status = switch (_phase) {
      _Phase.showing => 'Memorise the glowing tiles',
      _Phase.recalling =>
        'Tap the ${_targets.length} tiles you saw · ${_hits.length}/${_targets.length}',
      _Phase.feedback => _miss == null ? 'Perfect round!' : 'Missed one!',
    };
    final statusColor = switch (_phase) {
      _Phase.showing => t.ink(Brand.teal),
      _Phase.recalling => t.text,
      _Phase.feedback => _miss == null ? t.correctInk : t.wrongInk,
    };
    return SafeArea(
      top: false,
      child: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            Space.page,
            Space.s,
            Space.page,
            Space.xl,
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: QuestionProgress(
                      total: widget.rounds,
                      current: min(_round, widget.rounds - 1),
                      outcomes: _roundPerfect,
                    ),
                  ),
                  const SizedBox(width: Space.l),
                  for (var i = 0; i < widget.lives; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: Icon(
                        i < _lives
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: t.wrong,
                        size: 20,
                      ),
                    ),
                  const SizedBox(width: Space.s),
                  ScoreChip(score: _score),
                ],
              ),
              const SizedBox(height: Space.xxl),
              Text(
                'ROUND ${min(_round + 1, widget.rounds)} OF ${widget.rounds} · ${_targets.length} TILES',
                style: context.type.labelMedium,
              ),
              const SizedBox(height: Space.s),
              AnimatedSwitcher(
                duration: Motion.duration(context, Motion.standard),
                child: Text(
                  status,
                  key: ValueKey(status),
                  textAlign: TextAlign.center,
                  style: context.type.titleLarge!.copyWith(color: statusColor),
                ),
              ),
              const SizedBox(height: Space.xxl),
              Expanded(
                child: Center(
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Container(
                      padding: const EdgeInsets.all(Space.m),
                      decoration: BoxDecoration(
                        color: t.tint(Brand.teal, 0.7),
                        borderRadius: BorderRadius.circular(Radii.xl),
                      ),
                      child: GridView.builder(
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: MemoryGridGame.gridSize,
                              mainAxisSpacing: 10,
                              crossAxisSpacing: 10,
                            ),
                        itemCount: _cells,
                        itemBuilder: (context, i) {
                          final lit =
                              (_phase == _Phase.showing &&
                                  _targets.contains(i)) ||
                              _hits.contains(i);
                          return Semantics(
                            button: true,
                            label:
                                'Row ${i ~/ MemoryGridGame.gridSize + 1}, '
                                'column ${i % MemoryGridGame.gridSize + 1}'
                                '${lit ? ', lit' : ''}',
                            child: GestureDetector(
                              key: ValueKey('tile$i'),
                              onTap: () => _tap(i),
                              child: AnimatedContainer(
                                duration: Motion.duration(
                                  context,
                                  Motion.standard,
                                ),
                                curve: Curves.easeOut,
                                decoration: BoxDecoration(
                                  color: _tileColor(t, i),
                                  borderRadius: BorderRadius.circular(Radii.sm),
                                  border: Border.all(
                                    color: lit ? Colors.transparent : t.border,
                                  ),
                                  boxShadow: lit
                                      ? [
                                          BoxShadow(
                                            color: Brand.teal.withValues(
                                              alpha: 0.45,
                                            ),
                                            blurRadius: 16,
                                          ),
                                        ]
                                      : null,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
