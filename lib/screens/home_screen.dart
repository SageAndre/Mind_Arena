import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/daily.dart';
import '../core/models.dart';
import '../core/progress.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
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

String _greeting(int hour) => hour < 12
    ? 'Good morning'
    : hour < 17
    ? 'Good afternoon'
    : 'Good evening';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final now = app.now;
    final firstName = p.name.split(' ').first;

    final recent = [
      for (final id in app.recentActivities)
        if (resolveActivity(id) case final r?) (id, r),
    ];

    return TabPage(
      children: [
        // 1. Greeting.
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatLongDate(now).toUpperCase(),
                    style: context.type.labelMedium,
                  ),
                  const SizedBox(height: Space.xs),
                  Text(
                    '${_greeting(now.hour)}, $firstName',
                    style: context.type.headlineSmall,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Space.m),
            Tooltip(
              message: 'Open profile',
              child: Pressable(
                semanticLabel: 'Open profile',
                onTap: () => ShellScope.maybeOf(context)?.goTo(Tabs.profile),
                child: InitialsAvatar(
                  name: p.name,
                  size: 48,
                  ring: true,
                  color: context.arena.accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        // 2. Daily training.
        _DailyHero(
          played: app.playedDailyToday,
          score: app.todayScore,
          rounds: dailyPlan(app.todaySeed),
        ),
        // 3. Weakest syllabus topics, from recent answers.
        if (app.mastery.weakest(app.subjectCodes, today: app.today)
            case final weak when weak.isNotEmpty) ...[
          const SectionHeader(
            'Focus areas',
            caption: 'Topics where your recent answers show room to grow',
          ),
          Panel(
            key: const Key('focusAreas'),
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, (topic, m)) in weak.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  _FocusRow(
                    subject: examSubjectByCode(topic.subjectCode)?.label ?? '',
                    child: TopicRow(topic: topic, mastery: m),
                  ),
                ],
              ],
            ),
          ),
        ],
        // 4. Cognitive performance.
        const SectionHeader(
          'Your skills',
          caption: 'Based on your quiz accuracy and personal bests',
        ),
        _SkillsPanel(stats: skillStatsFor(p)),
        // 5. Continue.
        if (recent.isNotEmpty) ...[
          const SectionHeader('Pick up where you left off'),
          SizedBox(
            height: 116,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              itemCount: recent.length,
              separatorBuilder: (_, _) => const SizedBox(width: Space.m),
              itemBuilder: (context, i) {
                final (id, r) = recent[i];
                return _RecentCard(
                  activity: r,
                  onTap: () => openActivity(context, id),
                );
              },
            ),
          ),
        ],
        // 6. Recommended.
        const SectionHeader('Recommended for you'),
        ..._recommendations(context, app),
        // 7. Progress summary.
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

  List<Widget> _recommendations(BuildContext context, AppState app) {
    final p = app.profile;
    final subject = subjectOfTheDay(
      app.todaySeed,
      mine: practiceSubjectsFor(p.subjects),
    );
    final note = studyNotes.firstWhere(
      (n) => !p.notesRead.contains(n.id),
      orElse: () => studyNotes[app.todaySeed % studyNotes.length],
    );
    // Suggest a game not played yet, otherwise rotate by day.
    final game = practiceGames.firstWhere(
      (g) => !p.bestScores.containsKey(g.id),
      orElse: () => practiceGames[app.todaySeed % practiceGames.length],
    );
    final subjectBest = p.bestScores[subject.practiceId];
    return [
      _RecommendRow(
        art: subject.art,
        color: subject.color,
        eyebrow: 'Subject of the day',
        title: '${subject.label} practice',
        detail: subjectBest == null
            ? '$subjectQuizQuestions questions · learn as you go'
            : 'Best $subjectBest / $subjectQuizMaxScore',
        onTap: () => openSubjectPractice(context, subject),
      ),
      const SizedBox(height: Space.m),
      _RecommendRow(
        art: game.art,
        color: game.color,
        eyebrow: '${game.skill} game',
        title: game.title,
        detail: p.bestScores.containsKey(game.id)
            ? 'Best ${p.bestScores[game.id]} · beat it'
            : '${game.length} · not played yet',
        onTap: () => openGame(context, game),
      ),
      const SizedBox(height: Space.m),
      _RecommendRow(
        art: ArtKind.studySkills,
        color: Brand.amber,
        eyebrow: 'Study skills',
        title: note.title,
        detail: p.notesRead.contains(note.id)
            ? 'Read · ${note.minutes} min refresher'
            : '${note.minutes} min read',
        onTap: () => openNote(context, note),
      ),
    ];
  }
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
    final t = context.arena;
    const onHero = Colors.white;
    final heroBg = t.isDark ? const Color(0xFF3B33A8) : Brand.indigo;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: heroBg,
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      child: Stack(
        children: [
          // Decorative rings.
          Positioned(
            right: -60,
            top: -60,
            child: Container(
              width: 200,
              height: 200,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.10),
                  width: 28,
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            top: 18,
            child: Opacity(
              opacity: played ? 0.6 : 1,
              child: const ArenaArt(
                kind: ArtKind.daily,
                color: Brand.amber,
                size: 84,
                onDark: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(100),
                  ),
                  child: Text(
                    played ? 'COMPLETED TODAY' : 'DAILY TRAINING',
                    style: context.type.labelSmall!.copyWith(
                      color: onHero,
                      letterSpacing: 1,
                    ),
                  ),
                ),
                const SizedBox(height: Space.l),
                Padding(
                  padding: const EdgeInsets.only(right: 96),
                  child: Text(
                    played ? '$score points today' : 'Today\'s challenge',
                    style: context.type.headlineSmall!.copyWith(color: onHero),
                  ),
                ),
                const SizedBox(height: Space.xs),
                Padding(
                  padding: const EdgeInsets.only(right: 96),
                  child: Text(
                    played
                        ? 'Nicely done. A new challenge unlocks tomorrow.'
                        : '${rounds.length} activities · about 5 min · '
                              'ranked against your school, region and nation',
                    style: context.type.bodyMedium!.copyWith(
                      color: Colors.white.withValues(alpha: 0.8),
                    ),
                  ),
                ),
                const SizedBox(height: Space.l),
                Wrap(
                  spacing: Space.s,
                  runSpacing: Space.s,
                  children: [
                    for (final r in rounds)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(Radii.sm),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              played ? Icons.check_rounded : r.icon,
                              size: 15,
                              color: onHero,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              r.title,
                              style: context.type.labelSmall!.copyWith(
                                color: onHero,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: Space.xl),
                SizedBox(
                  width: double.infinity,
                  child: played
                      ? OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: onHero,
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.5),
                              width: 1.5,
                            ),
                          ),
                          onPressed: () =>
                              ShellScope.maybeOf(context)?.goTo(Tabs.rankings),
                          icon: const Icon(Icons.leaderboard_rounded),
                          label: const Text('See where you rank'),
                        )
                      : FilledButton.icon(
                          key: const Key('startDaily'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Brand.amber,
                            foregroundColor: const Color(0xFF20243A),
                          ),
                          onPressed: () => openDaily(context),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text('Start training'),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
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
        vertical: Space.l,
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
  const _RecentCard({required this.activity, required this.onTap});
  final ResolvedActivity activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 156,
      child: Panel(
        onTap: onTap,
        padding: const EdgeInsets.all(Space.m),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ArtTile(kind: activity.art, color: activity.color, size: 44),
            const Spacer(),
            Text(
              activity.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleSmall,
            ),
            Text(
              activity.kind,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _RecommendRow extends StatelessWidget {
  const _RecommendRow({
    required this.art,
    required this.color,
    required this.eyebrow,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final ArtKind art;
  final Color color;
  final String eyebrow;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      onTap: onTap,
      padding: const EdgeInsets.all(Space.m),
      child: Row(
        children: [
          ArtTile(kind: art, color: color, size: 64),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow.toUpperCase(),
                  style: context.type.labelSmall!.copyWith(
                    color: t.ink(color),
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(detail, style: context.type.bodySmall),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: t.textMuted),
        ],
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
            color: t.accent,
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
            color: Brand.coral,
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
