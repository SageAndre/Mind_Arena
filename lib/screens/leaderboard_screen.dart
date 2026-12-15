import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/models.dart';
import '../core/scoring.dart';
import '../core/theme.dart';
import '../data/exam_subjects.dart';
import '../services/app_state.dart';
import '../services/backend.dart';
import '../widgets/shell_scope.dart';
import '../widgets/ui.dart';
import 'launch.dart';

/// Ranks: the Arena ladders, today's Daily Challenge and weekly points.
class LeaderboardScreen extends StatefulWidget {
  const LeaderboardScreen({super.key, required this.view});

  /// The chosen board, which other tabs can set. While null it is Arena once
  /// ranked play is open to the student, and Daily before that.
  final ValueNotifier<RanksView?> view;

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends State<LeaderboardScreen> {
  LeaderboardScope _scope = LeaderboardScope.school;

  /// The ladder shown on Arena; null is Overall.
  Subject? _subject;
  Future<List<LeaderboardEntry>>? _future;
  Future<List<LeaderboardEntry>>? _lastWeek;
  String? _loadedFor;

  @override
  void initState() {
    super.initState();
    widget.view.addListener(_changed);
  }

  @override
  void dispose() {
    widget.view.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  /// Loads the board when the choice, or the student's score or profile,
  /// has changed.
  void _ensureLoaded(AppState app, RanksView view, RankedLadder? ladder) {
    final p = app.profile;
    final key = [
      view,
      _scope,
      if (view == RanksView.arena) ...[ladder?.id, ladder?.rating],
      app.today,
      app.todayScore,
      p.xp,
      p.school,
      p.region,
    ].join('|');
    if (key == _loadedFor) return;
    _loadedFor = key;
    _lastWeek = null;
    switch (view) {
      case RanksView.arena:
        _future = ladder == null
            ? Future.value(const [])
            : app.backend.ladderLeaderboard(
                me: p,
                ladderId: ladder.id,
                scope: _scope,
              );
      case RanksView.daily:
        _future = app.leaderboard(
          scope: _scope,
          period: LeaderboardPeriod.today,
        );
      case RanksView.weekly:
        _future = app.leaderboard(
          scope: _scope,
          period: LeaderboardPeriod.week,
        );
        _lastWeek = app
            .leaderboard(scope: _scope, period: LeaderboardPeriod.lastWeek)
            // A missing strip is fine; the main board reports errors.
            .catchError((Object _) => <LeaderboardEntry>[]);
    }
  }

  void _reload() => setState(() => _loadedFor = null);

  Future<void> _refresh() async {
    await AppScope.read(context).refreshRanked();
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.profile;
    final ranked = app.ranked;
    final mine = practiceSubjectsFor(p.subjects);
    final view =
        widget.view.value ??
        (ranked?.isOpen(mine) ?? false ? RanksView.arena : RanksView.daily);
    if (!p.hasSchool && _scope == LeaderboardScope.school) {
      _scope = LeaderboardScope.region; // Independent: no school board.
    }
    if (!mine.contains(_subject)) _subject = null; // Subject dropped.
    final ladder = _subject == null
        ? ranked?.overall
        : ranked?.specialist(_subject!);
    _ensureLoaded(app, view, ladder);

    return FutureBuilder<List<LeaderboardEntry>>(
      future: _future,
      builder: (context, snap) => TabPage(
        onRefresh: _refresh,
        children: [
          PageHeader(
            title: 'Ranks',
            trailing: SectionNote(switch (view) {
              RanksView.arena => 'Arena rating',
              RanksView.daily => 'Today',
              RanksView.weekly => 'This week',
            }),
          ),
          SegmentedTabs<RanksView>(
            values: RanksView.values,
            labelOf: (v) => v.label,
            selected: view,
            onChanged: (v) => widget.view.value = v,
          ),
          if (view == RanksView.arena) ...[
            const SizedBox(height: Space.m),
            _LadderChips(
              subjects: mine,
              selected: _subject,
              onChanged: (s) => setState(() => _subject = s),
            ),
          ],
          const SizedBox(height: Space.s),
          _ScopeTabs(
            values: [
              for (final s in LeaderboardScope.values)
                if (s != LeaderboardScope.school || p.hasSchool) s,
            ],
            selected: _scope,
            onChanged: (s) => setState(() => _scope = s),
          ),
          const SizedBox(height: Space.l),
          if (view == RanksView.arena && ranked == null)
            RankedUnavailable(
              failed: app.rankedFailed,
              onRetry: app.refreshRanked,
            )
          else if (snap.connectionState != ConnectionState.done)
            const LoadingState(label: 'Loading rankings…')
          else if (snap.hasError)
            ErrorState(
              message:
                  'We couldn\'t load the rankings. Check your '
                  'connection and try again.',
              onRetry: _reload,
            )
          else ...[
            ..._board(app, view, ladder, snap.data!),
            const SizedBox(height: Space.l),
            Text(
              switch (view) {
                RanksView.arena =>
                  'Overall comes from All-rounder matches only.',
                RanksView.daily =>
                  'Resets at midnight. Never changes your Arena rating.',
                RanksView.weekly => 'Resets Friday',
              },
              textAlign: TextAlign.center,
              style: context.type.bodySmall,
            ),
            if (view != RanksView.arena && app.backend.simulatedRankings) ...[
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
      ),
    );
  }

  List<Widget> _board(
    AppState app,
    RanksView view,
    RankedLadder? ladder,
    List<LeaderboardEntry> entries,
  ) {
    if (entries.isEmpty) {
      return [
        if (view == RanksView.arena)
          EmptyState(
            icon: Icons.leaderboard_rounded,
            title: 'No ladder rankings yet',
            message: ladder?.open ?? false
                ? 'Check back once more ranked duels have been played.'
                : 'Ladder rankings appear once ranked duels open',
          )
        else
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
    final myIndex = entries.indexWhere((e) => e.isMe);
    final top = entries.take(topPlaces).toList();
    final around = aroundMe(entries);
    Widget row(int i) => _RankRow(
      rank: entries.rankAt(i),
      entry: entries[i],
      showSchool: _scope != LeaderboardScope.school,
      showRegion: _scope == LeaderboardScope.nation,
    );
    return [
      if (myIndex < 0)
        _JoinPrompt(view: view)
      else
        _YouCard(
          entries: entries,
          myIndex: myIndex,
          scope: _scope,
          view: view,
          subject: ladder?.subject,
          change: ladder == null
              ? 0
              : app.ranked!.changeSince(ladder.id, weekStart(app.now)),
        ),
      const SizedBox(height: Space.xl),
      if (top.length >= 3) _Podium(entries: top.take(3).toList()),
      for (var i = top.length >= 3 ? 3 : 0; i < top.length; i++) row(i),
      if (around.isNotEmpty) ...[
        const SizedBox(height: Space.l),
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Space.m),
              child: Text('Around you', style: context.type.bodySmall),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        for (final i in around) row(i),
      ],
    ];
  }
}

/// Places always shown at the top of a board.
const topPlaces = 5;

/// Indices of the two places above the student, the student, and two below,
/// leaving out anyone already in the top [topPlaces]. Empty when the student
/// is in the top or not on the board.
///
/// The server sends only part of a long board, so a neighbour in the list
/// may really be far away: the walk stops where places are missing.
List<int> aroundMe(List<LeaderboardEntry> entries) {
  final me = entries.indexWhere((e) => e.isMe);
  if (me < topPlaces) return const [];
  bool follows(int i) {
    final above = entries.rankAt(i - 1), rank = entries.rankAt(i);
    if (rank == above) return true;
    var tied = 0;
    for (var j = i - 1; j >= 0 && entries.rankAt(j) == above; j--) {
      tied++;
    }
    return rank == above + tied;
  }

  var from = me, to = me;
  while (from > topPlaces && me - from < 2 && follows(from)) {
    from--;
  }
  while (to < entries.length - 1 && to - me < 2 && follows(to + 1)) {
    to++;
  }
  return [for (var i = from; i <= to; i++) i];
}

/// Overall, then the student's subjects.
class _LadderChips extends StatelessWidget {
  const _LadderChips({
    required this.subjects,
    required this.selected,
    required this.onChanged,
  });

  final List<Subject> subjects;
  final Subject? selected;
  final ValueChanged<Subject?> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        spacing: Space.s,
        children: [
          for (final s in [null, ...subjects])
            ChoiceChip(
              key: ValueKey('ladderChip-${s?.name ?? 'overall'}'),
              label: Text(s?.shortLabel ?? 'Overall'),
              labelStyle: context.type.titleSmall!.copyWith(
                color: s == selected ? Colors.white : t.text,
              ),
              selected: s == selected,
              showCheckmark: false,
              side: BorderSide.none,
              backgroundColor: t.surface,
              selectedColor: t.deep,
              shape: const StadiumBorder(),
              onSelected: (_) => onChanged(s),
            ),
        ],
      ),
    );
  }
}

/// School, Region, National: plain labels, the chosen one underlined.
class _ScopeTabs extends StatelessWidget {
  const _ScopeTabs({
    required this.values,
    required this.selected,
    required this.onChanged,
  });

  final List<LeaderboardScope> values;
  final LeaderboardScope selected;
  final ValueChanged<LeaderboardScope> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    return Wrap(
      spacing: Space.l,
      children: [
        for (final s in values)
          Semantics(
            button: true,
            selected: s == selected,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(s),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.xs,
                  vertical: Space.s,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 2.5,
                      color: s == selected ? t.accent : Colors.transparent,
                    ),
                  ),
                ),
                child: Center(
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(
                    s.label,
                    style: context.type.titleSmall!.copyWith(
                      color: s == selected ? t.text : t.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Shown when the player is not on the board yet.
class _JoinPrompt extends StatelessWidget {
  const _JoinPrompt({required this.view});
  final RanksView view;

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
            child: Text(switch (view) {
              RanksView.arena => 'Play a ranked duel to get on this ladder.',
              RanksView.daily =>
                'Play today\'s Daily Challenge to get on the board.',
              RanksView.weekly =>
                'Play the Daily Challenge or practise to earn points this '
                    'week.',
            }, style: context.type.bodyMedium),
          ),
          if (view == RanksView.daily)
            TextButton(
              onPressed: () => openDaily(context),
              child: const Text('Play'),
            ),
        ],
      ),
    );
  }
}

/// The student's place, what it is for, and how it is moving: the rating
/// change this week on Arena, the gap to the next place elsewhere.
class _YouCard extends StatelessWidget {
  const _YouCard({
    required this.entries,
    required this.myIndex,
    required this.scope,
    required this.view,
    required this.subject,
    required this.change,
  });

  final List<LeaderboardEntry> entries;
  final int myIndex;
  final LeaderboardScope scope;
  final RanksView view;

  /// The Specialist ladder's subject; null for Overall.
  final Subject? subject;

  /// Arena rating points won or lost this week.
  final int change;

  @override
  Widget build(BuildContext context) {
    final t = context.arena;
    final score = formatNumber(entries[myIndex].score);
    final rank = entries.rankAt(myIndex);
    final where = switch (scope) {
      LeaderboardScope.school => 'at school',
      LeaderboardScope.region => 'in region',
      LeaderboardScope.nation => 'nationally',
    };
    final arena = view == RanksView.arena;
    final rising = arena && change > 0;
    final trend = !arena
        ? _gap(rank)
        : change == 0
        ? null
        : '${rising ? '+' : '−'}${change.abs()} this week';
    final trendColor = !rising
        ? t.textMuted
        : t.isDark
        ? const Color(0xFF7EE0C4)
        : t.correctInk;
    return Panel(
      key: const Key('youCard'),
      color: t.tileBlue,
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Space.m,
          runSpacing: Space.xs,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(switch (view) {
                  RanksView.arena =>
                    '${subject?.shortLabel ?? 'Overall'} rating $score',
                  RanksView.daily => 'Daily Challenge · $score points',
                  RanksView.weekly => 'Weekly points · $score',
                }, style: context.type.bodySmall),
                Text(
                  '${view == RanksView.daily ? 'Today: ' : ''}#$rank $where',
                  style: context.type.headlineSmall,
                ),
              ],
            ),
            if (trend != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (rising) ...[
                    Icon(
                      Icons.trending_up_rounded,
                      size: 20,
                      color: trendColor,
                    ),
                    const SizedBox(width: Space.xs),
                  ],
                  Text(
                    trend,
                    style: context.type.titleSmall!.copyWith(color: trendColor),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _gap(int rank) {
    // The server always sends the next place up, so the nearest entry above
    // with a better place is the one to catch.
    for (var i = myIndex - 1; i >= 0; i--) {
      final r = entries.rankAt(i);
      if (r < rank) {
        final gap = entries[i].score - entries[myIndex].score;
        return gap == 0 ? 'Level with #$r' : '${formatNumber(gap)} behind #$r';
      }
    }
    return 'Top of the board';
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
                  formatNumber(entry.score),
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
                  me ? 'You' : entry.name,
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
            formatNumber(entry.score),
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
                        Text(
                          formatNumber(e.score),
                          style: context.type.titleSmall,
                        ),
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
