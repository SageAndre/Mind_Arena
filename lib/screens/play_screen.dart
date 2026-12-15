import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../services/app_state.dart';
import '../services/backend.dart';
import '../services/ranked_overview.dart';
import '../widgets/art.dart';
import '../widgets/scenes.dart';
import '../widgets/shell_scope.dart';
import '../widgets/ui.dart';
import 'launch.dart';

/// Play, the competitive lobby: status, the ranked Arena, today's Daily
/// Challenge, then practice duels, ladders and games. Until a ranked ladder
/// is open to the student, the Daily Challenge leads instead.
class PlayScreen extends StatefulWidget {
  const PlayScreen({super.key});

  @override
  State<PlayScreen> createState() => _PlayScreenState();
}

class _PlayScreenState extends State<PlayScreen> {
  String? _rankedFor;
  String? _placesFor;
  int? _dailyPlace;
  int? _weeklyPlace;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    final p = app.profile;
    // Ladders depend on the level and subjects, places on points and board.
    final ranked = '${p.level?.name}|${p.subjects}';
    if (ranked != _rankedFor) {
      _rankedFor = ranked;
      app.refreshRanked();
    }
    final places =
        '${app.today}|${p.xp}|${app.todayScore}|${p.school}|${p.region}';
    if (places != _placesFor) {
      _placesFor = places;
      _loadPlaces(app, places);
    }
  }

  Future<void> _loadPlaces(AppState app, String key) async {
    final scope = app.profile.hasSchool
        ? LeaderboardScope.school
        : LeaderboardScope.region;
    Future<int?> place(LeaderboardPeriod period) async {
      try {
        return (await app.leaderboard(scope: scope, period: period)).myRank;
      } catch (e) {
        debugPrint('No ${period.name} place: $e'); // Offline: show none.
        return null;
      }
    }

    final (daily, weekly) = await (
      app.playedDailyToday
          ? place(LeaderboardPeriod.today)
          : Future<int?>.value(),
      place(LeaderboardPeriod.week),
    ).wait;
    if (!mounted || key != _placesFor) return;
    setState(() {
      _dailyPlace = daily;
      _weeklyPlace = weekly;
    });
  }

  Future<void> _refresh() async {
    final app = AppScope.read(context);
    await (app.refreshRanked(), _loadPlaces(app, _placesFor!)).wait;
  }

  Future<void> _playRanked(RankedLadder l) async {
    await openRanked(context, l);
    if (mounted) await AppScope.read(context).refreshRanked();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final mine = practiceSubjectsFor(p.subjects);
    final ranked = app.ranked;
    final open = ranked?.isOpen(mine) ?? false;
    final where = p.hasSchool ? 'at school' : 'in region';
    final daily = _Daily(
      score: app.todayScore,
      place: _dailyPlace == null ? null : 'Today: #$_dailyPlace $where',
      hero: !open,
    );
    final casual = _WeeklyAndPractice(
      place: _weeklyPlace,
      board: p.hasSchool ? 'school' : 'region',
    );

    return TabPage(
      onRefresh: _refresh,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Hi, ${p.name.split(' ').first}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.headlineMedium,
              ),
            ),
            const SizedBox(width: Space.m),
            _StreakPill(days: app.currentStreak),
          ],
        ),
        const SizedBox(height: Space.m),
        _StatusLine(
          level: p.xpLevel,
          progress: p.levelProgress,
          // Nothing is claimed about the rating until it has loaded.
          rating: ranked == null
              ? '–'
              : switch (ranked.overall?.rating) {
                  final r? => formatNumber(r),
                  null => 'Unranked',
                },
        ),
        const SizedBox(height: Space.m),
        _WeekStrip(now: app.now, played: p.dailyScores.keys.toSet()),
        const SizedBox(height: Space.xl),
        if (open) ...[
          _ArenaHero(ranked: ranked!, mine: mine, onPlay: _playRanked),
          const SectionHeader('Today', top: Space.xxl),
          daily,
          const SizedBox(height: Space.m),
          casual,
        ] else ...[
          daily,
          const SectionHeader('Arena', top: Space.xxl),
          _ArenaSoon(
            loading: ranked == null,
            onRetry: app.rankedFailed ? app.refreshRanked : null,
          ),
          const SizedBox(height: Space.m),
          casual,
        ],
        if (mine.isNotEmpty) ...[
          const SectionHeader(
            'Your ladders',
            trailing: SectionNote('Specialist'),
            top: Space.xxl,
          ),
          _Ladders(ranked: ranked, mine: mine, onPlay: _playRanked),
        ],
        const SectionHeader(
          'Games',
          trailing: SectionNote('Best'),
          top: Space.xxl,
        ),
        for (final (i, g) in practiceGames.indexed) ...[
          if (i > 0) const SizedBox(height: Space.m),
          _GameRow(game: g, best: p.bestScores[g.id]),
        ],
      ],
    );
  }
}

class _StreakPill extends StatelessWidget {
  const _StreakPill({required this.days});
  final int days;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$days day streak',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: 8),
        decoration: BoxDecoration(
          color: context.arena.surface,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.local_fire_department_rounded,
              color: Color(0xFFF59E0B),
              size: 22,
            ),
            const SizedBox(width: 6),
            Text('$days', style: context.type.titleMedium),
          ],
        ),
      ),
    );
  }
}

/// Level, progress to the next one, and the Overall rating.
class _StatusLine extends StatelessWidget {
  const _StatusLine({
    required this.level,
    required this.progress,
    required this.rating,
  });

  final int level;
  final double progress;
  final String rating;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Pressable(
      onTap: () => ShellScope.maybeOf(context)?.goTo(Tabs.profile),
      semanticLabel:
          'Level $level, ${(progress * 100).round()}% of the way to the '
          'next level. Overall rating: $rating. Open profile',
      child: ExcludeSemantics(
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
                color: t.accentFill,
                trackColor: t.surfaceAlt,
              ),
            ),
            const SizedBox(width: Space.m),
            const Icon(
              Icons.emoji_events_rounded,
              color: Brand.amber,
              size: 24,
            ),
            const SizedBox(width: Space.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(rating, style: context.type.titleMedium),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// This week, Monday to Sunday: a tick for each day the Daily Challenge was
/// played (the days that count towards the streak), a ring around today.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({required this.now, required this.played});

  final DateTime now;
  final Set<String> played;

  static const _names = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  @override
  Widget build(BuildContext context) {
    final today = DateTime(now.year, now.month, now.day);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (i, name) in _names.indexed)
          _day(
            context,
            name,
            DateTime(now.year, now.month, now.day - today.weekday + 1 + i),
            today,
          ),
      ],
    );
  }

  Widget _day(BuildContext context, String name, DateTime day, DateTime today) {
    final t = context.arena;
    final done = played.contains(dayKey(day));
    final isToday = day == today;
    return Semantics(
      label:
          '$name${isToday ? ', today' : ''}: '
          '${done ? 'played' : 'not played'}',
      excludeSemantics: true,
      child: Column(
        children: [
          Text(
            name[0],
            style: context.type.labelMedium!.copyWith(
              color: t.textMuted,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: Space.xs),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: done ? t.accentFill : null,
              border: done
                  ? null
                  : Border.all(
                      color: isToday ? t.accent : t.border,
                      width: isToday ? 1.8 : 1.4,
                    ),
            ),
            child: done
                ? const Icon(Icons.check_rounded, color: Colors.white, size: 18)
                : null,
          ),
        ],
      ),
    );
  }
}

/// The ranked duel card: All-rounder or one subject, its rating, and Find
/// match.
class _ArenaHero extends StatefulWidget {
  const _ArenaHero({
    required this.ranked,
    required this.mine,
    required this.onPlay,
  });

  final RankedOverview ranked;
  final List<Subject> mine;
  final ValueChanged<RankedLadder> onPlay;

  @override
  State<_ArenaHero> createState() => _ArenaHeroState();
}

class _ArenaHeroState extends State<_ArenaHero> {
  /// Opens on All-rounder, unless only subject ladders can be played.
  late bool _specialist = !(widget.ranked.overall?.playable ?? false);
  Subject? _subject;

  @override
  Widget build(BuildContext context) {
    final subjects = widget.ranked.playable(widget.mine);
    final ladder = _specialist
        ? subjects.where((l) => l.subject == _subject).firstOrNull ??
              subjects.firstOrNull
        : widget.ranked.overall;
    final playable = ladder != null && ladder.playable;
    final name = ladder?.subject?.shortLabel;
    return HeroCard(
      scene: Stack(
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 44),
            child: DuelScene(height: 144),
          ),
          Positioned(
            left: Space.l,
            top: Space.m,
            child: _HeroToggle(
              specialist: _specialist,
              onChanged: (v) => setState(() => _specialist = v),
            ),
          ),
        ],
      ),
      title: 'Ranked duel',
      subtitle: !playable
          ? 'Opens soon'
          : ladder.rating == null
          ? name == null
                ? 'Play to earn your rating'
                : '$name: play to earn your rating'
          : '${name ?? 'Overall'} rating ${formatNumber(ladder.rating!)}',
      action: playable
          ? HeroButton(
              key: const Key('findRanked'),
              label: 'Find match',
              onPressed: () => widget.onPlay(ladder),
            )
          : const SizedBox.shrink(),
      footer: _specialist && subjects.length > 1
          ? Wrap(
              spacing: Space.s,
              runSpacing: Space.s,
              children: [
                for (final l in subjects)
                  _HeroPill(
                    label: l.subject!.shortLabel,
                    selected: l == ladder,
                    onTap: () => setState(() => _subject = l.subject),
                  ),
              ],
            )
          : null,
    );
  }
}

class _HeroToggle extends StatelessWidget {
  const _HeroToggle({required this.specialist, required this.onChanged});
  final bool specialist;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.arena.heroBand,
      borderRadius: BorderRadius.circular(100),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final v in [false, true])
          _HeroPill(
            label: v ? 'Specialist' : 'All-rounder',
            selected: v == specialist,
            onTap: () => onChanged(v),
          ),
      ],
    ),
  );
}

/// A choice on the hero card: white when selected.
class _HeroPill extends StatelessWidget {
  const _HeroPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.symmetric(horizontal: Space.l, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? Colors.white : null,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            label,
            style: context.type.titleSmall!.copyWith(
              color: selected ? Brand.navy : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Where the Arena card goes while no ranked ladder is open.
class _ArenaSoon extends StatelessWidget {
  const _ArenaSoon({required this.loading, this.onRetry});

  /// The ladders have not loaded, so nothing is said about them opening.
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final strong = context.type.bodyMedium!.copyWith(
      color: t.text,
      fontWeight: FontWeight.w700,
    );
    return Panel(
      key: const Key('arenaSoon'),
      color: t.tileBlue,
      onTap: onRetry,
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: t.hero,
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: const DuelMark(size: 30),
          ),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Ranked duels', style: context.type.titleMedium),
                Text(
                  onRetry != null
                      ? 'Needs a connection. Tap to try again.'
                      : loading
                      ? 'Loading…'
                      : 'Opens soon',
                  style: context.type.bodyMedium!.copyWith(color: t.textMuted),
                ),
                const SizedBox(height: Space.xs),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: 'All-rounder', style: strong),
                      const TextSpan(text: ' for an overall rating, '),
                      TextSpan(text: 'Specialist', style: strong),
                      const TextSpan(text: ' for each subject'),
                    ],
                  ),
                  style: context.type.bodyMedium!.copyWith(color: t.textMuted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's Daily Challenge: the hero card while it leads the page, a short
/// outlined card under the Arena otherwise.
class _Daily extends StatelessWidget {
  const _Daily({required this.score, required this.place, required this.hero});

  /// Null until today's challenge is played.
  final int? score;

  /// "Today: #4 at school", when played and ranked.
  final String? place;
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final played = score != null;
    final points = played ? '${formatNumber(score!)} points' : null;
    void onPressed() => played
        ? ShellScope.maybeOf(context)?.openRanks(RanksView.daily)
        : openDaily(context);
    final key = played ? null : const Key('startDaily');
    final label = played ? 'Ranks' : 'Play';
    if (hero) {
      return HeroCard(
        scene: const ClimbScene(),
        title: 'Daily challenge',
        subtitle: played
            ? [points!, ?place].join(' · ')
            : '3 rounds · same for everyone',
        action: HeroButton(key: key, label: label, onPressed: onPressed),
      );
    }
    return Panel(
      color: t.tileBlue,
      borderColor: t.accentFill,
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: t.hero,
              borderRadius: BorderRadius.circular(Radii.md),
            ),
            child: const ClimbScene(height: 52),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Daily challenge', style: context.type.titleMedium),
                Text(
                  points ?? '3 rounds, new each day',
                  style: context.type.bodySmall,
                ),
                if (place != null)
                  Text(
                    place!,
                    style: context.type.titleSmall!.copyWith(color: t.accent),
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          FilledButton(
            key: key,
            style: FilledButton.styleFrom(
              minimumSize: const Size(72, 48),
              padding: const EdgeInsets.symmetric(horizontal: Space.l),
            ),
            onPressed: onPressed,
            child: Text(label),
          ),
        ],
      ),
    );
  }
}

/// The place on the weekly points board, beside a practice duel.
class _WeeklyAndPractice extends StatelessWidget {
  const _WeeklyAndPractice({required this.place, required this.board});

  final int? place;

  /// "school" or "region".
  final String board;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _SmallTile(
              key: const Key('weeklyTile'),
              onTap: () =>
                  ShellScope.maybeOf(context)?.openRanks(RanksView.weekly),
              semanticLabel: place == null
                  ? 'Weekly points: no place yet. Open weekly ranks'
                  : 'Number $place, $board, weekly points. Open weekly ranks',
              color: t.surface,
              mark: const RankMark(height: 32),
              title: Text(
                place == null ? 'Weekly\npoints' : '#$place',
                style: place == null
                    ? context.type.titleMedium
                    : context.type.headlineSmall,
              ),
              subtitle: Text(
                place == null
                    ? 'Play to get a place'
                    : '$board · weekly points',
                style: context.type.bodySmall,
              ),
            ),
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: _SmallTile(
              key: const Key('findMatch'),
              onTap: () => openDuel(context),
              semanticLabel: 'Practice duel, practice rival',
              color: t.deep,
              mark: const DuelMark(size: 26),
              title: Text(
                'Practice\nduel',
                style: context.type.titleMedium!.copyWith(color: Colors.white),
              ),
              subtitle: Text(
                'Practice rival',
                style: context.type.bodySmall!.copyWith(
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SmallTile extends StatelessWidget {
  const _SmallTile({
    super.key,
    required this.color,
    required this.mark,
    required this.title,
    required this.subtitle,
    required this.semanticLabel,
    required this.onTap,
  });

  final Color color;
  final Widget mark;
  final Widget title;
  final Widget subtitle;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: semanticLabel,
    child: ExcludeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 92),
        padding: const EdgeInsets.all(Space.m),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(Radii.xl),
        ),
        child: Row(
          children: [
            mark,
            const SizedBox(width: Space.s),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Shrinks rather than splitting a word on narrow phones.
                  FittedBox(fit: BoxFit.scaleDown, child: title),
                  subtitle,
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The student's Specialist ladders, scrolled sideways.
class _Ladders extends StatelessWidget {
  const _Ladders({
    required this.ranked,
    required this.mine,
    required this.onPlay,
  });

  final RankedOverview? ranked;
  final List<Subject> mine;
  final ValueChanged<RankedLadder> onPlay;

  String _status(RankedLadder? l) {
    if (ranked == null) return '–';
    if (l == null || (l.eligible && !l.open)) return 'Opens soon';
    if (!l.eligible) return '${l.population} only';
    return l.rating == null ? 'Unrated' : formatNumber(l.rating!);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, s) in mine.indexed) ...[
              if (i > 0) const SizedBox(width: Space.m),
              SizedBox(width: 148, child: _card(context, t, i, s)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context, ArenaTokens t, int i, Subject s) {
    final l = ranked?.specialist(s);
    final playable = l?.playable ?? false;
    final status = _status(l);
    return NextTile(
      key: ValueKey('ladder-${s.name}'),
      index: i,
      art: s.art,
      color: s.color,
      title: s.shortLabel,
      subtitle: null,
      compact: true,
      semanticLabel: '${s.label} ladder, $status',
      onTap: playable ? () => onPlay(l!) : null,
      footer: Text(
        status,
        style: context.type.titleSmall!.copyWith(
          color: playable ? t.text : t.textMuted,
        ),
      ),
    );
  }
}

class _GameRow extends StatelessWidget {
  const _GameRow({required this.game, required this.best});
  final GameInfo game;
  final int? best;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final score = best == null ? '–' : formatNumber(best!);
    return Pressable(
      key: ValueKey('game-${game.id}'),
      onTap: () => openGame(context, game),
      semanticLabel:
          '${game.title}, ${best == null ? 'not played yet' : 'best $score'}',
      child: ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.l,
            vertical: Space.m,
          ),
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(Radii.lg),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.tileBlue,
                  shape: BoxShape.circle,
                ),
                child: ArenaArt(kind: game.art, color: game.color, size: 28),
              ),
              const SizedBox(width: Space.l),
              Expanded(
                child: Text(game.title, style: context.type.titleMedium),
              ),
              Text(
                score,
                style: context.type.titleSmall!.copyWith(color: t.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
