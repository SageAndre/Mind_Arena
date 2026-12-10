import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/motion.dart';
import '../core/progress.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/scenes.dart';
import '../widgets/ui.dart';
import 'onboarding_screen.dart';

/// Fills for earned badges, in turn.
const _badgeFills = [Color(0xFF1F6FE5), Color(0xFFFFC857), Color(0xFF6EB2FF)];

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmReset(BuildContext context) async {
    final app = AppScope.read(context);
    final ok = await confirmAction(
      context,
      title: 'Reset progress on this phone?',
      message:
          'This clears your profile, streak, best scores and stats on this '
          'phone, and you set up your profile again. Your XP, Daily '
          'Challenge scores and weekly points are saved online and stay '
          'with your account.',
      confirmLabel: 'Reset',
      destructive: true,
    );
    if (ok) await app.resetProgress();
  }

  void _editProfile(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => const OnboardingScreen(editing: true),
    ),
  );

  void _openBadges(BuildContext context) => Navigator.push(
    context,
    MaterialPageRoute<void>(builder: (_) => const BadgesScreen()),
  );

  void _chooseAppearance(BuildContext context) => showModalBottomSheet<void>(
    context: context,
    builder: (_) => const _AppearanceSheet(),
  );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final t = context.arena;
    final achievements = achievementsFor(p, notesTotal: studyNotes.length);
    // Earned badges first, then the closest to being earned.
    final shown = [...achievements]
      ..sort((a, b) {
        if (a.earned != b.earned) return a.earned ? -1 : 1;
        return b.fraction.compareTo(a.fraction);
      });

    return TabPage(
      children: [
        _Header(profile: p),
        const SizedBox(height: Space.xl),
        Row(
          children: [
            _StatTile(
              index: 0,
              value: '${app.currentStreak}',
              label: 'day streak',
            ),
            const SizedBox(width: Space.m),
            _StatTile(
              index: 1,
              value: p.questionsAnswered == 0
                  ? '–'
                  : '${(p.accuracy * 100).round()}%',
              label: 'accuracy',
            ),
            const SizedBox(width: Space.m),
            _StatTile(index: 0, value: '${p.duelsWon}', label: 'duel wins'),
          ],
        ),
        SectionHeader(
          'Badges',
          trailing: TextButton(
            key: const Key('allBadges'),
            onPressed: () => _openBadges(context),
            child: Text(
              '${achievements.where((a) => a.earned).length} of '
              '${achievements.length}',
            ),
          ),
        ),
        Pressable(
          onTap: () => _openBadges(context),
          semanticLabel: 'See all badges',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final (i, a) in shown.take(4).indexed)
                HexBadge(
                  icon: a.icon,
                  color: _badgeFills[i % _badgeFills.length],
                  earned: a.earned,
                  size: 68,
                ),
            ],
          ),
        ),
        const SectionHeader('Last 14 days'),
        Panel(
          padding: const EdgeInsets.fromLTRB(
            Space.xl,
            Space.xl,
            Space.xl,
            Space.l,
          ),
          child: _HistoryChart(days: recentDailyHistory(p, app.now, 14)),
        ),
        const SizedBox(height: Space.xl),
        _SettingRow(label: 'Edit profile', onTap: () => _editProfile(context)),
        _SettingRow(
          label: 'Appearance',
          onTap: () => _chooseAppearance(context),
        ),
        _SettingRow(
          label: 'Reset progress',
          color: t.wrongInk,
          onTap: () => _confirmReset(context),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile});
  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final p = profile;
    final initial = p.name.trim().isEmpty ? '?' : p.name.trim()[0];
    final where = [
      if (p.level != null) p.level!.label,
      p.hasSchool ? p.school : p.region,
    ].join(' · ');
    return Row(
      children: [
        Container(
          width: 76,
          height: 76,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: t.accentFill,
            shape: BoxShape.circle,
          ),
          child: Text(
            initial.toUpperCase(),
            style: context.type.headlineMedium!.copyWith(color: Colors.white),
          ),
        ),
        const SizedBox(width: Space.xl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                p.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.headlineSmall,
              ),
              Text(
                'Level ${p.xpLevel} · ${p.xp} XP',
                style: context.type.bodyMedium!.copyWith(color: t.textMuted),
              ),
              const SizedBox(height: Space.s),
              ProgressBar(
                value: p.levelProgress,
                color: t.accentFill,
                trackColor: t.surfaceAlt,
                height: 8,
              ),
              if (where.isNotEmpty) ...[
                const SizedBox(height: Space.s),
                Text(
                  where,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.labelSmall,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.index,
    required this.value,
    required this.label,
  });

  final int index;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        label: '$value $label',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: Space.l),
          decoration: BoxDecoration(
            color: context.arena.tile(index),
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: context.type.headlineSmall),
              ),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({required this.label, required this.onTap, this.color});
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: context.type.titleMedium!.copyWith(color: color),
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

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          0,
          Space.page,
          Space.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Appearance', style: context.type.titleLarge),
            const SizedBox(height: Space.l),
            DecoratedBox(
              decoration: BoxDecoration(
                color: context.arena.surfaceAlt,
                borderRadius: BorderRadius.circular(100),
              ),
              child: SegmentedTabs<ThemeMode>(
                values: const [
                  ThemeMode.system,
                  ThemeMode.light,
                  ThemeMode.dark,
                ],
                labelOf: (m) => switch (m) {
                  ThemeMode.system => 'System',
                  ThemeMode.light => 'Light',
                  ThemeMode.dark => 'Dark',
                },
                selected: app.themeMode,
                onChanged: app.setThemeMode,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Every badge with its progress, and best quiz scores by subject.
class BadgesScreen extends StatelessWidget {
  const BadgesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final p = AppScope.of(context).profile;
    final achievements = achievementsFor(p, notesTotal: studyNotes.length);
    final mine = practiceSubjectsFor(p.subjects);
    final shownSubjects = mine.isEmpty ? Subject.general : mine;
    final meterSubjects = [
      for (final s in subjectsMineFirst(p.subjects))
        if (shownSubjects.contains(s) || p.bestScores[s.practiceId] != null) s,
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Badges')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.page,
          Space.s,
          Space.page,
          Space.xxl,
        ),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _BadgeGrid(achievements: achievements),
                const SectionHeader(
                  'Quiz bests',
                  caption: 'Best quiz score in each subject',
                ),
                Panel(
                  child: Column(
                    children: [
                      for (final (i, s) in meterSubjects.indexed) ...[
                        if (i > 0) const SizedBox(height: Space.l),
                        _MeterRow(
                          art: s.art,
                          color: s.color,
                          label: s.label,
                          value: p.bestScores[s.practiceId],
                          max: subjectQuizMaxScore,
                        ),
                      ],
                    ],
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

class _BadgeGrid extends StatelessWidget {
  const _BadgeGrid({required this.achievements});
  final List<Achievement> achievements;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 560 ? 5 : 3;
        const gap = Space.m;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: Space.xl,
          children: [
            for (final (i, a) in achievements.indexed)
              SizedBox(
                width: w,
                child: Semantics(
                  label: a.earned
                      ? '${a.title}, earned. ${a.description}'
                      : '${a.title}, ${a.progress} of ${a.target}. '
                            '${a.description}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      HexBadge(
                        icon: a.icon,
                        color: _badgeFills[i % _badgeFills.length],
                        earned: a.earned,
                        size: 64,
                      ),
                      const SizedBox(height: Space.s),
                      Text(
                        a.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: context.type.titleSmall!.copyWith(
                          color: a.earned ? t.text : t.textMuted,
                        ),
                      ),
                      Text(
                        a.earned ? 'Earned' : '${a.progress}/${a.target}',
                        style: context.type.labelSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        a.description,
                        maxLines: 3,
                        textAlign: TextAlign.center,
                        style: context.type.labelSmall,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MeterRow extends StatelessWidget {
  const _MeterRow({
    required this.art,
    required this.color,
    required this.label,
    required this.value,
    required this.max,
  });

  final ArtKind art;
  final Color color;
  final String label;
  final int? value;
  final int max;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Row(
      children: [
        ArtTile(kind: art, color: color, size: 36, radius: 10),
        const SizedBox(width: Space.m),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.titleSmall,
                    ),
                  ),
                  Text(
                    value == null ? 'Not played' : '$value / $max',
                    style: context.type.labelSmall!.copyWith(
                      color: value == null ? t.textMuted : t.text,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              ProgressBar(
                value: (value ?? 0) / max,
                color: t.accentFill,
                height: 6,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Bars of recent Daily Challenge scores, the best one darker.
class _HistoryChart extends StatelessWidget {
  const _HistoryChart({required this.days});
  final List<(DateTime, int?)> days;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final played = days.where((d) => d.$2 != null).toList();
    if (played.isEmpty) {
      return const EmptyState(
        icon: Icons.insights_rounded,
        title: 'No history yet',
        message: 'Complete a Daily Challenge and your scores will chart here.',
      );
    }
    final maxScore = played
        .map((d) => d.$2!)
        .reduce((a, b) => a > b ? a : b)
        .toDouble();
    final best = played.reduce((a, b) => a.$2! >= b.$2! ? a : b);
    const chartH = 110.0;
    return Semantics(
      label:
          'Daily Challenge scores for the last ${days.length} days. '
          'Played ${played.length} days, best ${best.$2}.',
      child: SizedBox(
        height: chartH,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final (d, score) in days)
              Expanded(
                child: Tooltip(
                  message: score == null
                      ? '${d.day}/${d.month}: not played'
                      : '${d.day}/${d.month}: $score points',
                  triggerMode: TooltipTriggerMode.tap,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0,
                        end: score == null ? 0 : score / maxScore * chartH,
                      ),
                      duration: Motion.duration(context, Motion.gentle),
                      curve: Motion.ease,
                      builder: (context, h, _) => Container(
                        height: h < 14 ? 14 : h,
                        decoration: BoxDecoration(
                          color: score == null
                              ? t.surfaceAlt
                              : d == best.$1
                              ? t.accentFill
                              : const Color(0xFF6EB2FF),
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
