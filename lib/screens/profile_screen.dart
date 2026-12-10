import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/motion.dart';
import '../core/progress.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../services/app_state.dart';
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
    final earned = achievements.where((a) => a.earned).length;
    final longest = longestStreak(p.dailyScores.keys);
    // The student's subjects (or the general ones), plus any other subject
    // they have already scored in.
    final mine = practiceSubjectsFor(p.subjects);
    final shown = mine.isEmpty ? Subject.general : mine;
    final meterSubjects = [
      for (final s in subjectsMineFirst(p.subjects))
        if (shown.contains(s) || p.bestScores[s.practiceId] != null) s,
    ];

    return TabPage(
      children: [
        _Header(profile: p, onEdit: () => _editProfile(context)),
        const SectionHeader('Progress', top: Space.xxl),
        _StatGrid(
          items: [
            ('${app.currentStreak}', 'Day streak', 'Longest: $longest'),
            ('${p.dailyScores.length}', 'Daily challenges', 'Completed'),
            (
              p.questionsAnswered == 0 ? '–' : '${(p.accuracy * 100).round()}%',
              'Accuracy',
              '${p.questionsCorrect} of ${p.questionsAnswered} correct',
            ),
            (
              '${p.duelsWon}–${p.duelsPlayed - p.duelsWon}',
              'Duel record',
              '${p.duelsPlayed} played',
            ),
          ],
        ),
        SectionHeader(
          'Badges',
          trailing: Tag(
            '$earned / ${achievements.length}',
            color: Brand.amber,
            icon: Icons.workspace_premium_rounded,
          ),
        ),
        _BadgeGrid(achievements: achievements),
        const SectionHeader(
          'Subject mastery',
          caption: 'Best quiz score in each subject',
        ),
        Panel(
          child: Column(
            children: [
              for (final (i, s) in meterSubjects.indexed) ...[
                if (i > 0) const SizedBox(height: Space.l),
                _MeterRow(
                  index: i,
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
        const SectionHeader('Game records', caption: 'Personal bests'),
        Panel(
          child: Column(
            children: [
              for (final (i, g) in practiceGames.indexed) ...[
                if (i > 0) const SizedBox(height: Space.l),
                _MeterRow(
                  index: i,
                  art: g.art,
                  color: g.color,
                  label: '${g.title} · ${g.skill}',
                  value: p.bestScores[g.id],
                  max: g.maxScore,
                ),
              ],
            ],
          ),
        ),
        const SectionHeader('Last 14 days', caption: 'Daily Challenge scores'),
        Panel(
          padding: const EdgeInsets.all(Space.xl),
          child: _HistoryChart(days: recentDailyHistory(p, app.now, 14)),
        ),
        const SizedBox(height: Space.xl),
        _SettingRow(
          label: 'Edit profile',
          detail: 'Nickname, level, school and subjects',
          onTap: () => _editProfile(context),
        ),
        _SettingRow(
          label: 'Appearance',
          detail: switch (app.themeMode) {
            ThemeMode.system => 'Follows your phone',
            ThemeMode.light => 'Light',
            ThemeMode.dark => 'Dark',
          },
          onTap: () => _chooseAppearance(context),
        ),
        _SettingRow(
          label: 'Reset progress',
          detail: 'Start again on this phone. Online scores are kept.',
          color: t.wrongInk,
          onTap: () => _confirmReset(context),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.profile, required this.onEdit});
  final PlayerProfile profile;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final p = profile;
    final initial = p.name.trim().isEmpty ? '?' : p.name.trim()[0];
    final into = p.xp % PlayerProfile.xpPerLevel;
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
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
                style: context.type.headlineMedium!.copyWith(
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: Space.l),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.headlineSmall,
                  ),
                  const SizedBox(height: 2),
                  _IconLine(
                    icon: Icons.school_rounded,
                    text: p.hasSchool ? p.school : 'Independent learner',
                  ),
                  if (p.level != null)
                    _IconLine(
                      icon: Icons.menu_book_rounded,
                      text:
                          '${p.level!.label} · ${p.subjects.length} '
                          '${p.subjects.length == 1 ? 'subject' : 'subjects'}',
                    ),
                  _IconLine(
                    icon: Icons.place_rounded,
                    text: '${p.region}, ${p.nation}',
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Edit profile',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_rounded),
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('Level ${p.xpLevel}', style: context.type.titleMedium),
            const SizedBox(width: Space.s),
            CountUp(
              value: p.xp,
              format: (v) => '$v XP',
              style: context.type.bodyMedium!.copyWith(color: t.textMuted),
            ),
            const SizedBox(width: Space.s),
            Expanded(
              child: Text(
                '${PlayerProfile.xpPerLevel - into} XP to level '
                '${p.xpLevel + 1}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: context.type.labelSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s),
        ProgressBar(
          value: p.levelProgress,
          color: t.accentFill,
          trackColor: t.surfaceAlt,
          height: 10,
        ),
      ],
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Row(
      children: [
        Icon(icon, size: 15, color: context.arena.textMuted),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.bodySmall,
          ),
        ),
      ],
    ),
  );
}

/// Two columns of tinted stat tiles on phones, four on wide screens.
class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.items});

  /// Value, label and detail line.
  final List<(String, String, String)> items;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 560 ? 4 : 2;
        const gap = Space.m;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (i, (value, label, detail)) in items.indexed)
              SizedBox(
                width: w,
                child: Semantics(
                  label: '$label: $value. $detail',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.all(Space.l),
                    decoration: BoxDecoration(
                      // Checkerboard, so neighbours always differ.
                      color: t.tile((i ~/ cols + i % cols) % 2),
                      borderRadius: BorderRadius.circular(Radii.xl),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(value, style: context.type.headlineSmall),
                        ),
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.titleSmall,
                        ),
                        Text(
                          detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.type.labelSmall,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.label,
    required this.detail,
    required this.onTap,
    this.color,
  });

  final String label;
  final String detail;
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
          padding: const EdgeInsets.symmetric(vertical: Space.m),
          constraints: const BoxConstraints(minHeight: 64),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.border)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: context.type.titleMedium!.copyWith(color: color),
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

/// Every badge, with progress towards the locked ones.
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
                child: Tooltip(
                  message: a.earned
                      ? '${a.title}: ${a.description}'
                      : '${a.description} (${a.progress}/${a.target})',
                  triggerMode: TooltipTriggerMode.tap,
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
    required this.index,
    required this.art,
    required this.color,
    required this.label,
    required this.value,
    required this.max,
  });

  final int index;
  final ArtKind art;
  final Color color;
  final String label;
  final int? value;

  /// Null when the score is uncapped: no bar is drawn.
  final int? max;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: t.tile(index),
            shape: BoxShape.circle,
          ),
          child: ArtDisc(kind: art, color: color, size: 38),
        ),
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
                    value == null
                        ? 'Not played'
                        : max == null
                        ? '$value'
                        : '$value / $max',
                    style: context.type.labelSmall!.copyWith(
                      color: value == null ? t.textMuted : t.text,
                    ),
                  ),
                ],
              ),
              if (max != null) ...[
                const SizedBox(height: 6),
                ProgressBar(
                  value: (value ?? 0) / max!,
                  color: t.accentFill,
                  trackColor: t.surfaceAlt,
                  height: 6,
                ),
              ] else if (value != null) ...[
                const SizedBox(height: 2),
                Text(
                  'No score cap: keep pushing',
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

/// Bars of recent Daily Challenge scores, the best one darker.
class _HistoryChart extends StatelessWidget {
  const _HistoryChart({required this.days});
  final List<(DateTime, int?)> days;

  static const _dayLetters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${played.length}',
                        style: context.type.titleLarge,
                      ),
                      TextSpan(
                        text: ' of ${days.length} days played',
                        style: context.type.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
              Text('Best ${best.$2}', style: context.type.titleSmall),
            ],
          ),
          const SizedBox(height: Space.l),
          SizedBox(
            height: chartH + 22,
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
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 3),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(
                                begin: 0,
                                end: score == null
                                    ? 0
                                    : score / maxScore * chartH,
                              ),
                              duration: Motion.duration(context, Motion.gentle),
                              curve: Motion.ease,
                              builder: (context, h, _) => Container(
                                height: h < 12 ? 12 : h,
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
                          const SizedBox(height: 6),
                          Text(
                            _dayLetters[d.weekday - 1],
                            style: context.type.labelSmall,
                          ),
                        ],
                      ),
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
