import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/models.dart';
import '../core/catalog.dart';
import '../core/mastery_engine.dart';
import '../core/theme.dart';
import '../data/question_bank.dart';
import '../games/question_card.dart';
import '../services/app_state.dart';
import '../services/backend.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

/// Live 1v1 trivia duel against another student.
class DuelScreen extends StatefulWidget {
  const DuelScreen({super.key});

  static const questionCount = 5;
  static const perQuestion = Duration(seconds: 15);

  /// Points for a correct answer, with a bonus for speed.
  static int points({required bool correct, required int elapsedMs}) {
    if (!correct) return 0;
    final left = 1 - elapsedMs / perQuestion.inMilliseconds;
    return 100 + (50 * left.clamp(0, 1)).round();
  }

  @override
  State<DuelScreen> createState() => _DuelScreenState();
}

enum _Stage { searching, matched, playing, finished }

class _DuelScreenState extends State<DuelScreen> {
  late final AppState _app = AppScope.read(context);
  DuelConnection? _conn;
  List<Question> _questions = const [];
  _Stage _stage = _Stage.searching;
  final _clock = Stopwatch();
  String? _error;

  int _q = 0;
  int? _mySelected;
  int _myMs = 0;
  OpponentAnswer? _opp;
  int _myScore = 0;
  int _oppScore = 0;
  int _myCorrect = 0;
  final _watch = Stopwatch();
  final _lessons = <String>[];
  XpReward? _reward;

  bool get _revealed => _mySelected != null && _opp != null;

  @override
  void initState() {
    super.initState();
    _search();
  }

  @override
  void dispose() {
    _conn?.close();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() {
      _stage = _Stage.searching;
      _error = null;
    });
    try {
      final conn = await _app.backend.findDuel(_app.profile);
      if (!mounted) {
        conn.close();
        return;
      }
      _conn = conn;
      _questions = pickQuestions(
        conn.seed,
        DuelScreen.questionCount,
        multipleChoiceOnly: true,
      );
      setState(() => _stage = _Stage.matched);
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) _startQuestion(0);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'We couldn\'t find a match right now. Check your connection and '
              'try again.',
        );
      }
    }
  }

  void _startQuestion(int i) {
    if (i == 0) {
      _clock
        ..reset()
        ..start();
    }
    setState(() {
      _stage = _Stage.playing;
      _q = i;
      _mySelected = null;
      _opp = null;
    });
    _watch
      ..reset()
      ..start();
    _conn!.opponentAnswer(i).then((a) {
      if (!mounted || _q != i || _opp != null) return;
      setState(() => _opp = a);
      _maybeScore();
    });
  }

  void _answer(int choice) {
    if (_mySelected != null) return;
    final q = _questions[_q];
    final correct = choice == q.answerIndex;
    _myMs = _watch.elapsedMilliseconds;
    _conn!.sendAnswer(_q, correct: correct, elapsedMs: _myMs);
    // Duels are evidence of activity only: they carry no mastery weight.
    _app.recordAnswer(
      q,
      correct: correct,
      choice: choice,
      responseMs: _myMs,
      mode: AttemptMode.duel,
    );
    if (correct) {
      _myCorrect++;
    } else {
      _lessons.add(q.tip);
    }
    setState(() => _mySelected = choice);
    _maybeScore();
  }

  void _onTimeout() {
    if (_mySelected == null) _answer(-1);
    if (_opp == null) {
      setState(
        () => _opp = OpponentAnswer(
          correct: false,
          elapsedMs: DuelScreen.perQuestion.inMilliseconds,
        ),
      );
      _maybeScore();
    }
  }

  void _maybeScore() {
    if (!_revealed) return;
    final q = _questions[_q];
    setState(() {
      _myScore += DuelScreen.points(
        correct: _mySelected == q.answerIndex,
        elapsedMs: _myMs,
      );
      _oppScore += DuelScreen.points(
        correct: _opp!.correct,
        elapsedMs: _opp!.elapsedMs,
      );
    });
  }

  Future<void> _next() async {
    if (_q + 1 < _questions.length) {
      _startQuestion(_q + 1);
      return;
    }
    final before = _app.profile.xp;
    _clock.stop();
    await _app.recordDuel(
      won: _myScore > _oppScore,
      score: _myScore,
      duration: _clock.elapsed,
    );
    _reward = XpReward(before: before, after: _app.profile.xp);
    if (mounted) setState(() => _stage = _Stage.finished);
  }

  Future<bool> _confirmLeave() async {
    if (_stage != _Stage.playing) return true;
    return confirmAction(
      context,
      title: 'Leave the duel?',
      message: 'The duel will end and won\'t count towards your record.',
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
                title: const Text('Live Duel'),
              ),
        body: AnimatedSwitcher(
          duration: Motion.duration(context, Motion.standard),
          child: KeyedSubtree(
            key: ValueKey(_stage),
            child: switch (_stage) {
              _Stage.searching => _searching(),
              _Stage.matched => _matched(),
              _Stage.playing => _playing(),
              _Stage.finished => _finished(),
            },
          ),
        ),
      ),
    );
  }

  bool get _simulated => _app.backend.simulatedDuels;

  Widget _searching() {
    final t = context.arena;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.xxl),
        child: ContentWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error == null) ...[
                SizedBox.square(
                  dimension: 200,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      const _Pulse(color: Brand.coral),
                      InitialsAvatar(
                        name: _app.profile.name,
                        size: 72,
                        ring: true,
                        color: t.accent,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.xxl),
                Text('Finding an opponent…', style: context.type.titleLarge),
                const SizedBox(height: Space.xs),
                Text(
                  'Matching you with students across ${_app.profile.nation}',
                  textAlign: TextAlign.center,
                  style: context.type.bodySmall,
                ),
                if (_simulated) ...[
                  const SizedBox(height: Space.xl),
                  const SimulatedNotice(
                    'Preview mode: your opponent will be simulated on this '
                    'device until online play is connected.',
                  ),
                ],
              ] else
                ErrorState(message: _error!, onRetry: _search),
            ],
          ),
        ),
      ),
    );
  }

  Widget _matched() {
    final t = context.arena;
    final o = _conn!.opponent;
    Widget side(String name, String sub, Color c, int delayMs, bool left) =>
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: 500 + delayMs),
          curve: Curves.easeOutBack,
          builder: (context, v, child) => Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.translate(
              offset: Offset((left ? -40 : 40) * (1 - v), 0),
              child: child,
            ),
          ),
          child: Column(
            children: [
              InitialsAvatar(name: name, size: 80, ring: true, color: c),
              const SizedBox(height: Space.m),
              Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: context.type.titleMedium,
              ),
              Text(
                sub,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: context.type.labelSmall,
              ),
            ],
          ),
        );
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Space.xxl),
        child: ContentWidth(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'MATCH FOUND',
                style: context.type.labelMedium!.copyWith(color: t.accent),
              ),
              const SizedBox(height: Space.xxl),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: side(
                      _app.profile.name,
                      'Lv ${_app.profile.xpLevel}',
                      t.accent,
                      0,
                      true,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Text(
                      'VS',
                      style: context.type.headlineMedium!.copyWith(
                        color: t.ink(Brand.coral),
                      ),
                    ),
                  ),
                  Expanded(
                    child: side(
                      o.name,
                      '${o.school}\n${o.region} · Lv ${o.level}',
                      Brand.coral,
                      150,
                      false,
                    ),
                  ),
                ],
              ),
              if (_simulated) ...[
                const SizedBox(height: Space.xl),
                const Tag(
                  'Simulated opponent',
                  color: Brand.coral,
                  icon: Icons.smart_toy_rounded,
                ),
              ],
              const SizedBox(height: Space.xxl),
              Text('Get ready…', style: context.type.bodySmall),
            ],
          ),
        ),
      ),
    );
  }

  Widget _playing() {
    final t = context.arena;
    final q = _questions[_q];
    final o = _conn!.opponent;
    final oppStatus = _opp == null
        ? 'Thinking…'
        : _revealed
        ? (_opp!.correct ? 'Correct' : 'Wrong')
        : 'Answered';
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
                  Panel(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.l,
                      vertical: Space.m,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _ScoreSide(
                            name: 'You',
                            score: _myScore,
                            color: t.accent,
                            status: _mySelected == null
                                ? 'Your move'
                                : 'Answered',
                          ),
                        ),
                        Column(
                          children: [
                            Text(
                              'Q${_q + 1}/${_questions.length}',
                              style: context.type.titleSmall,
                            ),
                            Text('VS', style: context.type.labelSmall),
                          ],
                        ),
                        Expanded(
                          child: _ScoreSide(
                            name: o.name,
                            score: _oppScore,
                            color: Brand.coral,
                            status: oppStatus,
                            alignEnd: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.m),
                  CountdownBar(
                    key: ValueKey('duel$_q'),
                    duration: DuelScreen.perQuestion,
                    running: !_revealed,
                    showSeconds: true,
                    onExpired: _onTimeout,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      QuestionCard(
                        question: q,
                        selected: _revealed ? _mySelected : null,
                        onSelect: _answer,
                      ),
                      if (_mySelected != null && !_revealed)
                        Padding(
                          padding: const EdgeInsets.only(top: Space.s),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const SizedBox.square(
                                dimension: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: Space.s),
                              Text(
                                'Answer locked in. Waiting for ${o.name}…',
                                style: context.type.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      if (_revealed)
                        ExplanationPanel(
                          question: q,
                          correct: _mySelected == q.answerIndex,
                          timedOut: _mySelected == -1,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (_revealed)
            ContentWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.page,
                  Space.s,
                  Space.page,
                  Space.l,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _next,
                    child: Text(
                      _q + 1 < _questions.length
                          ? 'Next question'
                          : 'See results',
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _finished() {
    final won = _myScore > _oppScore;
    final draw = _myScore == _oppScore;
    final o = _conn!.opponent;
    return ResultsView(
      eyebrow: won
          ? 'Victory'
          : draw
          ? 'Draw'
          : 'Duel over',
      title: won
          ? 'You beat ${o.name}!'
          : draw
          ? 'It\'s a draw!'
          : 'Defeat. Good effort!',
      score: _myScore,
      art: ArtKind.liveDuel,
      color: won ? Brand.amber : Brand.coral,
      celebrate: won,
      stats: [
        ResultStat('You', '$_myScore'),
        ResultStat(o.name, '$_oppScore'),
        ResultStat('Correct', '$_myCorrect / ${_questions.length}'),
      ],
      reward: _reward,
      lessons: _lessons,
      secondaryLabel: 'Done',
      onSecondary: () => Navigator.pop(context),
      primaryLabel: 'Rematch',
      onPrimary: () => Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(builder: (_) => const DuelScreen()),
      ),
    );
  }
}

class _ScoreSide extends StatelessWidget {
  const _ScoreSide({
    required this.name,
    required this.score,
    required this.color,
    required this.status,
    this.alignEnd = false,
  });

  final String name;
  final int score;
  final Color color;
  final String status;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final text = Column(
      crossAxisAlignment: alignEnd
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.labelSmall!.copyWith(color: t.ink(color)),
        ),
        AnimatedSwitcher(
          duration: Motion.duration(context, Motion.standard),
          transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
          child: Text(
            '$score',
            key: ValueKey(score),
            style: context.type.titleLarge,
          ),
        ),
        Text(
          status,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.labelSmall,
        ),
      ],
    );
    final avatar = InitialsAvatar(name: name, size: 36, color: color);
    return Row(
      mainAxisAlignment: alignEnd
          ? MainAxisAlignment.end
          : MainAxisAlignment.start,
      children: alignEnd
          ? [Flexible(child: text), const SizedBox(width: Space.s), avatar]
          : [avatar, const SizedBox(width: Space.s), Flexible(child: text)],
    );
  }
}

/// Expanding rings used while matchmaking.
class _Pulse extends StatefulWidget {
  const _Pulse({required this.color});
  final Color color;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  // The rings stand still when the phone asks for less motion.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _c.stop();
      _c.value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat();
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
      animation: _c,
      builder: (context, _) => Stack(
        alignment: Alignment.center,
        children: [
          for (var i = 0; i < 3; i++)
            () {
              final v = (_c.value + i / 3) % 1;
              return Container(
                width: 80 + 120 * v,
                height: 80 + 120 * v,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: widget.color.withValues(alpha: (1 - v) * 0.6),
                    width: 2,
                  ),
                ),
              );
            }(),
        ],
      ),
    );
  }
}
