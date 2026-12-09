import 'package:material_ui/material_ui.dart';

import '../core/models.dart';
import '../core/theme.dart';
import '../services/app_state.dart';
import '../widgets/ui.dart';
import 'launch.dart';

class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  LeaderboardScope _scope = LeaderboardScope.school;
  LeaderboardPeriod _period = LeaderboardPeriod.today;
  Future<List<LeaderboardEntry>>? _future;
  Future<List<LeaderboardEntry>>? _lastWeek;
  String? _loadedFor;

  void _load(AppState app) {
    if (!app.profile.hasSchool && _scope == LeaderboardScope.school) {
      _scope = LeaderboardScope.region; // Independent: no school board.
    }
    _future = app.leaderboard(scope: _scope, period: _period);
    _lastWeek = _period == LeaderboardPeriod.week
        ? app
              .leaderboard(scope: _scope, period: LeaderboardPeriod.lastWeek)
              // A missing strip is fine; the main board reports errors.
              .catchError((Object _) => <LeaderboardEntry>[])
        : null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final app = AppScope.of(context);
    // Reload when the player's score or profile changes.
    final key =
        '${app.todayScore}|${app.profile.xp}|${app.profile.school}|'
        '${app.profile.region}';
    if (key != _loadedFor) {
      _loadedFor = key;
      _load(app);
    }
  }

  void _change({LeaderboardScope? scope, LeaderboardPeriod? period}) {
    setState(() {
      _scope = scope ?? _scope;
      _period = period ?? _period;
      _load(AppScope.read(context));
    });
  }

  Future<void> _refresh() async {
    _change();
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final scopeName = switch (_scope) {
      LeaderboardScope.school => p.hasSchool ? p.school : 'School',
      LeaderboardScope.region => p.region,
      LeaderboardScope.nation => p.nation,
    };
    return FutureBuilder<List<LeaderboardEntry>>(
      future: _future,
      builder: (context, snap) {
        final loading = snap.connectionState != ConnectionState.done;
        return TabPage(
          onRefresh: _refresh,
          children: [
            PageHeader(
              eyebrow: 'Rankings',
              title: scopeName,
              subtitle: _period == LeaderboardPeriod.today
                  ? 'Today\'s Daily Challenge scores'
                  : 'Points this week · resets Friday',
            ),
            SegmentedTabs<LeaderboardScope>(
              values: [
                for (final s in LeaderboardScope.values)
                  if (s != LeaderboardScope.school || p.hasSchool) s,
              ],
              labelOf: (s) => s.label,
              selected: _scope,
              onChanged: (s) => _change(scope: s),
            ),
            const SizedBox(height: Space.m),
            Row(
              children: [
                SizedBox(
                  width: 220,
                  child: SegmentedTabs<LeaderboardPeriod>(
                    compact: true,
                    values: LeaderboardPeriod.tabs,
                    labelOf: (s) => s.label,
                    selected: _period,
                    onChanged: (s) => _change(period: s),
                  ),
                ),
              ],
            ),
            if (app.backend.simulatedRankings) ...[
              const SizedBox(height: Space.m),
              const SimulatedNotice(
                'Preview mode: other players on these boards are simulated '
                'on this device until online rankings are connected.',
              ),
            ],
            const SizedBox(height: Space.xl),
            if (loading)
              const LoadingState(label: 'Loading rankings…')
            else if (snap.hasError)
              ErrorState(
                message:
                    'We couldn\'t load the rankings. Check your '
                    'connection and try again.',
                onRetry: _change,
              )
            else ...[
              ..._board(context, snap.data!),
              if (_lastWeek != null)
                _LastWeekTop(
                  future: _lastWeek!,
                  showSchool: _scope != LeaderboardScope.school,
                ),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _board(BuildContext context, List<LeaderboardEntry> entries) {
    final myIndex = entries.indexWhere((e) => e.isMe);
    final showSchool = _scope != LeaderboardScope.school;
    final showRegion = _scope == LeaderboardScope.nation;
    if (entries.isEmpty) {
      return [
        EmptyState(
          icon: Icons.leaderboard_outlined,
          title: 'No scores yet',
          message: 'Be the first on this board.',
          action: FilledButton(
            onPressed: () => openDaily(context),
            child: const Text('Play today\'s challenge'),
          ),
        ),
      ];
    }
    final podium = entries.take(3).toList();
    final rest = entries.skip(3).toList();
    return [
      _YourPosition(
        entries: entries,
        myIndex: myIndex,
        isToday: _period == LeaderboardPeriod.today,
      ),
      const SizedBox(height: Space.xl),
      if (podium.length == 3)
        _Podium(entries: podium)
      else
        for (final (i, e) in podium.indexed)
          _RankRow(
            rank: entries.rankAt(i),
            entry: e,
            showSchool: showSchool,
            showRegion: showRegion,
          ),
      if (rest.isNotEmpty) ...[
        const SizedBox(height: Space.l),
        Panel(
          padding: const EdgeInsets.symmetric(vertical: Space.xs),
          child: Column(
            children: [
              for (final (i, e) in rest.indexed)
                _RankRow(
                  rank: entries.rankAt(i + 3),
                  entry: e,
                  showSchool: showSchool,
                  showRegion: showRegion,
                ),
            ],
          ),
        ),
      ],
    ];
  }
}

class _YourPosition extends StatelessWidget {
  const _YourPosition({
    required this.entries,
    required this.myIndex,
    required this.isToday,
  });

  final List<LeaderboardEntry> entries;
  final int myIndex;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    if (myIndex < 0) {
      return Panel(
        color: t.tint(t.accent, 0.6),
        borderColor: t.accent.withValues(alpha: 0.3),
        child: Row(
          children: [
            Icon(Icons.flag_rounded, color: t.accent),
            const SizedBox(width: Space.m),
            Expanded(
              child: Text(
                isToday
                    ? 'Play today\'s Daily Challenge to get on the board.'
                    : 'Play the Daily Challenge or practise to earn '
                          'points this week.',
                style: context.type.bodyMedium,
              ),
            ),
            if (isToday)
              TextButton(
                onPressed: () => openDaily(context),
                child: const Text('Play'),
              ),
          ],
        ),
      );
    }
    final me = entries[myIndex];
    final rank = entries.rankAt(myIndex);
    // The server always returns the player just ahead of us, so the entry
    // above ours is the one to catch even when the list skips ranks.
    final ahead = myIndex > 0 ? entries[myIndex - 1] : null;
    final aheadRank = myIndex > 0 ? entries.rankAt(myIndex - 1) : null;
    final gap = ahead == null ? null : ahead.score - me.score;
    return Panel(
      color: t.accentFill,
      borderColor: Colors.transparent,
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'YOUR RANK',
                style: context.type.labelSmall!.copyWith(
                  color: Colors.white.withValues(alpha: 0.75),
                  letterSpacing: 1,
                ),
              ),
              Text(
                '#$rank',
                style: context.type.displaySmall!.copyWith(color: Colors.white),
              ),
            ],
          ),
          const SizedBox(width: Space.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${me.score} points · of ${entries.boardSize}',
                  style: context.type.titleMedium!.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  gap == null
                      ? 'You\'re top of this board.'
                      : gap == 0
                      ? 'Tied with #$aheadRank.'
                      : '$gap points behind #$aheadRank',
                  style: context.type.bodySmall!.copyWith(
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            gap == null
                ? Icons.emoji_events_rounded
                : Icons.trending_up_rounded,
            color: Brand.amber,
            size: 28,
          ),
        ],
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.entries});
  final List<LeaderboardEntry> entries;

  static const _medals = [
    Color(0xFFF5B942),
    Color(0xFFB8BDD0),
    Color(0xFFD9925B),
  ];

  @override
  Widget build(BuildContext context) {
    // Display order: 2nd, 1st, 3rd.
    const order = [1, 0, 2];
    const heights = [86.0, 112.0, 68.0];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (slot, i) in order.indexed)
          Expanded(
            child: _PodiumColumn(
              rank: entries.rankAt(i),
              entry: entries[i],
              medal: _medals[i],
              height: heights[slot],
            ),
          ),
      ],
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  const _PodiumColumn({
    required this.rank,
    required this.entry,
    required this.medal,
    required this.height,
  });

  final int rank;
  final LeaderboardEntry entry;
  final Color medal;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final first = rank == 1;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        children: [
          if (first)
            const Icon(
              Icons.emoji_events_rounded,
              color: Brand.amber,
              size: 26,
            ),
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.bottomCenter,
            children: [
              InitialsAvatar(
                name: entry.name,
                size: first ? 68 : 56,
                ring: true,
                color: entry.isMe ? t.accent : medal,
              ),
              Positioned(
                bottom: -8,
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: medal,
                    shape: BoxShape.circle,
                    border: Border.all(color: t.background, width: 2),
                  ),
                  child: Text(
                    '$rank',
                    style: context.type.labelSmall!.copyWith(
                      color: const Color(0xFF20243A),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.m),
          Text(
            entry.isMe ? 'You' : entry.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.type.titleSmall,
          ),
          Text(
            '${entry.score}',
            style: context.type.labelSmall!.copyWith(color: t.text),
          ),
          const SizedBox(height: Space.s),
          Container(
            height: height,
            decoration: BoxDecoration(
              color: entry.isMe ? t.tint(t.accent, 1.6) : t.tint(medal, 1.4),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(Radii.md),
              ),
            ),
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: Space.s),
            child: Text(
              '$rank',
              style: context.type.headlineSmall!.copyWith(
                color: t.ink(entry.isMe ? t.accent : medal),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({
    required this.rank,
    required this.entry,
    this.showRegion = false,
    this.showSchool = true,
  });

  final int rank;
  final LeaderboardEntry entry;
  final bool showRegion;
  final bool showSchool;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final sub = [
      if (showSchool) entry.school.isEmpty ? 'Independent' : entry.school,
      if (showRegion) entry.region,
    ].join(' · ');
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: 2),
      padding: const EdgeInsets.symmetric(horizontal: Space.m, vertical: 10),
      decoration: entry.isMe
          ? BoxDecoration(
              color: t.tint(t.accent, 0.9),
              borderRadius: BorderRadius.circular(Radii.md),
              border: Border.all(color: t.accent.withValues(alpha: 0.6)),
            )
          : null,
      child: Row(
        children: [
          SizedBox(
            width: 36,
            child: Text(
              '$rank',
              style: context.type.titleSmall!.copyWith(
                color: entry.isMe ? t.accent : t.textMuted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          InitialsAvatar(
            name: entry.name,
            size: 38,
            color: entry.isMe ? t.accent : null,
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.isMe ? '${entry.name} (you)' : entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleSmall,
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.labelSmall,
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          Text(
            '${entry.score}',
            style: context.type.titleSmall!.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

/// Last week's top 3, so a Friday reset doesn't erase who won.
class _LastWeekTop extends StatelessWidget {
  const _LastWeekTop({required this.future, required this.showSchool});

  final Future<List<LeaderboardEntry>> future;
  final bool showSchool;

  static const _medals = [
    Color(0xFFF5B942),
    Color(0xFFB8BDD0),
    Color(0xFFD9925B),
  ];

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<LeaderboardEntry>>(
      future: future,
      builder: (context, snap) {
        final top = [
          for (final (i, e) in (snap.data ?? const []).indexed)
            if (snap.data!.rankAt(i) <= 3) (snap.data!.rankAt(i), e),
        ];
        if (top.isEmpty) return const SizedBox.shrink();
        final t = context.arena;
        return Padding(
          padding: const EdgeInsets.only(top: Space.xl),
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LAST WEEK\'S TOP 3',
                  style: context.type.labelSmall!.copyWith(
                    color: t.textMuted,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: Space.s),
                for (final (rank, e) in top)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: _medals[(rank - 1).clamp(0, 2)],
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$rank',
                            style: context.type.labelMedium!.copyWith(
                              color: const Color(0xFF20243A),
                            ),
                          ),
                        ),
                        const SizedBox(width: Space.m),
                        Expanded(
                          child: Text(
                            [
                              e.isMe ? '${e.name} (you)' : e.name,
                              if (showSchool)
                                e.school.isEmpty ? 'Independent' : e.school,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.bodyMedium,
                          ),
                        ),
                        Text('${e.score}', style: context.type.titleSmall),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
