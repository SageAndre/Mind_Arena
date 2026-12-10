import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/theme.dart';
import '../services/app_state.dart';
import '../widgets/scenes.dart';
import '../widgets/ui.dart';
import 'launch.dart';

/// Arena: a duel, the quick games with personal bests, and the duel record.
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
    return TabPage(
      children: [
        const PageHeader(title: 'Arena'),
        HeroCard(
          scene: const DuelScene(),
          title: 'Duel',
          subtitle: app.backend.simulatedDuels
              ? 'Simulated rival'
              : '5 questions, 1 v 1',
          action: HeroButton(
            key: const Key('findMatch'),
            label: 'Find match',
            onPressed: () => openDuel(context),
          ),
        ),
        const SectionHeader('Games'),
        for (final (i, g) in practiceGames.indexed) ...[
          if (i > 0) const SizedBox(height: Space.m),
          _GameRow(index: i, game: g, best: p.bestScores[g.id]),
        ],
        const SizedBox(height: Space.xl),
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
      ],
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
    return Pressable(
      key: ValueKey('game-${game.id}'),
      onTap: () => openGame(context, game),
      semanticLabel:
          '${game.title}, ${game.skill.toLowerCase()} game, '
          '${best == null ? 'not played yet' : 'best $best'}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.xl,
            vertical: Space.l,
          ),
          decoration: BoxDecoration(
            color: t.tile(index),
            borderRadius: BorderRadius.circular(Radii.xl),
          ),
          child: Row(
            children: [
              ArtDisc(kind: game.art, color: game.color, size: 52),
              const SizedBox(width: Space.l),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(game.title, style: context.type.titleMedium),
                    Text(game.length, style: context.type.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: Space.m),
              Text(
                best == null ? 'New' : _grouped(best!),
                style: context.type.titleMedium!.copyWith(
                  color: best == null ? t.accent : t.textMuted,
                  fontFeatures: const [FontFeature.tabularFigures()],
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

/// 2450 → "2 450": a thin space between thousands, as the design shows.
String _grouped(int n) {
  final s = n.toString();
  final out = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) out.write(' ');
    out.write(s[i]);
  }
  return out.toString();
}
