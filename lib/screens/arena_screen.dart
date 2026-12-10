import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/shell_scope.dart';
import '../widgets/ui.dart';
import 'launch.dart';

class ArenaScreen extends StatelessWidget {
  const ArenaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final drills = subjectsMineFirst(p.subjects);
    return TabPage(
      children: [
        const PageHeader(
          eyebrow: 'Compete and train',
          title: 'Arena',
          subtitle: 'Duel other players, or sharpen a skill in a quick game.',
        ),
        // 1. Live duels.
        _DuelHero(
          won: p.duelsWon,
          played: p.duelsPlayed,
          simulated: app.backend.simulatedDuels,
        ),
        // 2. Daily competition.
        const SectionHeader('Daily competition'),
        _DailyCompetition(played: app.playedDailyToday, score: app.todayScore),
        // 3. Quick games.
        const SectionHeader(
          'Quick games',
          caption: 'Each one trains a different skill',
        ),
        LayoutBuilder(
          builder: (context, c) {
            final wide = c.maxWidth > 560;
            return Wrap(
              spacing: Space.m,
              runSpacing: Space.m,
              children: [
                for (final g in practiceGames)
                  SizedBox(
                    width: wide ? (c.maxWidth - Space.m * 2) / 3 : c.maxWidth,
                    child: _GameCard(
                      game: g,
                      best: p.bestScores[g.id],
                      compact: wide,
                    ),
                  ),
              ],
            );
          },
        ),
        // 4. Practice arena: subject drills.
        const SectionHeader(
          'Practice arena',
          caption: 'Five-question subject drills, explained as you go',
        ),
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: drills.length,
            separatorBuilder: (_, _) => const SizedBox(width: Space.s),
            itemBuilder: (context, i) {
              final s = drills[i];
              return ActionChip(
                avatar: ArenaArt(kind: s.art, color: s.color, size: 20),
                label: Text(s.label),
                labelStyle: context.type.titleSmall,
                side: BorderSide(color: context.arena.border),
                backgroundColor: context.arena.surface,
                shape: const StadiumBorder(),
                onPressed: () => openSubjectPractice(context, s),
              );
            },
          ),
        ),
        // 5. Personal bests.
        const SectionHeader('Personal bests'),
        _PersonalBests(profile: p),
      ],
    );
  }
}

class _DuelHero extends StatelessWidget {
  const _DuelHero({
    required this.won,
    required this.played,
    required this.simulated,
  });

  final int won;
  final int played;
  final bool simulated;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final bg = t.isDark ? const Color(0xFF2E2754) : const Color(0xFF23204A);
    final lost = played - won;
    final rate = played == 0 ? null : (won / played * 100).round();
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(Radii.xl),
      ),
      child: Stack(
        children: [
          // Whole composition inside the card: cropping it cut the second
          // player's circle in half.
          const Positioned(
            right: Space.s,
            top: Space.s,
            child: ArenaArt(
              kind: ArtKind.liveDuel,
              color: Brand.coral,
              size: 128,
              onDark: true,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Space.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Tag(
                  'LIVE DUEL',
                  color: Brand.coral,
                  icon: Icons.bolt_rounded,
                  solid: true,
                ),
                const SizedBox(height: Space.l),
                Padding(
                  padding: const EdgeInsets.only(right: 110),
                  child: Text(
                    '1v1 trivia duel',
                    style: context.type.headlineSmall!.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: Space.xs),
                Padding(
                  padding: const EdgeInsets.only(right: 110),
                  child: Text(
                    '5 questions. Same questions for both players. Faster '
                    'correct answers score more.',
                    style: context.type.bodyMedium!.copyWith(
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ),
                const SizedBox(height: Space.xl),
                Row(
                  children: [
                    _HeroStat(value: '$won', label: 'Wins'),
                    _HeroStat(value: '$lost', label: 'Losses'),
                    _HeroStat(
                      value: rate == null ? '–' : '$rate%',
                      label: 'Win rate',
                    ),
                  ],
                ),
                const SizedBox(height: Space.xl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Brand.coral,
                      foregroundColor: const Color(0xFF20243A),
                    ),
                    onPressed: () => openDuel(context),
                    icon: const Icon(Icons.search_rounded),
                    label: const Text('Find a match'),
                  ),
                ),
                if (simulated) ...[
                  const SizedBox(height: Space.m),
                  Text(
                    'Preview mode: opponents are simulated on this device '
                    'until online play is connected.',
                    style: context.type.labelSmall!.copyWith(
                      color: Colors.white.withValues(alpha: 0.65),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: context.type.titleLarge!.copyWith(color: Colors.white),
          ),
          Text(
            label,
            style: context.type.labelSmall!.copyWith(
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyCompetition extends StatelessWidget {
  const _DailyCompetition({required this.played, required this.score});
  final bool played;
  final int? score;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      onTap: played
          ? () => ShellScope.maybeOf(context)?.goTo(Tabs.rankings)
          : () => openDaily(context),
      child: Row(
        children: [
          ArtTile(kind: ArtKind.daily, color: t.accent, size: 64),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily Challenge', style: context.type.titleMedium),
                const SizedBox(height: 2),
                Text(
                  played
                      ? 'You scored $score today. See how you rank.'
                      : 'Same 3 rounds for everyone today. Only your first '
                            'attempt counts.',
                  style: context.type.bodySmall,
                ),
                const SizedBox(height: Space.s),
                played
                    ? Tag(
                        'Completed',
                        color: t.correct,
                        icon: Icons.check_rounded,
                      )
                    : Tag(
                        'Open now',
                        color: t.accent,
                        icon: Icons.schedule_rounded,
                      ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: t.textMuted),
        ],
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  const _GameCard({
    required this.game,
    required this.best,
    required this.compact,
  });

  final GameInfo game;
  final int? best;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final c = game.color;
    final art = Container(
      width: compact ? double.infinity : 112,
      height: compact ? 110 : 112,
      decoration: BoxDecoration(
        color: t.tint(c, 1.2),
        borderRadius: BorderRadius.circular(Radii.md),
      ),
      alignment: Alignment.center,
      child: ArenaArt(kind: game.art, color: c, size: 84),
    );
    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          game.skill.toUpperCase(),
          style: context.type.labelSmall!.copyWith(
            color: t.ink(c),
            letterSpacing: 1,
          ),
        ),
        const SizedBox(height: 2),
        Text(game.title, style: context.type.titleLarge),
        const SizedBox(height: Space.xs),
        Text(
          game.tagline,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: context.type.bodySmall,
        ),
        const SizedBox(height: Space.m),
        Wrap(
          spacing: Space.s,
          runSpacing: Space.xs,
          children: [
            Tag(game.length, color: c, icon: Icons.schedule_rounded),
            if (best != null)
              Tag('Best $best', color: c, icon: Icons.emoji_events_rounded),
          ],
        ),
      ],
    );
    return Panel(
      onTap: () => openGame(context, game),
      padding: const EdgeInsets.all(Space.m),
      child: compact
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                art,
                const SizedBox(height: Space.m),
                info,
              ],
            )
          : Row(
              children: [
                art,
                const SizedBox(width: Space.l),
                Expanded(child: info),
              ],
            ),
    );
  }
}

class _PersonalBests extends StatelessWidget {
  const _PersonalBests({required this.profile});
  final PlayerProfile profile;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final any = practiceGames.any((g) => profile.bestScores.containsKey(g.id));
    if (!any) {
      return Panel(
        child: EmptyState(
          icon: Icons.emoji_events_rounded,
          title: 'No personal bests yet',
          message: 'Play any quick game and your best score will appear here.',
          action: FilledButton(
            onPressed: () => openGame(context, practiceGames.first),
            child: Text('Play ${practiceGames.first.title}'),
          ),
        ),
      );
    }
    return Panel(
      child: Column(
        children: [
          for (final (i, g) in practiceGames.indexed) ...[
            if (i > 0) const SizedBox(height: Space.l),
            Row(
              children: [
                ArtTile(
                  kind: g.art,
                  color: g.color,
                  size: 40,
                  radius: Radii.sm,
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
                              g.title,
                              style: context.type.titleSmall,
                            ),
                          ),
                          Text(
                            profile.bestScores[g.id]?.toString() ?? '–',
                            style: context.type.titleSmall,
                          ),
                          if (g.maxScore != null)
                            Text(
                              ' / ${g.maxScore}',
                              style: context.type.labelSmall,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      g.maxScore == null
                          ? Text(
                              profile.bestScores.containsKey(g.id)
                                  ? 'No score cap: keep pushing'
                                  : 'Not played yet',
                              style: context.type.labelSmall,
                            )
                          : ProgressBar(
                              value:
                                  (profile.bestScores[g.id] ?? 0) / g.maxScore!,
                              color: g.color,
                              height: 6,
                              trackColor: t.surfaceAlt,
                            ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
