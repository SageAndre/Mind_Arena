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
              title: 'Ranks',
              trailing: _PeriodPicker(
                selected: _period,
                onChanged: (v) => _change(period: v),
              ),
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
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.place_rounded,
                  size: 16,
                  color: context.arena.textMuted,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    scopeName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodySmall,
                  ),
                ),
              ],
            ),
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
              const SizedBox(height: Space.l),
              Text(
                _period == LeaderboardPeriod.today
                    ? 'Today\'s Daily Challenge scores'
                    : 'Resets Friday',
                textAlign: TextAlign.center,
                style: context.type.bodySmall,
              ),
              if (app.backend.simulatedRankings) ...[
                const SizedBox(height: Space.l),
                const SimulatedNotice(
                  'Preview mode: other players on these boards are simulated '
                  'on this device until online rankings are connected.',
                ),
              ],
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
          icon: Icons.leaderboard_rounded,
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
      if (myIndex < 0) ...[
        _JoinPrompt(isToday: _period == LeaderboardPeriod.today),
        const SizedBox(height: Space.xl),
      ] else ...[
        _YourRank(entries: entries, myIndex: myIndex),
        const SizedBox(height: Space.xl),
      ],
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
      for (final (i, e) in rest.indexed)
        _RankRow(
          rank: entries.rankAt(i + 3),
          entry: e,
          showSchool: showSchool,
          showRegion: showRegion,
        ),
    ];
  }
}

/// Shown when the player is not on the board yet.
class _JoinPrompt extends StatelessWidget {
  const _JoinPrompt({required this.isToday});
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Panel(
      color: t.tileBlue,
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
}

/// The player's rank, board size and the gap to the player just ahead.
class _YourRank extends StatelessWidget {
  const _YourRank({required this.entries, required this.myIndex});
  final List<LeaderboardEntry> entries;
  final int myIndex;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final me = entries[myIndex];
    final rank = entries.rankAt(myIndex);
    // The server always returns the player just ahead of us, so the entry
    // above ours is the one to catch even when the list skips ranks.
    final ahead = myIndex > 0 ? entries[myIndex - 1] : null;
    final aheadRank = myIndex > 0 ? entries.rankAt(myIndex - 1) : null;
    final gap = ahead == null ? null : ahead.score - me.score;
    return Panel(
      color: t.deep,
      padding: const EdgeInsets.all(Space.xl),
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'YOUR RANK',
                style: context.type.labelSmall!.copyWith(
                  color: Colors.white.withValues(alpha: 0.8),
                  letterSpacing: 1.2,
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
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
          ),
          Icon(
            gap == null
                ? Icons.emoji_events_rounded
                : Icons.trending_up_rounded,
            color: const Color(0xFFFFC857),
            size: 28,
          ),
        ],
      ),
    );
  }
}

/// "This week" / "Today", tappable to switch the board's period.
class _PeriodPicker extends StatelessWidget {
  const _PeriodPicker({required this.selected, required this.onChanged});
  final LeaderboardPeriod selected;
  final ValueChanged<LeaderboardPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return PopupMenuButton<LeaderboardPeriod>(
      key: const Key('period'),
      tooltip: 'Choose period',
      initialValue: selected,
      onSelected: onChanged,
      position: PopupMenuPosition.under,
      itemBuilder: (_) => [
        for (final v in LeaderboardPeriod.tabs)
          PopupMenuItem(value: v, child: Text(v.label)),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Space.s),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              selected.label,
              style: context.type.titleSmall!.copyWith(color: t.textMuted),
            ),
            Icon(Icons.expand_more_rounded, size: 20, color: t.textMuted),
          ],
        ),
      ),
    );
  }
}

class _Podium extends StatelessWidget {
  const _Podium({required this.entries});
  final List<LeaderboardEntry> entries;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    // Display order: 2nd, 1st, 3rd.
    const order = [1, 0, 2];
    const heights = [112.0, 150.0, 90.0];
    final fills = [t.accentFill, Brand.ice, const Color(0xFFFFC857)];
    final inks = [Colors.white, Brand.navy, const Color(0xFF3A2A00)];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (final (slot, i) in order.indexed) ...[
          if (slot > 0) const SizedBox(width: Space.s),
          Expanded(
            child: _PodiumColumn(
              rank: entries.rankAt(i),
              entry: entries[i],
              fill: fills[i],
              ink: inks[i],
              height: heights[slot],
            ),
          ),
        ],
      ],
    );
  }
}

class _PodiumColumn extends StatelessWidget {
  const _PodiumColumn({
    required this.rank,
    required this.entry,
    required this.fill,
    required this.ink,
    required this.height,
  });

  final int rank;
  final LeaderboardEntry entry;
  final Color fill;
  final Color ink;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final name = entry.isMe ? 'You' : entry.name;
    final initial = entry.name.trim().isEmpty
        ? '?'
        : entry.name.trim()[0].toUpperCase();
    return Semantics(
      label: 'Rank $rank, $name, ${entry.score} points',
      excludeSemantics: true,
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: entry.isMe ? t.deep : t.surface,
              shape: BoxShape.circle,
            ),
            child: Text(
              initial,
              style: context.type.titleLarge!.copyWith(
                color: entry.isMe ? Colors.white : t.text,
              ),
            ),
          ),
          const SizedBox(height: Space.s),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: context.type.titleSmall,
          ),
          const SizedBox(height: Space.m),
          Container(
            height: height,
            width: double.infinity,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(Radii.lg),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$rank',
                  style: context.type.headlineMedium!.copyWith(color: ink),
                ),
                Text(
                  '${entry.score}',
                  style: context.type.titleSmall!.copyWith(color: ink),
                ),
              ],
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
    final me = entry.isMe;
    final fg = me ? Colors.white : t.text;
    final sub = [
      if (showSchool) entry.school.isEmpty ? 'Independent' : entry.school,
      if (showRegion) entry.region,
    ].join(' · ');
    final figures = const [FontFeature.tabularFigures()];
    return Container(
      margin: const EdgeInsets.only(top: Space.m),
      padding: const EdgeInsets.symmetric(
        horizontal: Space.xxl,
        vertical: Space.l,
      ),
      decoration: BoxDecoration(
        color: me ? t.deep : t.surface,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Text(
              '$rank',
              style: context.type.titleSmall!.copyWith(
                color: fg,
                fontFeatures: figures,
              ),
            ),
          ),
          InitialsAvatar(
            name: entry.name,
            size: 36,
            color: me ? Brand.blue : null,
          ),
          const SizedBox(width: Space.m),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  me ? '${entry.name} (you)' : entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.titleMedium!.copyWith(color: fg),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.labelSmall!.copyWith(
                      color: me ? Colors.white.withValues(alpha: 0.8) : null,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: Space.s),
          Text(
            '${entry.score}',
            style: context.type.titleMedium!.copyWith(
              color: fg,
              fontFeatures: figures,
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
                    letterSpacing: 1.2,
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
