import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/motion.dart';
import '../core/progress.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../services/app_state.dart';
import '../services/backend.dart';
import '../services/ranked_overview.dart';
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
    final ranked = app.ranked;

    return TabPage(
      onRefresh: app.refreshRanked,
      children: [
        _Header(profile: p, streak: app.currentStreak),
        if (ranked == null) ...[
          const SectionHeader('Ranked record', top: Space.xxl),
          RankedUnavailable(
            failed: app.rankedFailed,
            onRetry: app.refreshRanked,
          ),
        ] else ...[
          SectionHeader(
            'Ranked record',
            top: Space.xxl,
            trailing: switch (ranked.record.winRate) {
              final r? => SectionNote('$r% win rate'),
              null => null,
            },
          ),
          _RankedRecordView(ranked: ranked),
          const SectionHeader('Arena ratings', top: Space.xxl),
          _ArenaRatings(
            ranked: ranked,
            subjects: practiceSubjectsFor(p.subjects),
          ),
        ],
        SectionHeader(
          'Badges',
          top: Space.xxl,
          trailing: SectionNote('$earned of ${achievements.length}'),
        ),
        _BadgeGrid(achievements: achievements),
        const SectionHeader(
          'Last 14 days',
          top: Space.xxl,
          trailing: SectionNote('Daily Challenge points'),
        ),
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
  const _Header({required this.profile, required this.streak});
  final PlayerProfile profile;
  final int streak;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final p = profile;
    final initial = p.name.trim().isEmpty ? '?' : p.name.trim()[0];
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
              Text(
                [
                  'Level ${p.xpLevel}',
                  ?p.level?.label,
                  if (streak > 0) '$streak-day streak',
                ].join(' · '),
                style: context.type.bodyMedium!.copyWith(color: t.textMuted),
              ),
              const SizedBox(height: Space.s),
              ProgressBar(
                value: p.levelProgress,
                color: t.accentFill,
                trackColor: t.surfaceAlt,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Wins, losses and draws in ranked matches, with the latest results: a
/// recorded run's result arrives after the student has left the match.
class _RankedRecordView extends StatelessWidget {
  const _RankedRecordView({required this.ranked});
  final RankedOverview ranked;

  @override
  Widget build(BuildContext context) {
    final r = ranked.record;
    final recent = ranked.runs.take(3).toList();
    final notes = [
      if (ranked.runs.length >= rankedHistoryLimit)
        'From your last $rankedHistoryLimit matches.',
      if (r.waiting > 0)
        '${r.waiting} ${r.waiting == 1 ? 'match' : 'matches'} waiting for '
            'results.',
      if (r.played == 0 && r.waiting == 0)
        'No ranked matches yet. Your record starts with your first match.',
      'Practice duels aren\'t counted.',
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: Space.m,
          children: [
            for (final (i, (n, label)) in [
              (r.wins, r.wins == 1 ? 'win' : 'wins'),
              (r.losses, r.losses == 1 ? 'loss' : 'losses'),
              (r.draws, r.draws == 1 ? 'draw' : 'draws'),
            ].indexed)
              Expanded(
                child: Semantics(
                  key: Key('record-$i'),
                  label: '$n $label',
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: Space.l),
                    decoration: BoxDecoration(
                      color: context.arena.tile(i),
                      borderRadius: BorderRadius.circular(Radii.xl),
                    ),
                    child: Column(
                      children: [
                        Text('$n', style: context.type.headlineSmall),
                        Text(label, style: context.type.bodySmall),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: Space.s),
        Text(notes.join(' '), style: context.type.bodySmall),
        if (recent.isNotEmpty) ...[
          const SizedBox(height: Space.l),
          Text('Recent results', style: context.type.titleSmall),
          for (final run in recent)
            _RecentResult(
              result: run,
              ladder: ranked.ladders
                  .where((l) => l.id == run.ladderId)
                  .firstOrNull
                  ?.title,
            ),
        ],
      ],
    );
  }
}

class _RecentResult extends StatelessWidget {
  const _RecentResult({required this.result, this.ladder});
  final RankedResult result;
  final String? ladder;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final r = result;
    final m = r.results.isEmpty ? null : r.results.last;
    final (text, color) = switch (r.status) {
      RankedStatus.reserved ||
      RankedStatus.playing => ('In progress', t.textMuted),
      RankedStatus.pending => ('Waiting for an opponent', t.textMuted),
      RankedStatus.void_ => ('Not rated', t.textMuted),
      RankedStatus.settled => (
        '${switch (m?.outcome) {
              'win' => 'Won',
              'draw' => 'Drew',
              _ => 'Lost',
            }}'
            '${m == null ? '' : ' vs ${m.opponent.name}'}'
            '${m?.net == null ? '' : ' · ${m!.net! >= 0 ? '+' : '−'}${m.net!.abs().round()}'}',
        m?.outcome == 'loss' ? t.wrong : t.correct,
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${ladder ?? 'Ranked'} · ${r.score}/${r.total}',
              style: context.type.bodySmall,
            ),
          ),
          Text(
            text,
            style: context.type.labelMedium!.copyWith(color: t.ink(color)),
          ),
        ],
      ),
    );
  }
}

/// Overall first, then each subject.
class _ArenaRatings extends StatelessWidget {
  const _ArenaRatings({required this.ranked, required this.subjects});
  final RankedOverview ranked;
  final List<Subject> subjects;

  @override
  Widget build(BuildContext context) {
    final rows = <(Subject?, RankedLadder?)>[
      (null, ranked.overall),
      for (final s in subjects) (s, ranked.specialist(s)),
    ];
    final rated = [
      for (final (_, l) in rows)
        if (l?.rating != null) l!,
    ];
    final note = rated.any((l) => l.provisional)
        ? 'Provisional ratings settle after a few more matches.'
        : rated.isNotEmpty
        ? null
        : ranked.isOpen(subjects)
        ? 'Play a ranked match to get your first rating.'
        : 'Ranked duels open soon. Your first match gives you a rating.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (s, l)) in rows.indexed) ...[
          if (i > 0) const SizedBox(height: Space.m),
          _row(context, s, l),
        ],
        if (note != null) ...[
          const SizedBox(height: Space.s),
          Text(note, style: context.type.bodySmall),
        ],
      ],
    );
  }

  Widget _row(BuildContext context, Subject? s, RankedLadder? l) {
    final rating = l?.rating;
    return Panel(
      key: ValueKey('rating-${s?.name ?? 'overall'}'),
      radius: Radii.lg,
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.m,
          children: [
            Text(s?.shortLabel ?? 'Overall', style: context.type.titleMedium),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Space.l,
              children: [
                // Every unrated ladder is provisional too; the tag is for
                // ratings.
                if (rating != null && l!.provisional)
                  Tag('Provisional', color: context.arena.warning)
                else
                  Text(
                    s == null ? 'All-rounder' : 'Specialist',
                    style: context.type.bodySmall,
                  ),
                Text(
                  rating != null
                      ? formatNumber(rating)
                      : s == null
                      ? 'Unranked'
                      : 'Unrated',
                  style: context.type.titleMedium,
                ),
              ],
            ),
          ],
        ),
      ),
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
        title: 'No scores yet',
        message: 'Play today\'s Daily Challenge to start your chart',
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
              Text(
                'Best ${formatNumber(best.$2!)}',
                style: context.type.titleSmall,
              ),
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
