import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/motion.dart';
import '../core/theme.dart';
import '../games/question_card.dart';
import '../services/app_state.dart';
import '../services/backend.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

/// A ranked match against a recorded run (supabase/ranked.sql). Blind:
/// the opponent, and whether an answer was right, are revealed only with
/// the result. The server deals one question at a time and keeps one
/// deadline for the whole match.
class RankedScreen extends StatefulWidget {
  const RankedScreen({super.key, required this.ladder});

  final RankedLadder ladder;

  @override
  State<RankedScreen> createState() => _RankedScreenState();
}

enum _Stage { finding, ready, playing, finished }

class _RankedScreenState extends State<RankedScreen> {
  late final AppState _app = AppScope.read(context);
  ArenaBackend get _backend => _app.backend;

  _Stage _stage = _Stage.finding;
  String? _error;
  RankedStart? _match;
  RankedStep? _step;
  RankedResult? _result;
  int? _selected;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _find();
  }

  Future<void> _find() async {
    setState(() {
      _stage = _Stage.finding;
      _error = null;
    });
    try {
      final m = await _backend.rankedFindMatch(_app.profile, widget.ladder.id);
      if (!mounted) return;
      if (m.error != null) {
        setState(
          () => _error = switch (m.error) {
            'not_eligible' =>
              'This ladder is for ${widget.ladder.population} students.',
            'pool_empty' => 'There aren\'t enough ranked questions yet.',
            _ => 'This ladder isn\'t open yet.',
          },
        );
        return;
      }
      setState(() {
        _match = m;
        _stage = _Stage.ready;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Ranked play needs a connection.');
    }
  }

  /// Start, or the next question, or the result.
  Future<void> _next() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final step = await _backend.rankedNext(_match!.runId);
      if (!mounted) return;
      if (step.error != null) {
        // The reservation lapsed: find a new match.
        _busy = false;
        await _find();
        return;
      }
      setState(() {
        _selected = null;
        if (step.done) {
          _result = step.result;
          _stage = _Stage.finished;
          _app.syncWithServer(); // XP was awarded on the server
        } else {
          _step = step;
          _stage = _Stage.playing;
        }
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Connection lost. The match clock keeps '
              'running on the server.',
        );
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _answer(int choice) async {
    if (_selected != null || _busy) return;
    final step = _step!;
    setState(() => _selected = choice);
    try {
      await _backend.rankedAnswer(_match!.runId, step.index, choice);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Connection lost. The match clock keeps '
              'running on the server.',
        );
      }
      return;
    }
    // Locked (or refused: past the deadline); the server decides what's next.
    if (mounted && _step == step) await _next();
  }

  Future<bool> _confirmLeave() async {
    if (_stage != _Stage.playing) return true;
    return confirmAction(
      context,
      title: 'Leave the ranked match?',
      message:
          'The clock keeps running. Unanswered questions count as '
          'incorrect when time runs out.',
      cancelLabel: 'Keep playing',
      confirmLabel: 'Leave',
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _stage != _Stage.playing,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmLeave()) nav.pop();
      },
      child: Scaffold(
        appBar: _stage == _Stage.finished
            ? null
            : AppBar(
                leading: IconButton(
                  tooltip: 'Leave',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => Navigator.maybePop(context),
                ),
                title: Text('Ranked · ${widget.ladder.title}'),
              ),
        body: _error != null
            ? Center(
                child: ErrorState(
                  message: _error!,
                  onRetry: () {
                    setState(() => _error = null);
                    _match == null ? _find() : _next();
                  },
                ),
              )
            : AnimatedSwitcher(
                duration: Motion.duration(context, Motion.standard),
                child: KeyedSubtree(
                  key: ValueKey(_stage),
                  child: switch (_stage) {
                    _Stage.finding => const Center(
                      child: LoadingState(label: 'Finding a match…'),
                    ),
                    _Stage.ready => _ready(),
                    _Stage.playing => _playing(),
                    _Stage.finished => _finished(),
                  },
                ),
              ),
      ),
    );
  }

  Widget _ready() {
    final m = _match!;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.xxl),
        child: ContentWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'MATCH READY',
                style: context.type.labelMedium!.copyWith(
                  color: context.arena.accent,
                ),
              ),
              const SizedBox(height: Space.l),
              Text(
                '${m.total} questions · ${m.seconds ~/ 60} min '
                '${m.seconds % 60 == 0 ? '' : '${m.seconds % 60} s '}in total',
                style: context.type.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Space.m),
              Text(
                'Your opponent and your score are revealed at the end. Each '
                'answer is final. The clock starts when you press Start and '
                'doesn\'t stop if you leave. The higher score wins; equal '
                'scores draw.',
                textAlign: TextAlign.center,
                style: context.type.bodyMedium,
              ),
              const SizedBox(height: Space.xxl),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('rankedStart'),
                  onPressed: _busy ? null : _next,
                  child: const Text('Start'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _playing() {
    final step = _step!;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          ContentWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.xs,
                Space.page,
                0,
              ),
              child: Column(
                children: [
                  Text(
                    'Question ${step.index + 1} of ${step.total}',
                    style: context.type.titleSmall,
                  ),
                  const SizedBox(height: Space.m),
                  // One deadline for the match; the server enforces it.
                  CountdownBar(
                    key: const ValueKey('rankedClock'),
                    duration: step.timeLeft,
                    showSeconds: true,
                    onExpired: _next,
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.xl,
                Space.page,
                Space.xl,
              ),
              children: [
                ContentWidth(
                  child: QuestionCard(
                    key: ValueKey(step.index),
                    question: step.question!,
                    // Never revealed during play.
                    selected: null,
                    onSelect: _answer,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _finished() {
    final r = _result!;
    final t = context.arena;
    void done() => Navigator.pop(context);
    void again() => Navigator.pushReplacement(
      context,
      MaterialPageRoute<void>(
        builder: (_) => RankedScreen(ladder: widget.ladder),
      ),
    );
    final mine = ResultStat('Your score', '${r.score} / ${r.total}');
    final xp = r.xp > 0 ? '+${r.xp} XP' : null;
    final match = r.results.isEmpty ? null : r.results.first;
    if (match == null) {
      final pending = r.status == RankedStatus.pending;
      return ResultsView(
        eyebrow: pending ? 'Result pending' : 'Not rated',
        title: pending
            ? 'Waiting for an opponent'
            : 'This run wasn\'t finished',
        score: r.score,
        scoreLabel: 'correct',
        art: ArtKind.liveDuel,
        color: t.accent,
        celebrate: false,
        stats: [mine],
        notes: [
          pending
              ? 'Your run is recorded. When a matched student plays the '
                    'same questions, the result and your rating change '
                    'appear on your Profile.'
              : 'Only finished runs are matched, so there is no rating '
                    'change.',
          ?xp,
        ],
        secondaryLabel: 'Done',
        onSecondary: done,
        primaryLabel: 'Play again',
        onPrimary: again,
      );
    }
    final o = match.opponent;
    final net = match.net ?? 0;
    final won = match.outcome == 'win';
    return ResultsView(
      eyebrow: switch (match.outcome) {
        'win' => 'Victory',
        'draw' => 'Draw',
        _ => 'Defeat',
      },
      title: 'You vs ${o.name}',
      // Net rating change first (Decided); the detail follows.
      score: net.round().abs(),
      scoreLabel: net >= 0 ? 'rating points gained' : 'rating points lost',
      art: ArtKind.liveDuel,
      color: won ? Brand.amber : Brand.coral,
      celebrate: won,
      stats: [mine, ResultStat(o.name, '${o.score} / ${r.total}')],
      notes: [
        [?o.school, o.region].where((s) => s.isNotEmpty).join(' · '),
        if (match.ratingAfter != null)
          '${widget.ladder.title} rating: ${match.ratingAfter!.round()}.',
        if ((match.recalcChange ?? 0).abs() >= 0.5)
          'This match ${_signed(match.matchChange ?? 0)}, recalculation of '
              'earlier results ${_signed(match.recalcChange!)}.',
        ?xp,
      ],
      secondaryLabel: 'Done',
      onSecondary: done,
      primaryLabel: 'Play again',
      onPrimary: again,
    );
  }
}

String _signed(double v) {
  final n = v.round();
  return n >= 0 ? '+$n' : '−${n.abs()}';
}
