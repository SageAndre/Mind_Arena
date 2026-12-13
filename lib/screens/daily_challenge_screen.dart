import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/catalog.dart';
import '../core/daily.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/common.dart';
import '../widgets/ui.dart';

class DailyChallengeScreen extends StatefulWidget {
  const DailyChallengeScreen({super.key});

  @override
  State<DailyChallengeScreen> createState() => _DailyChallengeScreenState();
}

enum _Stage { intro, playing, between, submitting, done }

/// Illustration and colour for a round.
(ArtKind, Color) _styleFor(DailyRound r) => switch (r.kind) {
  RoundKind.trivia => (ArtKind.quiz, Brand.blue),
  RoundKind.strategy => (stoneDuelInfo.art, stoneDuelInfo.color),
  RoundKind.miniGame =>
    r.title == speedMathInfo.title
        ? (speedMathInfo.art, speedMathInfo.color)
        : (memoryGridInfo.art, memoryGridInfo.color),
};

class _DailyChallengeScreenState extends State<DailyChallengeScreen> {
  late final AppState _app = AppScope.read(context);
  late final List<DailyRound> _plan = dailyPlan(_app.todaySeed);
  final _results = <GameResult>[];
  _Stage _stage = _Stage.intro;
  int _roundIndex = 0;
  int? _localRank;
  int? _nationRank;
  final _clock = Stopwatch();
  XpReward? _reward;
  int _streakBefore = 0;

  int get _total => _results.fold(0, (s, r) => s + r.score);

  void _onRoundFinished(GameResult r) {
    setState(() {
      _results.add(r);
      _stage = _roundIndex + 1 < _plan.length
          ? _Stage.between
          : _Stage.submitting;
    });
    if (_stage == _Stage.submitting) _submit();
  }

  Future<void> _submit() async {
    final xpBefore = _app.profile.xp;
    _streakBefore = _app.currentStreak;
    _clock.stop();
    await _app.completeDaily(_total, duration: _clock.elapsed);
    _reward = XpReward(before: xpBefore, after: _app.profile.xp);
    try {
      // Independent learners have no school board; use their region.
      final local = await _app.leaderboard(
        scope: _app.profile.hasSchool
            ? LeaderboardScope.school
            : LeaderboardScope.region,
        period: LeaderboardPeriod.today,
      );
      final nation = await _app.leaderboard(
        scope: LeaderboardScope.nation,
        period: LeaderboardPeriod.today,
      );
      _localRank = local.myRank;
      _nationRank = nation.myRank;
    } catch (_) {
      // Ranking is a nice-to-have; the score is already saved.
    }
    if (mounted) setState(() => _stage = _Stage.done);
  }

  Future<bool> _confirmQuit() async {
    if (_stage == _Stage.intro || _stage == _Stage.done) return true;
    return confirmAction(
      context,
      title: 'Leave the challenge?',
      message:
          'Your progress in this challenge will be lost. You can start '
          'again later today.',
      cancelLabel: 'Keep playing',
      confirmLabel: 'Leave',
      destructive: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final canPop = _stage == _Stage.intro || _stage == _Stage.done;
    return PopScope(
      canPop: canPop,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final nav = Navigator.of(context);
        if (await _confirmQuit()) nav.pop();
      },
      child: Scaffold(
        appBar: _stage == _Stage.done
            ? null
            : AppBar(
                leading: IconButton(
                  tooltip: canPop ? 'Back' : 'Leave challenge',
                  icon: Icon(
                    canPop ? Icons.arrow_back_rounded : Icons.close_rounded,
                  ),
                  onPressed: () => Navigator.maybePop(context),
                ),
                title: _stage == _Stage.intro
                    ? null
                    : _RoundSteps(
                        count: _plan.length,
                        current: _roundIndex,
                        completed: _results.length,
                      ),
                centerTitle: true,
              ),
        body: AnimatedSwitcher(
          duration: Motion.duration(context, Motion.standard),
          transitionBuilder: (child, a) =>
              FadeTransition(opacity: a, child: child),
          child: switch (_stage) {
            _Stage.intro => KeyedSubtree(
              key: const ValueKey('intro'),
              child: _intro(),
            ),
            _Stage.playing => KeyedSubtree(
              key: ValueKey('round$_roundIndex'),
              child: _plan[_roundIndex].build(
                _onRoundFinished,
                (q, correct, choice, ms, typed) => _app.recordAnswer(
                  q,
                  correct: correct,
                  choice: choice,
                  response: typed,
                  responseMs: ms,
                ),
              ),
            ),
            _Stage.between => KeyedSubtree(
              key: ValueKey('between$_roundIndex'),
              child: _between(),
            ),
            _Stage.submitting => const LoadingState(
              key: ValueKey('submitting'),
              label: 'Saving your score…',
            ),
            _Stage.done => KeyedSubtree(
              key: const ValueKey('done'),
              child: _done(),
            ),
          },
        ),
      ),
    );
  }

  Widget _intro() {
    final t = context.arena;
    return ActivityIntro(
      eyebrow: 'Daily Challenge',
      title: 'Today\'s three rounds',
      description:
          'Everyone in the nation gets the same challenge today. '
          'Only your first attempt counts towards the leaderboards.',
      art: ArtKind.daily,
      color: t.accent,
      facts: const [
        (Icons.schedule_rounded, 'About 5 min'),
        (Icons.leaderboard_rounded, 'Ranked'),
      ],
      startLabel: 'Start challenge',
      onStart: () {
        _clock.start();
        setState(() => _stage = _Stage.playing);
      },
      footer: Column(
        children: [
          for (final (i, r) in _plan.indexed)
            _RoundTimelineItem(index: i, round: r, last: i == _plan.length - 1),
        ],
      ),
    );
  }

  Widget _between() {
    final t = context.arena;
    final last = _results.last;
    final next = _plan[_roundIndex + 1];
    final (art, color) = _styleFor(next);
    return SafeArea(
      top: false,
      child: ContentWidth(
        child: Padding(
          padding: const EdgeInsets.all(Space.xxl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              Icon(Icons.check_circle_rounded, color: t.correct, size: 40),
              const SizedBox(height: Space.m),
              Text(
                '${last.title} complete',
                textAlign: TextAlign.center,
                style: context.type.headlineSmall,
              ),
              const SizedBox(height: Space.s),
              Center(
                child: Tag(
                  '+${last.score} points · ${last.summary}',
                  color: t.correct,
                ),
              ),
              const SizedBox(height: Space.s),
              Text(
                'Running total: $_total',
                textAlign: TextAlign.center,
                style: context.type.bodySmall,
              ),
              const Spacer(),
              Panel(
                padding: const EdgeInsets.all(Space.l),
                child: Row(
                  children: [
                    ArtTile(kind: art, color: color, size: 64),
                    const SizedBox(width: Space.l),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'UP NEXT · ROUND ${_roundIndex + 2}',
                            style: context.type.labelSmall!.copyWith(
                              color: t.ink(color),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(next.title, style: context.type.titleLarge),
                          Text(next.description, style: context.type.bodySmall),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.l),
              FilledButton.icon(
                onPressed: () => setState(() {
                  _roundIndex++;
                  _stage = _Stage.playing;
                }),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Start round ${_roundIndex + 2}'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _done() {
    final t = context.arena;
    final streak = _app.currentStreak;
    return ResultsView(
      eyebrow: 'Daily Challenge complete',
      title: streak > _streakBefore
          ? '$streak-day streak. Keep it going!'
          : 'Great training today!',
      score: _total,
      art: ArtKind.daily,
      color: t.accent,
      badges: ['🔥 $streak-day streak'],
      stats: [for (final r in _results) ResultStat(r.title, '${r.score}')],
      notes: [
        if (_localRank != null && _localRank! > 0)
          'You are #$_localRank in '
              '${_app.profile.hasSchool ? _app.profile.school : '${_app.profile.region} region'} today'
              '${_nationRank != null && _nationRank! > 0 ? ' and #$_nationRank nationally' : ''}.',
      ],
      reward: _reward,
      lessons: _results.expand((r) => r.lessons).toSet().toList(),
      primaryLabel: 'Done',
      onPrimary: () => Navigator.pop(context),
    );
  }
}

class _RoundTimelineItem extends StatelessWidget {
  const _RoundTimelineItem({
    required this.index,
    required this.round,
    required this.last,
  });

  final int index;
  final DailyRound round;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final (art, color) = _styleFor(round);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 28,
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    style: context.type.labelSmall!.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
                if (!last)
                  Expanded(child: Container(width: 2, color: t.border)),
              ],
            ),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : Space.m),
              child: Panel(
                padding: const EdgeInsets.all(Space.m),
                child: Row(
                  children: [
                    ArtTile(kind: art, color: color, size: 52),
                    const SizedBox(width: Space.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(round.title, style: context.type.titleMedium),
                          Text(
                            round.description,
                            style: context.type.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three-step indicator in the app bar while the challenge runs.
class _RoundSteps extends StatelessWidget {
  const _RoundSteps({
    required this.count,
    required this.current,
    required this.completed,
  });

  final int count;
  final int current;
  final int completed;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Semantics(
      label: 'Round ${current + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            AnimatedContainer(
              duration: Motion.duration(context, Motion.standard),
              width: i == current && completed <= i ? 28 : 10,
              height: 10,
              decoration: BoxDecoration(
                color: i < completed
                    ? t.correct
                    : i == current
                    ? t.accent
                    : t.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ],
          const SizedBox(width: Space.m),
          Text(
            'Round ${current + 1} of $count',
            style: context.type.titleSmall,
          ),
        ],
      ),
    );
  }
}
