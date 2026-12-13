import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/daily.dart';
import '../core/models.dart';
import '../core/progress.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../services/app_state.dart';
import '../widgets/scenes.dart';
import '../widgets/shell_scope.dart';
import '../widgets/ui.dart';
import 'launch.dart';
import 'topics_screen.dart';

const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

String formatLongDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';

/// Home: how your week is going, today's challenge, the topics to work on,
/// suggestions, skills and progress.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final firstName = p.name.split(' ').first;
    final recent = [
      for (final id in app.recentActivities)
        if (resolveActivity(id) case final r?) (id, r),
    ];
    final steps = app.nextSteps(app.subjectCodes);

    return TabPage(
      children: [
        Text(
          formatLongDate(app.now).toUpperCase(),
          style: context.type.labelMedium,
        ),
        const SizedBox(height: Space.xs),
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
          rounds: dailyPlan(app.todaySeed),
        ),
        // Next steps from the knowledge model, most useful first.
        if (steps.isNotEmpty) ...[
          const SectionHeader(
            'Focus areas',
            caption: 'From your answers: what to review or work on next',
          ),
          Panel(
            key: const Key('focusAreas'),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, step) in steps.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _FocusRow(
                    subject:
                        examSubjectByCode(step.topic.subjectCode)?.label ?? '',
                    child: TopicRow(topic: step.topic, reason: step.reason),
                  ),
                ],
              ],
            ),
          ),
        ],
        const SectionHeader('Next up'),
        _NextUp(app: app),
        const SizedBox(height: Space.m),
        _NoteSuggestion(app: app),
        const SizedBox(height: Space.m),
        const _RankAndDuel(),
        const SectionHeader(
          'Your skills',
          caption: 'Based on your quiz accuracy and personal bests',
        ),
        _SkillsPanel(stats: skillStatsFor(p)),
        if (recent.isNotEmpty) ...[
          const SectionHeader('Pick up where you left off'),
          SizedBox(
            height: 148,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: Space.m),
              itemBuilder: (context, i) {
                final (id, r) = recent[i];
                return _RecentCard(
                  index: i,
                  activity: r,
                  onTap: () => openActivity(context, id),
                );
              },
            ),
          ),
        ],
        const SectionHeader('Your progress'),
        _ProgressStrip(
          level: p.xpLevel,
          levelProgress: p.levelProgress,
          xp: p.xp,
          streak: app.currentStreak,
          earned: achievementsFor(
            p,
            notesTotal: studyNotes.length,
          ).where((a) => a.earned).length,
        ),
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
  final List<DailyRound> rounds;

  @override
  Widget build(BuildContext context) {
    return HeroCard(
      scene: const ClimbScene(),
      title: played ? 'Completed today' : 'Daily challenge',
      subtitle: played
          ? '$score points. A new challenge unlocks tomorrow.'
          : '${rounds.length} rounds · about 5 min · ranked against your '
                'school, region and nation',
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
      footer: Wrap(
        spacing: Space.s,
        runSpacing: Space.s,
        children: [
          for (final r in rounds)
            HeroChip(
              label: r.title,
              icon: played ? Icons.check_rounded : r.icon,
            ),
        ],
      ),
    );
  }
}

/// Two suggestions: the subject of the day and a game.
class _NextUp extends StatelessWidget {
  const _NextUp({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final p = app.profile;
    final subject = subjectOfTheDay(
      app.todaySeed,
      mine: practiceSubjectsFor(p.subjects),
    );
    final subjectBest = p.bestScores[subject.practiceId];
    // A game not played yet, otherwise one that rotates by day.
    final game = practiceGames.firstWhere(
      (g) => !p.bestScores.containsKey(g.id),
      orElse: () => practiceGames[app.todaySeed % practiceGames.length],
    );
    final gameBest = p.bestScores[game.id];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: NextTile(
              index: 0,
              eyebrow: 'Subject of the day',
              art: subject.art,
              color: subject.color,
              title: subject.label,
              subtitle: subjectBest == null
                  ? '$subjectQuizQuestions questions · learn as you go'
                  : 'Best $subjectBest / $subjectQuizMaxScore',
              onTap: () => openSubjectPractice(context, subject),
            ),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: NextTile(
              index: 1,
              eyebrow: '${game.skill} game',
              art: game.art,
              color: game.color,
              title: game.title,
              subtitle: gameBest == null
                  ? '${game.length} · not played yet'
                  : 'Best $gameBest · beat it',
              onTap: () => openGame(context, game),
            ),
          ),
        ],
      ),
    );
  }
}

/// The next study-skills guide to read.
class _NoteSuggestion extends StatelessWidget {
  const _NoteSuggestion({required this.app});
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final p = app.profile;
    final note = studyNotes.firstWhere(
      (n) => !p.notesRead.contains(n.id),
      orElse: () => studyNotes[app.todaySeed % studyNotes.length],
    );
    final read = p.notesRead.contains(note.id);
    final detail = read
        ? 'Read · ${note.minutes} min refresher'
        : '${note.minutes} min read';
    return Pressable(
      onTap: () => openNote(context, note),
      semanticLabel: 'Study skills: ${note.title}, $detail',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(Space.l),
          decoration: BoxDecoration(
            color: t.tile(0),
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: Row(
            children: [
              const ArtDisc(
                kind: ArtKind.studySkills,
                color: Brand.amber,
                size: 52,
              ),
              const SizedBox(width: Space.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STUDY SKILLS',
                      style: context.type.labelSmall!.copyWith(
                        color: t.accent,
                        letterSpacing: 1.2,
                      ),
                    ),
                    Text(
                      note.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.titleMedium,
                    ),
                    Text(detail, style: context.type.bodySmall),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: t.textMuted),
            ],
          ),
        ),
      ),
    );
  }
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

class _FocusRow extends StatelessWidget {
  const _FocusRow({required this.subject, required this.child});

  final String subject;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.l, Space.m, Space.l, 0),
          child: Text(
            subject.toUpperCase(),
            style: context.type.labelSmall!.copyWith(letterSpacing: 0.8),
          ),
        ),
        child,
      ],
    );
  }
}

class _SkillsPanel extends StatelessWidget {
  const _SkillsPanel({required this.stats});
  final List<SkillStat> stats;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      padding: const EdgeInsets.symmetric(
        vertical: Space.xl,
        horizontal: Space.s,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final s in stats)
            Expanded(
              child: Semantics(
                label:
                    '${s.label}: ${s.value ?? 'no data yet'}, from ${s.source}',
                excludeSemantics: true,
                child: Column(
                  children: [
                    ProgressRing(
                      value: s.fraction,
                      color: s.color,
                      size: 60,
                      stroke: 6,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            s.value ?? '–',
                            style: context.type.titleSmall!.copyWith(
                              color: s.value == null ? t.textMuted : t.text,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: Space.s),
                    Text(
                      s.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.titleSmall,
                    ),
                    Text(
                      s.value == null ? 'Not played' : s.source,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: context.type.labelSmall,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _RecentCard extends StatelessWidget {
  const _RecentCard({
    required this.index,
    required this.activity,
    required this.onTap,
  });

  final int index;
  final ResolvedActivity activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 156,
      child: NextTile(
        index: index,
        art: activity.art,
        color: activity.color,
        title: activity.title,
        subtitle: activity.kind,
        compact: true,
        onTap: onTap,
      ),
    );
  }
}

class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip({
    required this.level,
    required this.levelProgress,
    required this.xp,
    required this.streak,
    required this.earned,
  });

  final int level;
  final double levelProgress;
  final int xp;
  final int streak;
  final int earned;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final toNext = PlayerProfile.xpPerLevel - xp % PlayerProfile.xpPerLevel;
    return Panel(
      onTap: () => ShellScope.maybeOf(context)?.goTo(Tabs.profile),
      child: Row(
        children: [
          ProgressRing(
            value: levelProgress,
            color: t.accentFill,
            size: 56,
            stroke: 6,
            child: Text('$level', style: context.type.titleMedium),
          ),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Level $level', style: context.type.titleMedium),
                Text(
                  '$toNext XP to level ${level + 1}',
                  style: context.type.bodySmall,
                ),
              ],
            ),
          ),
          _MiniStat(
            icon: Icons.local_fire_department_rounded,
            color: const Color(0xFFF59E0B),
            value: '$streak',
            label: 'streak',
          ),
          const SizedBox(width: Space.l),
          _MiniStat(
            icon: Icons.workspace_premium_rounded,
            color: Brand.amber,
            value: '$earned',
            label: 'badges',
          ),
        ],
      ),
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: context.arena.ink(color)),
            const SizedBox(width: 2),
            Text(value, style: context.type.titleMedium),
          ],
        ),
        Text(label, style: context.type.labelSmall),
      ],
    );
  }
}
