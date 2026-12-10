import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/daily.dart';
import '../core/mastery.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/syllabus_topic.dart';
import '../services/app_state.dart';
import '../widgets/scenes.dart';
import '../widgets/shell_scope.dart';
import '../widgets/ui.dart';
import 'launch.dart';

/// Home: how your week is going, today's challenge, and two suggestions for
/// what to do next.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final firstName = p.name.split(' ').first;

    return TabPage(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Hi, $firstName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.headlineMedium,
              ),
            ),
            const SizedBox(width: Space.m),
            _StreakPill(days: app.currentStreak),
          ],
        ),
        const SizedBox(height: Space.l),
        _LevelLine(
          level: p.xpLevel,
          progress: p.levelProgress,
          onTap: () => ShellScope.maybeOf(context)?.goTo(Tabs.profile),
        ),
        const SizedBox(height: Space.xl),
        _WeekStrip(now: app.now, played: p.dailyScores.keys.toSet()),
        const SizedBox(height: Space.xxl),
        _DailyHero(
          played: app.playedDailyToday,
          score: app.todayScore,
          rounds: dailyPlan(app.todaySeed).length,
        ),
        const SectionHeader('Next up'),
        _NextUp(app: app),
        const SizedBox(height: Space.m),
        const _RankAndDuel(),
      ],
    );
  }
}

class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Semantics(
      label: '$days day streak',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              color: Color(0xFFF59E0B),
              size: 22,
            ),
            const SizedBox(width: 6),
            Text('$days', style: context.type.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _LevelLine extends StatelessWidget {
  const _LevelLine({
    required this.level,
    required this.progress,
    required this.onTap,
  });

  final int level;
  final double progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Pressable(
      onTap: onTap,
      semanticLabel:
          'Level $level, ${(progress * 100).round()}% of the way to the '
          'next level. Open profile',
      child: ExcludeSemantics(
        child: Row(
          children: [
            Text(
              'Level $level',
              style: context.type.titleSmall!.copyWith(color: t.accent),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: ProgressBar(
                value: progress,
                color: t.accentFill,
                trackColor: t.surfaceAlt,
                height: 10,
              ),
            ),
            const SizedBox(width: Space.m),
            const Icon(Icons.star_rounded, color: Brand.amber, size: 30),
          ],
        ),
      ),
    );
  }
}

/// This week, Monday to Sunday: a tick for each day the Daily Challenge was
/// played (the days that count towards the streak), a ring around today.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.now, required this.played});

  final DateTime now;
  final Set<String> played;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  static const _names = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return Row(
      children: [
        for (var i = 0; i < 7; i++)
          Expanded(
            child: Builder(
              builder: (context) {
                final day = monday.add(Duration(days: i));
                final done = played.contains(dayKey(day));
                final isToday = day == today;
                return Semantics(
                  label:
                      '${_names[i]}${isToday ? ', today' : ''}: '
                      '${done ? 'played' : 'not played'}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      Text(
                        _letters[i],
                        style: context.type.labelMedium!.copyWith(
                          color: t.textMuted,
                          letterSpacing: 0,
                        ),
                      ),
                      const SizedBox(height: Space.s),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: done ? t.accentFill : Colors.transparent,
                          border: done
                              ? null
                              : Border.all(
                                  color: isToday ? t.accent : t.border,
                                  width: isToday ? 1.8 : 1.4,
                                ),
                        ),
                        child: done
                            ? const Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 22,
                              )
                            : null,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _DailyHero extends StatelessWidget {
  const _DailyHero({
    required this.played,
    required this.score,
    required this.rounds,
  });

  final bool played;
  final int? score;
  final int rounds;

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      scene: const ClimbScene(),
      title: 'Daily challenge',
      subtitle: played ? '$score points today' : '$rounds rounds · 5 min',
      action: played
          ? HeroButton(
              label: 'Ranks',
              onPressed: () => ShellScope.maybeOf(context)?.goTo(Tabs.rankings),
            )
          : HeroButton(
              key: const Key('startDaily'),
              label: 'Play',
              onPressed: () => openDaily(context),
            ),
    );
  }
}

/// Two suggestions: the weakest syllabus topic that has questions (or the
/// subject of the day before there is enough data), and a game.
class _NextUp extends StatelessWidget {
  const _NextUp({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final p = app.profile;
    final weak = app.mastery
        .weakest(app.subjectCodes, today: app.today)
        .map((e) => e.$1)
        .where((topic) => questionsForTopic(topic.id).isNotEmpty)
        .firstOrNull;
    final subject = subjectOfTheDay(
      app.todaySeed,
      mine: practiceSubjectsFor(p.subjects),
    );
    // A game not played yet, otherwise one that rotates by day.
    final game = practiceGames.firstWhere(
      (g) => !p.bestScores.containsKey(g.id),
      orElse: () => practiceGames[app.todaySeed % practiceGames.length],
    );

    final Widget first = weak == null
        ? NextTile(
            index: 0,
            art: subject.art,
            color: subject.color,
            title: subject.label,
            subtitle: '$subjectQuizQuestions questions',
            onTap: () => openSubjectPractice(context, subject),
          )
        : KeyedSubtree(
            key: const Key('focusAreas'),
            child: NextTile(
              key: Key('practise-${weak.id}'),
              index: 0,
              art: _practice(weak)?.art ?? ArtKind.quiz,
              color: _practice(weak)?.color ?? Brand.blue,
              title: weak.name,
              subtitle: examSubjectByCode(weak.subjectCode)?.name ?? '',
              onTap: () => openTopicPractice(context, weak),
            ),
          );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: first),
          const SizedBox(width: Space.m),
          Expanded(
            child: NextTile(
              index: 1,
              art: game.art,
              color: game.color,
              title: game.title,
              subtitle: game.length,
              onTap: () => openGame(context, game),
            ),
          ),
        ],
      ),
    );
  }

  static Subject? _practice(SyllabusTopic topic) =>
      examSubjectByCode(topic.subjectCode)?.practice;
}

/// The player's place on their weekly board, beside a quick duel.
class _RankAndDuel extends StatefulWidget {
  const _RankAndDuel();

  @override
  State<_RankAndDuel> createState() => _RankAndDuelState();
}

class _RankAndDuelState extends State<_RankAndDuel> {
  Future<List<LeaderboardEntry>>? _board;
  String? _loadedFor;
  var _scope = LeaderboardScope.school;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    final p = app.profile;
    // Reload when points or the player's board change.
    final key = '${p.xp}|${app.todayScore}|${p.school}|${p.region}';
    if (key == _loadedFor) return;
    _loadedFor = key;
    _scope = p.hasSchool ? LeaderboardScope.school : LeaderboardScope.region;
    _board = app
        .leaderboard(scope: _scope, period: LeaderboardPeriod.week)
        // Offline: the tile shows no rank rather than an error.
        .catchError((Object _) => <LeaderboardEntry>[]);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final where = _scope == LeaderboardScope.school ? 'at school' : 'in region';
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: FutureBuilder<List<LeaderboardEntry>>(
              future: _board,
              builder: (context, snap) {
                final rank = snap.data?.myRank;
                return Pressable(
                  onTap: () => ShellScope.maybeOf(context)?.goTo(Tabs.rankings),
                  semanticLabel: rank == null
                      ? 'Ranks: not ranked this week yet'
                      : 'Number $rank $where this week. Open ranks',
                  child: ExcludeSemantics(
                    child: _SmallTile(
                      color: t.surface,
                      child: Row(
                        children: [
                          const RankMark(height: 38),
                          const SizedBox(width: Space.l),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    rank == null ? '–' : '#$rank',
                                    style: context.type.headlineSmall,
                                  ),
                                ),
                                Text(
                                  rank == null ? 'not ranked yet' : where,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.type.bodySmall,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Pressable(
              onTap: () => openDuel(context),
              semanticLabel: 'Quick duel',
              child: ExcludeSemantics(
                child: _SmallTile(
                  color: t.deep,
                  child: Row(
                    children: [
                      const DuelMark(size: 32),
                      const SizedBox(width: Space.m),
                      Expanded(
                        child: Text(
                          'Quick duel',
                          maxLines: 2,
                          style: context.type.titleMedium!.copyWith(
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallTile extends StatelessWidget {
  const _SmallTile({required this.color, required this.child});
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 92),
    padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: Space.l),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(Radii.xl),
    ),
    child: child,
  );
}
