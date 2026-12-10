import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/daily.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../services/app_state.dart';
import '../widgets/art.dart';
import '../widgets/shell_scope.dart';
import '../widgets/ui.dart';
import 'launch.dart';
import 'topics_screen.dart';

/// Home: one thing to do today, and a few places to go next. Kept short on
/// purpose; stats and history live on Profile.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final firstName = p.name.split(' ').first;
    final weak = app.mastery.weakest(
      app.subjectCodes,
      today: app.today,
      limit: 2,
    );
    final subject = subjectOfTheDay(
      app.todaySeed,
      mine: practiceSubjectsFor(p.subjects),
    );
    // Suggest a game not played yet, otherwise rotate by day.
    final game = practiceGames.firstWhere(
      (g) => !p.bestScores.containsKey(g.id),
      orElse: () => practiceGames[app.todaySeed % practiceGames.length],
    );

    return TabPage(
      children: [
        // 1. Greeting and streak.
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
            _StreakChip(days: app.currentStreak),
          ],
        ),
        const SizedBox(height: Space.l),
        // 2. Level.
        _LevelBar(level: p.xpLevel, progress: p.levelProgress),
        const SizedBox(height: Space.xl),
        // 3. This week.
        _WeekDots(now: app.now, played: p.dailyScores.keys.toSet()),
        const SizedBox(height: Space.xxl),
        // 4. Today's training.
        _DailyCard(played: app.playedDailyToday, score: app.todayScore),
        // 5. Next up.
        const SectionHeader('Next up'),
        if (weak.isNotEmpty) ...[
          Panel(
            key: const Key('focusAreas'),
            padding: EdgeInsets.zero,
            radius: Radii.xl,
            child: Column(
              children: [
                for (final (i, (topic, m)) in weak.indexed) ...[
                  if (i > 0) const Divider(height: 1),
                  TopicRow(topic: topic, mastery: m),
                ],
              ],
            ),
          ),
          const SizedBox(height: Space.m),
        ],
        Row(
          children: [
            Expanded(
              child: _Tile(
                art: subject.art,
                color: subject.color,
                title: subject.label,
                detail: 'Practice',
                onTap: () => openSubjectPractice(context, subject),
              ),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: _Tile(
                art: game.art,
                color: game.color,
                title: game.title,
                detail: game.length,
                onTap: () => openGame(context, game),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.m),
        Row(
          children: [
            Expanded(
              child: _SmallCard(
                icon: Icons.leaderboard_rounded,
                label: 'Ranks',
                onTap: () => ShellScope.maybeOf(context)?.goTo(Tabs.rankings),
              ),
            ),
            const SizedBox(width: Space.m),
            Expanded(
              child: _SmallCard(
                icon: Icons.bolt_rounded,
                label: 'Quick duel',
                solid: true,
                onTap: () => openDuel(context),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Semantics(
      label: '$days day streak',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.m,
          vertical: Space.s,
        ),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(Radii.lg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              size: 20,
              color: Brand.amber,
            ),
            const SizedBox(width: Space.xs),
            Text('$days', style: context.type.titleMedium),
          ],
        ),
      ),
    );
  }
}

class _LevelBar extends StatelessWidget {
  const _LevelBar({required this.level, required this.progress});
  final int level;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Semantics(
      label:
          'Level $level, ${(progress * 100).round()} percent to level '
          '${level + 1}',
      excludeSemantics: true,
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
              height: 10,
              color: t.accentFill,
              trackColor: t.border,
            ),
          ),
          const SizedBox(width: Space.m),
          const Icon(Icons.star_rounded, size: 24, color: Brand.amber),
        ],
      ),
    );
  }
}

/// Monday to Sunday of this week: filled where the Daily Challenge was
/// played, ringed for today.
class _WeekDots extends StatelessWidget {
  const _WeekDots({required this.now, required this.played});
  final DateTime now;
  final Set<String> played;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (var i = 0; i < 7; i++)
          () {
            final day = DateTime(monday.year, monday.month, monday.day + i);
            final done = played.contains(dayKey(day));
            final isToday = day == today;
            return Semantics(
              label:
                  '${_letters[i]}${isToday ? ', today' : ''}'
                  '${done ? ', played' : ''}',
              excludeSemantics: true,
              child: Column(
                children: [
                  Text(_letters[i], style: context.type.labelSmall),
                  const SizedBox(height: Space.s),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? t.accentFill : Colors.transparent,
                      border: Border.all(
                        color: done || isToday ? t.accentFill : t.border,
                        width: 2,
                      ),
                    ),
                    child: done
                        ? const Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: Colors.white,
                          )
                        : null,
                  ),
                ],
              ),
            );
          }(),
      ],
    );
  }
}

class _DailyCard extends StatelessWidget {
  const _DailyCard({required this.played, required this.score});
  final bool played;
  final int? score;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final bg = t.isDark ? const Color(0xFF1756C0) : Brand.blue;
    return ClipRRect(
      borderRadius: BorderRadius.circular(Radii.xl + 4),
      child: ColoredBox(
        color: bg,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(
              height: 160,
              child: ExcludeSemantics(
                child: CustomPaint(painter: _ClimbPainter()),
              ),
            ),
            ColoredBox(
              color: const Color(0x47051E50),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.xxl,
                  Space.l,
                  Space.l,
                  Space.l,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            played ? '$score points' : 'Daily climb',
                            style: context.type.titleLarge!.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          Text(
                            played ? 'Done for today' : '5 min',
                            style: context.type.bodyMedium!.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: Space.m),
                    played
                        ? OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              minimumSize: const Size(64, 52),
                              shape: const StadiumBorder(),
                              side: const BorderSide(
                                color: Colors.white,
                                width: 1.5,
                              ),
                            ),
                            onPressed: () => ShellScope.maybeOf(
                              context,
                            )?.goTo(Tabs.rankings),
                            child: const Text('Ranks'),
                          )
                        : FilledButton(
                            key: const Key('startDaily'),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Brand.navy,
                              minimumSize: const Size(110, 52),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: () => openDaily(context),
                            child: const Text('Play'),
                          ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hills, a sun and a flag on the summit, drawn to fill the card's width.
class _ClimbPainter extends CustomPainter {
  const _ClimbPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final fill = Paint()..style = PaintingStyle.fill;

    canvas.drawCircle(
      Offset(w * 0.75, h * 0.32),
      h * 0.19,
      fill..color = Brand.amber,
    );
    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..lineTo(w * 0.27, h * 0.4)
        ..lineTo(w * 0.42, h * 0.74)
        ..lineTo(w * 0.56, h * 0.5)
        ..lineTo(w * 0.8, h)
        ..close(),
      fill..color = const Color(0xFF6FB4FF),
    );
    final peak = Offset(w * 0.6, h * 0.38);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.28, h)
        ..lineTo(peak.dx, peak.dy)
        ..lineTo(w, h)
        ..close(),
      fill..color = const Color(0xFF9AD0FF),
    );
    final white = Paint()..color = Colors.white;
    canvas.drawRect(
      Rect.fromLTWH(peak.dx - 1.5, peak.dy - h * 0.22, 3, h * 0.22),
      white,
    );
    canvas.drawPath(
      Path()
        ..moveTo(peak.dx + 1.5, peak.dy - h * 0.22)
        ..lineTo(peak.dx + h * 0.18, peak.dy - h * 0.16)
        ..lineTo(peak.dx + 1.5, peak.dy - h * 0.1)
        ..close(),
      white,
    );
    for (final (x, y, r) in [(0.15, 0.25, 4.0), (0.38, 0.15, 3.0)]) {
      canvas.drawCircle(Offset(w * x, h * y), r, white);
    }
  }

  @override
  bool shouldRepaint(_ClimbPainter oldDelegate) => false;
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.art,
    required this.color,
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final ArtKind art;
  final Color color;
  final String title;
  final String detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      onTap: onTap,
      color: t.tint(color, 1.2),
      borderColor: Colors.transparent,
      radius: Radii.xl - 4,
      padding: const EdgeInsets.all(Space.l),
      child: SizedBox(
        height: 128,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ArtTile(kind: art, color: color, size: 52, radius: 26),
            const Spacer(),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleMedium,
            ),
            Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _SmallCard extends StatelessWidget {
  const _SmallCard({
    required this.icon,
    required this.label,
    required this.onTap,
    this.solid = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final fg = solid ? Colors.white : t.text;
    return Panel(
      onTap: onTap,
      color: solid ? (t.isDark ? const Color(0xFF0E2A66) : Brand.navy) : null,
      borderColor: solid ? Colors.transparent : null,
      radius: Radii.xl - 4,
      padding: const EdgeInsets.symmetric(
        horizontal: Space.l,
        vertical: Space.xl,
      ),
      child: Row(
        children: [
          Icon(icon, size: 26, color: solid ? Brand.amber : t.accent),
          const SizedBox(width: Space.m),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.titleMedium!.copyWith(color: fg),
            ),
          ),
        ],
      ),
    );
  }
}
