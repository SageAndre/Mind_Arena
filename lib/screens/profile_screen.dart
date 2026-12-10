import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../core/progress.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/ui.dart';
import 'onboarding_screen.dart';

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
        // Personal information.
        Row(
          children: [
            InitialsAvatar(name: p.name, size: 76, ring: true, color: t.accent),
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
              onPressed: () => _editProfile(context),
              icon: const Icon(Icons.edit_rounded),
            ),
          ],
        ),
        const SizedBox(height: Space.xl),
        // Level.
        _LevelPanel(xp: p.xp, level: p.xpLevel, progress: p.levelProgress),
        // Progress stats.
        const SectionHeader('Progress', top: Space.xxl),
        _StatsGrid(
          items: [
            _Stat(
              Icons.local_fire_department_rounded,
              Brand.coral,
              '${app.currentStreak}',
              'Day streak',
              'Longest: $longest',
            ),
            _Stat(
              Icons.event_available_rounded,
              Brand.indigo,
              '${p.dailyScores.length}',
              'Daily challenges',
              'Completed',
            ),
            _Stat(
              Icons.track_changes_rounded,
              Brand.teal,
              p.questionsAnswered == 0 ? '–' : '${(p.accuracy * 100).round()}%',
              'Accuracy',
              '${p.questionsCorrect} of ${p.questionsAnswered} correct',
            ),
            _Stat(
              Icons.bolt_rounded,
              Brand.amber,
              '${p.duelsWon}–${p.duelsPlayed - p.duelsWon}',
              'Duel record',
              '${p.duelsPlayed} played',
            ),
          ],
        ),
        // Achievements.
        SectionHeader(
          'Achievements',
          trailing: Tag(
            '$earned / ${achievements.length}',
            color: Brand.amber,
            icon: Icons.workspace_premium_rounded,
          ),
        ),
        _AchievementGrid(achievements: achievements),
        // Performance.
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
        // Training history.
        const SectionHeader(
          'Training history',
          caption: 'Daily Challenge scores, last 14 days',
        ),
        Panel(child: _HistoryChart(days: recentDailyHistory(p, app.now, 14))),
        // Settings.
        const SectionHeader('Settings'),
        Panel(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(Space.l),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.palette_rounded, color: t.textMuted),
                        const SizedBox(width: Space.m),
                        Text('Appearance', style: context.type.titleMedium),
                      ],
                    ),
                    const SizedBox(height: Space.m),
                    SegmentedTabs<ThemeMode>(
                      compact: true,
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
                  ],
                ),
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.person_outline_rounded),
                title: const Text('Edit profile'),
                subtitle: const Text('Nickname, level, school and subjects'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _editProfile(context),
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.restart_alt_rounded, color: t.wrongInk),
                title: Text(
                  'Reset progress',
                  style: context.type.titleMedium!.copyWith(color: t.wrongInk),
                ),
                subtitle: const Text(
                  'Start again on this phone. Online scores are kept.',
                ),
                onTap: () => _confirmReset(context),
              ),
            ],
          ),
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

class _LevelPanel extends StatelessWidget {
  const _LevelPanel({
    required this.xp,
    required this.level,
    required this.progress,
  });

  final int xp;
  final int level;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final into = xp % PlayerProfile.xpPerLevel;
    return Panel(
      padding: const EdgeInsets.all(Space.xl),
      child: Row(
        children: [
          ProgressRing(
            value: progress,
            color: t.accent,
            size: 84,
            stroke: 8,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('LVL', style: context.type.labelSmall),
                Text('$level', style: context.type.headlineSmall),
              ],
            ),
          ),
          const SizedBox(width: Space.xl),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CountUp(
                  value: xp,
                  format: (v) => '$v XP',
                  style: context.type.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  '${PlayerProfile.xpPerLevel - into} XP to level ${level + 1}',
                  style: context.type.bodySmall,
                ),
                const SizedBox(height: Space.m),
                ProgressBar(value: progress, height: 8),
                const SizedBox(height: 6),
                Text(
                  '$into / ${PlayerProfile.xpPerLevel}',
                  style: context.type.labelSmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat {
  const _Stat(this.icon, this.color, this.value, this.label, this.detail);
  final IconData icon;
  final Color color;
  final String value;
  final String label;
  final String detail;
}

/// Two columns on phones, four on wide screens. Height follows content, so
/// long values or large text sizes never overflow.
class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.items});
  final List<_Stat> items;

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
            for (final s in items)
              SizedBox(
                width: w,
                child: Panel(
                  padding: const EdgeInsets.all(Space.l),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: t.tint(s.color, 1.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(s.icon, size: 19, color: t.ink(s.color)),
                      ),
                      const SizedBox(height: Space.m),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(s.value, style: context.type.headlineSmall),
                      ),
                      Text(
                        s.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.titleSmall,
                      ),
                      Text(
                        s.detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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

class _AchievementGrid extends StatelessWidget {
  const _AchievementGrid({required this.achievements});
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
          runSpacing: gap,
          children: [
            for (final a in achievements)
              SizedBox(
                width: w,
                child: Tooltip(
                  message: a.earned
                      ? '${a.title}: ${a.description}'
                      : '${a.description} (${a.progress}/${a.target})',
                  triggerMode: TooltipTriggerMode.tap,
                  child: Panel(
                    padding: const EdgeInsets.symmetric(
                      vertical: Space.l,
                      horizontal: Space.s,
                    ),
                    child: Column(
                      children: [
                        ProgressRing(
                          value: a.fraction,
                          color: a.earned ? a.color : t.textMuted,
                          size: 54,
                          stroke: 4,
                          trackColor: t.surfaceAlt,
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: a.earned ? a.color : t.surfaceAlt,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              a.earned ? a.icon : Icons.lock_rounded,
                              size: 20,
                              color: a.earned ? Colors.white : t.textMuted,
                            ),
                          ),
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

  /// Null when the score is uncapped: no bar is drawn.
  final int? max;

  @override
  Widget build(BuildContext context) {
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
                    value == null
                        ? 'Not played'
                        : max == null
                        ? '$value'
                        : '$value / $max',
                    style: context.type.labelSmall!.copyWith(
                      color: value == null
                          ? context.arena.textMuted
                          : context.arena.text,
                    ),
                  ),
                ],
              ),
              if (max != null) ...[
                const SizedBox(height: 6),
                ProgressBar(
                  value: (value ?? 0) / max!,
                  color: color,
                  height: 6,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Single-series bar chart of recent Daily Challenge scores.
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
    const chartH = 120.0;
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
              const SizedBox(width: Space.s),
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
                            child: score == null
                                ? Container(
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: t.surfaceAlt,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  )
                                : TweenAnimationBuilder<double>(
                                    tween: Tween(
                                      begin: 0,
                                      end: (score / maxScore) * chartH,
                                    ),
                                    duration: Motion.duration(
                                      context,
                                      Motion.gentle,
                                    ),
                                    curve: Curves.easeOutCubic,
                                    builder: (context, h, _) => Container(
                                      height: h < 4 ? 4 : h,
                                      decoration: BoxDecoration(
                                        color: d == best.$1
                                            ? t.accent
                                            : t.accent.withValues(alpha: 0.55),
                                        borderRadius:
                                            const BorderRadius.vertical(
                                              top: Radius.circular(4),
                                            ),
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
