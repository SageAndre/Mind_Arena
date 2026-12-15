import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../services/app_state.dart';
import '../services/backend.dart';
import '../widgets/art.dart';
import '../widgets/scenes.dart';
import '../widgets/shell_scope.dart';
import '../widgets/ui.dart';
import 'launch.dart';

/// Arena: duels, the daily competition, quick games with personal bests,
/// subject drills and the duel record.
class ArenaScreen extends StatelessWidget {
  const ArenaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final lost = p.duelsPlayed - p.duelsWon;
    final rate = p.duelsPlayed == 0
        ? null
        : (p.duelsWon / p.duelsPlayed * 100).round();
    final drills = subjectsMineFirst(p.subjects);
    return TabPage(
      children: [
        const PageHeader(
          title: 'Arena',
          subtitle: 'Duel other players, or sharpen a skill in a quick game.',
        ),
        const _RankedSection(),
        const SectionHeader('Casual'),
        HeroCard(
          scene: const DuelScene(),
          title: '1v1 trivia duel',
          subtitle: app.backend.simulatedDuels
              ? 'Simulated rival'
              : 'Live opponent',
          action: HeroButton(
            key: const Key('findMatch'),
            label: 'Find match',
            onPressed: () => openDuel(context),
          ),
          footer: Text(
            app.backend.simulatedDuels
                ? '5 questions. Same questions for both players. Faster '
                      'correct answers score more. Preview mode: opponents '
                      'are simulated on this device until online play is '
                      'connected.'
                : '5 questions. Same questions for both players. Faster '
                      'correct answers score more.',
            style: context.type.bodySmall!.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ),
        const SizedBox(height: Space.m),
        Row(
          children: [
            _RecordTile(value: '${p.duelsWon}', label: 'wins'),
            const SizedBox(width: Space.m),
            _RecordTile(value: '$lost', label: 'losses'),
            const SizedBox(width: Space.m),
            _RecordTile(
              value: rate == null ? '–' : '$rate%',
              label: 'win rate',
            ),
          ],
        ),
        const SectionHeader('Daily competition'),
        _DailyCompetition(played: app.playedDailyToday, score: app.todayScore),
        const SectionHeader(
          'Games',
          caption: 'Each one trains a different skill',
        ),
        for (final (i, g) in practiceGames.indexed) ...[
          if (i > 0) const SizedBox(height: Space.m),
          _GameRow(index: i, game: g, best: p.bestScores[g.id]),
        ],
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
                side: BorderSide.none,
                backgroundColor: context.arena.surface,
                shape: const StadiumBorder(),
                onPressed: () => openSubjectPractice(context, s),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Ranked ladders with the student's rating on each, and their latest
/// ranked results (a recorded run's result arrives later, so it shows here).
class _RankedSection extends StatefulWidget {
  const _RankedSection();

  @override
  State<_RankedSection> createState() => _RankedSectionState();
}

class _RankedSectionState extends State<_RankedSection> {
  late final AppState _app = AppScope.read(context);
  List<RankedLadder>? _ladders;
  List<RankedResult> _recent = const [];
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final ladders = await _app.backend.rankedLadders(_app.profile);
      final recent = ladders.isEmpty
          ? const <RankedResult>[]
          : await _app.backend.rankedHistory();
      if (!mounted) return;
      setState(() {
        _ladders = ladders;
        _recent = recent.take(3).toList();
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _play(RankedLadder l) async {
    await openRanked(context, l);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final ladders = _ladders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(
          'Ranked',
          caption: 'Your rating moves with every ranked match',
          top: 0,
        ),
        if (_failed)
          Panel(
            onTap: () {
              setState(() => _failed = false);
              _load();
            },
            child: Text(
              'Ranked play needs a connection. Tap to try again.',
              style: context.type.bodySmall,
            ),
          )
        else if (ladders == null)
          const LoadingState()
        else if (ladders.isEmpty)
          Panel(
            child: Text(
              'Ranked play opens when the app is connected to the Mind Arena '
              'server.',
              style: context.type.bodySmall,
            ),
          )
        else ...[
          for (final (i, l) in ladders.indexed) ...[
            if (i > 0) const SizedBox(height: Space.m),
            _LadderRow(ladder: l, onPlay: () => _play(l)),
          ],
          if (_recent.isNotEmpty) ...[
            const SizedBox(height: Space.l),
            Text('Recent results', style: context.type.titleSmall),
            const SizedBox(height: Space.s),
            for (final r in _recent)
              _RecentResult(
                result: r,
                ladder: ladders
                    .where((l) => l.id == r.ladderId)
                    .firstOrNull
                    ?.title,
              ),
          ],
        ],
      ],
    );
  }
}

class _LadderRow extends StatelessWidget {
  const _LadderRow({required this.ladder, required this.onPlay});
  final RankedLadder ladder;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final l = ladder;
    final playable = l.open && l.eligible;
    final subject = l.subject;
    final rating = l.rating == null
        ? 'Unrated · play to get a rating'
        : 'Rating ${l.rating!.round()}'
              '${l.provisional ? ' (provisional)' : ''} · ${l.matches} played';
    return Panel(
      key: ValueKey('ladder-${l.id}'),
      onTap: playable ? onPlay : null,
      child: Row(
        children: [
          ArtDisc(
            kind: subject?.art ?? ArtKind.liveDuel,
            color: subject?.color ?? t.accent,
            size: 48,
          ),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.title, style: context.type.titleMedium),
                const SizedBox(height: 2),
                Text(
                  subject == null
                      ? 'Mixed Maths and Science · ${l.setSize} questions'
                      : '${l.setSize} ${subject.label} questions',
                  style: context.type.bodySmall,
                ),
                const SizedBox(height: Space.s),
                if (!l.eligible)
                  Tag(
                    'For ${l.population} students',
                    color: t.textMuted,
                    icon: Icons.lock_rounded,
                  )
                else if (!l.open)
                  Tag('Opens soon', color: t.textMuted, icon: Icons.schedule)
                else
                  Tag(rating, color: t.accent, icon: Icons.trending_up_rounded),
              ],
            ),
          ),
          if (playable) Icon(Icons.chevron_right_rounded, color: t.textMuted),
        ],
      ),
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
          ArtDisc(kind: ArtKind.daily, color: t.accent, size: 56),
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

class _GameRow extends StatelessWidget {
  const _GameRow({required this.index, required this.game, this.best});

  final int index;
  final GameInfo game;
  final int? best;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final max = game.maxScore;
    final bestText = best == null
        ? 'not played yet'
        : max == null
        ? 'best $best, no score cap'
        : 'best $best of $max';
    return Pressable(
      key: ValueKey('game-${game.id}'),
      onTap: () => openGame(context, game),
      semanticLabel:
          '${game.title}, ${game.skill.toLowerCase()} game, '
          '${game.length}, $bestText',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(Space.l),
          decoration: BoxDecoration(
            color: t.tile(index),
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ArtDisc(kind: game.art, color: game.color, size: 56),
              const SizedBox(width: Space.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            game.skill.toUpperCase(),
                            style: context.type.labelSmall!.copyWith(
                              color: t.accent,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                        Text(
                          best == null ? 'New' : _grouped(best!),
                          style: context.type.titleMedium!.copyWith(
                            color: best == null ? t.accent : t.text,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (best != null && max != null)
                          Text(
                            ' / ${_grouped(max)}',
                            style: context.type.labelSmall,
                          ),
                      ],
                    ),
                    Text(game.title, style: context.type.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      '${game.tagline} · ${game.length}',
                      style: context.type.bodySmall,
                    ),
                    if (best != null && max != null) ...[
                      const SizedBox(height: Space.s),
                      ProgressBar(
                        value: best! / max,
                        color: t.accentFill,
                        trackColor: t.isDark ? t.background : t.surface,
                        height: 6,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile({required this.value, required this.label});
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
            color: context.arena.surface,
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: Column(
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: context.type.headlineSmall),
              ),
              Text(label, style: context.type.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}

/// 2450 → "2 450": a thin space between thousands.
String _grouped(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(' ');
    out.write(s[i]);
  }
  return out.toString();
}
