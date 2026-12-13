import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/motion.dart';
import '../core/catalog.dart';
import '../core/models.dart';
import '../core/theme.dart';
import 'art.dart';
import 'ui.dart';

/// What every mini-game reports back when it ends.
class GameResult {
  const GameResult({
    required this.gameId,
    required this.title,
    required this.score,
    required this.summary,
    this.lessons = const [],
  });

  final String gameId;
  final String title;
  final int score;
  final String summary;

  /// Learning take-aways shown on the results screen.
  final List<String> lessons;
}

typedef GameFinished = void Function(GameResult result);

/// Called after each quiz answer, so it can count towards topic mastery.
/// [choice] is the option picked (-1 when time ran out, 0 for a typed
/// answer), [responseMs] how long the student took and [response] what they
/// typed, for a typed question.
typedef AnswerRecorded = void Function(
  Question question,
  bool correct,
  int choice,
  int responseMs,
  String? response,
);

/// Compact live score shown in game headers.
class ScoreChip extends StatelessWidget {
  const ScoreChip({
    super.key,
    required this.score,
    this.icon = Icons.bolt_rounded,
  });
  final int score;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(100),
        border: Border.all(color: t.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: t.warningInk),
          const SizedBox(width: 4),
          AnimatedSwitcher(
            duration: Motion.duration(context, Motion.standard),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Text(
              '$score',
              key: ValueKey(score),
              style: context.type.titleSmall,
            ),
          ),
        ],
      ),
    );
  }
}

/// A shrinking bar that counts down [duration] and calls [onExpired].
class CountdownBar extends StatefulWidget {
  const CountdownBar({
    super.key,
    required this.duration,
    required this.onExpired,
    this.running = true,
    this.showSeconds = false,
  });

  final Duration duration;
  final VoidCallback onExpired;
  final bool running;
  final bool showSeconds;

  @override
  State<CountdownBar> createState() => _CountdownBarState();
}

class _CountdownBarState extends State<CountdownBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.duration)
        ..addStatusListener((s) {
          if (s == AnimationStatus.completed) widget.onExpired();
        });

  @override
  void initState() {
    super.initState();
    if (widget.running) _c.forward();
  }

  @override
  void didUpdateWidget(CountdownBar old) {
    super.didUpdateWidget(old);
    if (widget.running && !_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    } else if (!widget.running) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final left = 1 - _c.value;
        final color = left > 0.5
            ? t.correct
            : left > 0.2
            ? t.warning
            : t.wrong;
        if (!widget.showSeconds) return _ExactBar(value: left, color: color);
        final secs = (widget.duration.inMilliseconds * left / 1000).ceil();
        return Row(
          children: [
            Expanded(
              child: _ExactBar(value: left, color: color),
            ),
            const SizedBox(width: Space.m),
            SizedBox(
              width: 34,
              child: Text(
                '${secs}s',
                textAlign: TextAlign.right,
                style: context.type.titleSmall!.copyWith(
                  color: left > 0.2 ? t.textMuted : t.wrongInk,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ExactBar extends StatelessWidget {
  const _ExactBar({required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: value,
        minHeight: 8,
        color: color,
        backgroundColor: context.arena.surfaceAlt,
      ),
    );
  }
}

/// XP before and after an activity, used to animate rewards and level-ups.
class XpReward {
  const XpReward({required this.before, required this.after});
  final int before;
  final int after;

  int get gained => after - before;
  int get levelBefore => PlayerProfile.levelFor(before);
  int get levelAfter => PlayerProfile.levelFor(after);
  bool get leveledUp => levelAfter > levelBefore;
}

class ResultStat {
  const ResultStat(this.label, this.value);
  final String label;
  final String value;
}

/// Full-screen summary shown after a game, quiz, duel or challenge.
class ResultsView extends StatelessWidget {
  const ResultsView({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.score,
    required this.art,
    required this.color,
    required this.primaryLabel,
    required this.onPrimary,
    this.scoreLabel = 'points',
    this.stats = const [],
    this.notes = const [],
    this.lessons = const [],
    this.badges = const [],
    this.reward,
    this.secondaryLabel,
    this.onSecondary,
    this.celebrate = true,
  });

  final String eyebrow;
  final String title;
  final int score;
  final String scoreLabel;
  final ArtKind art;
  final Color color;
  final List<ResultStat> stats;

  /// Extra one-line facts (e.g. rankings).
  final List<String> notes;
  final List<String> lessons;
  final List<String> badges;
  final XpReward? reward;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final bool celebrate;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final r = reward;
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.xxl,
                Space.page,
                Space.xxl,
              ),
              children: [
                ContentWidth(
                  child: Column(
                    children: [
                      SizedBox(
                        height: 150,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            if (celebrate) const CelebrationBurst(size: 220),
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                color: t.tint(color, 1.2),
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: ArenaArt(
                                kind: art,
                                color: color,
                                size: 76,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.l),
                      Text(
                        eyebrow.toUpperCase(),
                        style: context.type.labelMedium!.copyWith(
                          color: t.ink(color),
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: context.type.headlineSmall,
                      ),
                      const SizedBox(height: Space.l),
                      TweenAnimationBuilder<int>(
                        tween: IntTween(begin: 0, end: score),
                        duration: Motion.duration(context, Motion.fill),
                        curve: Curves.easeOutCubic,
                        builder: (context, v, _) => Text(
                          '$v',
                          style: context.type.displayLarge!.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Text(scoreLabel, style: context.type.bodySmall),
                      if (badges.isNotEmpty) ...[
                        const SizedBox(height: Space.m),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: Space.s,
                          runSpacing: Space.s,
                          children: [
                            for (final b in badges)
                              Tag(
                                b,
                                color: Brand.amber,
                                icon: Icons.star_rounded,
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                if (stats.isNotEmpty)
                  ContentWidth(
                    child: Padding(
                      padding: const EdgeInsets.only(top: Space.xxl),
                      child: _StatsStrip(stats: stats),
                    ),
                  ),
                if (r != null)
                  ContentWidth(
                    child: Padding(
                      padding: const EdgeInsets.only(top: Space.m),
                      child: _XpPanel(reward: r),
                    ),
                  ),
                for (final n in notes)
                  ContentWidth(
                    child: Padding(
                      padding: const EdgeInsets.only(top: Space.m),
                      child: Panel(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.l,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.leaderboard_rounded,
                              size: 20,
                              color: t.accent,
                            ),
                            const SizedBox(width: Space.m),
                            Expanded(
                              child: Text(n, style: context.type.bodyMedium),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (lessons.isNotEmpty)
                  ContentWidth(
                    child: Padding(
                      padding: const EdgeInsets.only(top: Space.m),
                      child: LessonsPanel(lessons: lessons),
                    ),
                  ),
              ],
            ),
          ),
          ContentWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.s,
                Space.page,
                Space.l,
              ),
              child: Row(
                children: [
                  if (secondaryLabel != null) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onSecondary,
                        child: Text(secondaryLabel!),
                      ),
                    ),
                    const SizedBox(width: Space.m),
                  ],
                  Expanded(
                    child: FilledButton(
                      onPressed: onPrimary,
                      child: Text(primaryLabel),
                    ),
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

class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.stats});
  final List<ResultStat> stats;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      padding: const EdgeInsets.symmetric(vertical: Space.l),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < stats.length; i++) ...[
              if (i > 0) VerticalDivider(color: t.border, width: 1),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s),
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          stats[i].value,
                          style: context.type.titleLarge,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        stats[i].label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: context.type.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _XpPanel extends StatelessWidget {
  const _XpPanel({required this.reward});
  final XpReward reward;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final r = reward;
    final into = r.after % PlayerProfile.xpPerLevel;
    return Panel(
      color: r.leveledUp ? t.tint(t.accent, 0.8) : null,
      borderColor: r.leveledUp ? t.accent.withValues(alpha: 0.5) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: t.tint(Brand.amber, 1.4),
                  borderRadius: BorderRadius.circular(Radii.sm),
                ),
                child: Icon(Icons.bolt_rounded, color: t.warningInk),
              ),
              const SizedBox(width: Space.m),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('+${r.gained} XP', style: context.type.titleMedium),
                    Text(
                      'Level ${r.levelAfter} · $into / ${PlayerProfile.xpPerLevel}',
                      style: context.type.bodySmall,
                    ),
                  ],
                ),
              ),
              if (r.leveledUp)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.4, end: 1),
                  duration: Motion.duration(context, Motion.gentle),
                  curve: Curves.elasticOut,
                  builder: (context, s, child) =>
                      Transform.scale(scale: s, child: child),
                  child: const Tag(
                    'LEVEL UP',
                    color: Brand.blue,
                    icon: Icons.arrow_upward_rounded,
                    solid: true,
                  ),
                ),
            ],
          ),
          const SizedBox(height: Space.m),
          _AnimatedLevelBar(
            from: r.leveledUp ? 0 : PlayerProfile.levelProgressFor(r.before),
            to: PlayerProfile.levelProgressFor(r.after),
          ),
          if (r.leveledUp) ...[
            const SizedBox(height: Space.m),
            Text(
              'You reached level ${r.levelAfter}. Keep the momentum going.',
              style: context.type.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

class _AnimatedLevelBar extends StatelessWidget {
  const _AnimatedLevelBar({required this.from, required this.to});
  final double from;
  final double to;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: from, end: to),
      duration: Motion.duration(context, Motion.fill),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: v,
          minHeight: 8,
          color: t.accent,
          backgroundColor: t.surfaceAlt,
        ),
      ),
    );
  }
}

/// "What to remember" learning take-aways.
class LessonsPanel extends StatelessWidget {
  const LessonsPanel({super.key, required this.lessons});
  final List<String> lessons;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_rounded, color: t.warningInk, size: 20),
              const SizedBox(width: Space.s),
              Expanded(
                child: Text(
                  'What to remember',
                  style: context.type.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.s),
          for (final l in lessons)
            Padding(
              padding: const EdgeInsets.only(top: Space.s),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 8, right: Space.m),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: t.warning,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(child: Text(l, style: context.type.bodyMedium)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// A one-shot burst of brand-coloured particles for celebrations.
class CelebrationBurst extends StatefulWidget {
  const CelebrationBurst({super.key, this.size = 200});
  final double size;

  @override
  State<CelebrationBurst> createState() => _CelebrationBurstState();
}

class _CelebrationBurstState extends State<CelebrationBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Pure decoration: left out when the phone asks for less motion.
    if (Motion.reduced(context)) return SizedBox.square(dimension: widget.size);
    return IgnorePointer(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _BurstPainter(Curves.easeOutCubic.transform(_c.value)),
          ),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t);
  final double t;

  static const _colors = [Brand.blue, Brand.coral, Brand.amber, Brand.teal];

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    final maxR = size.width / 2;
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a = i * math.pi * 2 / n + (i.isEven ? 0.1 : -0.1);
      final dist = maxR * (0.45 + 0.55 * t) * (i % 3 == 0 ? 0.85 : 1);
      final p = c + Offset(math.cos(a), math.sin(a)) * dist;
      final paint = Paint()
        ..color = _colors[i % 4].withValues(alpha: (1 - t).clamp(0, 1));
      if (i.isEven) {
        canvas.drawCircle(p, 4 * (1 - t * 0.5), paint);
      } else {
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(a + t * 3);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: 10, height: 4),
            const Radius.circular(2),
          ),
          paint,
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// Shared intro layout for games and quizzes: illustration, title, rules
/// and a start button.
class ActivityIntro extends StatelessWidget {
  const ActivityIntro({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
    required this.art,
    required this.color,
    required this.facts,
    required this.startLabel,
    required this.onStart,
    this.rules = const [],
    this.footer,
    this.startKey,
  });

  final String eyebrow;
  final String title;
  final String description;
  final ArtKind art;
  final Color color;

  /// Short (icon, text) facts such as duration and personal best.
  final List<(IconData, String)> facts;
  final List<String> rules;
  final String startLabel;
  final VoidCallback onStart;
  final Widget? footer;
  final Key? startKey;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.s,
                Space.page,
                Space.xxl,
              ),
              children: [
                ContentWidth(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 180,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: t.tint(color, 1.1),
                          borderRadius: BorderRadius.circular(Radii.xl),
                        ),
                        child: Stack(
                          children: [
                            Positioned(
                              right: -30,
                              top: -30,
                              child: Container(
                                width: 140,
                                height: 140,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: color.withValues(alpha: 0.10),
                                ),
                              ),
                            ),
                            Center(
                              child: ArenaArt(
                                kind: art,
                                color: color,
                                size: 120,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.xxl),
                      Text(
                        eyebrow.toUpperCase(),
                        style: context.type.labelMedium!.copyWith(
                          color: t.ink(color),
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(title, style: context.type.headlineMedium),
                      const SizedBox(height: Space.s),
                      Text(
                        description,
                        style: context.type.bodyLarge!.copyWith(
                          color: t.textMuted,
                        ),
                      ),
                      const SizedBox(height: Space.l),
                      Wrap(
                        spacing: Space.s,
                        runSpacing: Space.s,
                        children: [
                          for (final (icon, label) in facts)
                            Tag(label, color: color, icon: icon),
                        ],
                      ),
                      if (rules.isNotEmpty) ...[
                        const SizedBox(height: Space.xxl),
                        Text('How it works', style: context.type.titleMedium),
                        const SizedBox(height: Space.m),
                        for (final (i, rule) in rules.indexed)
                          Padding(
                            padding: const EdgeInsets.only(bottom: Space.m),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: t.tint(color, 1.3),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${i + 1}',
                                    style: context.type.labelSmall!.copyWith(
                                      color: t.ink(color),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: Space.m),
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      rule,
                                      style: context.type.bodyMedium,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                      if (footer != null) ...[
                        const SizedBox(height: Space.m),
                        footer!,
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          ContentWidth(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.page,
                Space.s,
                Space.page,
                Space.l,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  key: startKey,
                  onPressed: onStart,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: Text(startLabel),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Segmented progress: one segment per question, coloured by outcome.
class QuestionProgress extends StatelessWidget {
  const QuestionProgress({
    super.key,
    required this.total,
    required this.current,
    this.outcomes = const [],
  });

  final int total;
  final int current;

  /// Result of each answered question so far.
  final List<bool> outcomes;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Semantics(
      label: 'Question ${current + 1} of $total',
      child: Row(
        children: [
          for (var i = 0; i < total; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: AnimatedContainer(
                duration: Motion.duration(context, Motion.standard),
                height: 6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  color: i < outcomes.length
                      ? (outcomes[i] ? t.correct : t.wrong)
                      : i == current
                      ? t.accent
                      : t.surfaceAlt,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
