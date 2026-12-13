import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/catalog.dart';
import '../services/app_state.dart';
import '../widgets/common.dart';

/// How an activity introduces itself before play starts.
class ActivitySpec {
  const ActivitySpec({
    required this.title,
    required this.eyebrow,
    required this.description,
    required this.art,
    required this.color,
    required this.bestKey,
    required this.length,
    this.rules = const [],
  });

  final String title;
  final String eyebrow;
  final String description;
  final ArtKind art;
  final Color color;

  /// Key of this activity's personal best in the profile.
  final String bestKey;
  final String length;
  final List<String> rules;
}

/// Hosts any game or quiz in practice mode: intro, play, then results. No
/// leaderboard impact; earns XP and tracks personal bests.
class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
    super.key,
    required this.spec,
    required this.builder,
    this.countsAnswers = false,
  });

  final ActivitySpec spec;
  final Widget Function(GameFinished onFinished, AnswerRecorded? onAnswer)
  builder;
  final bool countsAnswers;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

enum _Stage { intro, playing, results }

class _PracticeScreenState extends State<PracticeScreen> {
  _Stage _stage = _Stage.intro;
  GameResult? _result;
  bool _newBest = false;
  int? _previousBest;
  XpReward? _reward;
  int _attempt = 0;
  final _clock = Stopwatch();

  Future<void> _finish(GameResult r) async {
    final app = AppScope.read(context);
    final before = app.profile.xp;
    final prev = app.profile.bestScores[r.gameId];
    _clock.stop();
    final best = await app.recordPractice(
      r.gameId,
      r.score,
      duration: _clock.elapsed,
    );
    if (!mounted) return;
    setState(() {
      _result = r;
      _newBest = best;
      _previousBest = prev;
      _reward = XpReward(before: before, after: app.profile.xp);
      _stage = _Stage.results;
    });
  }

  void _start() => setState(() {
    _clock
      ..reset()
      ..start();
    _stage = _Stage.playing;
    _attempt++;
  });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = widget.spec;
    final best = app.profile.bestScores[s.bestKey];
    return Scaffold(
      appBar: _stage == _Stage.results
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: _stage == _Stage.playing ? 'Quit' : 'Back',
                icon: Icon(
                  _stage == _Stage.playing
                      ? Icons.close_rounded
                      : Icons.arrow_back_rounded,
                ),
                onPressed: () => Navigator.maybePop(context),
              ),
              title: _stage == _Stage.playing ? Text(s.title) : null,
            ),
      body: AnimatedSwitcher(
        duration: Motion.duration(context, Motion.standard),
        switchInCurve: Curves.easeOutCubic,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, 0.03),
              end: Offset.zero,
            ).animate(a),
            child: child,
          ),
        ),
        child: switch (_stage) {
          _Stage.intro => ActivityIntro(
            key: const ValueKey('intro'),
            eyebrow: s.eyebrow,
            title: s.title,
            description: s.description,
            art: s.art,
            color: s.color,
            rules: s.rules,
            facts: [
              (Icons.schedule_rounded, s.length),
              (
                Icons.emoji_events_rounded,
                best == null ? 'No best yet' : 'Best $best',
              ),
              (Icons.shield_rounded, 'Practice · no ranking impact'),
            ],
            startLabel: 'Start',
            onStart: _start,
          ),
          _Stage.playing => KeyedSubtree(
            key: ValueKey('play$_attempt'),
            child: widget.builder(
              _finish,
              widget.countsAnswers
                  ? (q, c, choice, ms, typed) => AppScope.read(context)
                        .recordAnswer(
                          q,
                          correct: c,
                          choice: choice,
                          response: typed,
                          responseMs: ms,
                        )
                  : null,
            ),
          ),
          _Stage.results => _results(),
        },
      ),
    );
  }

  Widget _results() {
    final r = _result!;
    final s = widget.spec;
    return ResultsView(
      key: ValueKey('results$_attempt'),
      eyebrow: '${s.title} · complete',
      title: r.summary,
      score: r.score,
      art: s.art,
      color: s.color,
      celebrate: _newBest || (_reward?.leveledUp ?? false),
      badges: [if (_newBest) 'New personal best'],
      stats: [
        ResultStat('Previous best', _previousBest?.toString() ?? '–'),
        ResultStat(
          'Personal best',
          '${AppScope.read(context).profile.bestScores[r.gameId] ?? r.score}',
        ),
      ],
      reward: _reward,
      lessons: r.lessons,
      secondaryLabel: 'Done',
      onSecondary: () => Navigator.pop(context),
      primaryLabel: 'Play again',
      onPrimary: _start,
    );
  }
}

ActivitySpec gameSpec(GameInfo g) => ActivitySpec(
  title: g.title,
  eyebrow: '${g.skill} game',
  description: g.tagline,
  art: g.art,
  color: g.color,
  bestKey: g.id,
  length: g.length,
  rules: g.rules,
);
