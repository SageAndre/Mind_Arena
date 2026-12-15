import 'dart:async';
import 'dart:math';

import '../core/mastery_engine.dart';
import '../core/models.dart';
import '../core/scoring.dart';
import 'backend.dart';

/// In-memory stand-in for the real server. It generates a believable
/// population of rival players around the current player's school, region
/// and nation so leaderboards and duels can be tested end-to-end.
class MockBackend implements ArenaBackend {
  MockBackend({this.latency = const Duration(milliseconds: 350)});

  final Duration latency;
  final Map<String, int> _myDailyScores = {};

  /// Weekly points by week start ('yyyy-mm-dd').
  final Map<String, int> _myPoints = {};

  /// XP and points already earned per (day, kind), for the daily caps.
  final Map<String, int> _xpToday = {};
  final Map<String, int> _pointsToday = {};
  final Set<String> _seen = {};

  @override
  bool get simulatedRankings => true;

  @override
  bool get simulatedDuels => true;

  @override
  Future<void> syncProfile(PlayerProfile me) async {}

  @override
  Future<ServerStanding?> fetchStanding(String day) async => null;

  /// Question rows "on the server", for tests. Empty: the phone keeps its
  /// built-in questions.
  final List<Map<String, dynamic>> serverQuestions = [];

  @override
  Future<List<Map<String, dynamic>>> fetchQuestions({DateTime? since}) async {
    final rows = [
      for (final r in serverQuestions)
        if (since == null ||
            DateTime.parse(r['updated_at'] as String).isAfter(since))
          r,
    ];
    rows.sort(
      (a, b) =>
          (a['updated_at'] as String).compareTo(b['updated_at'] as String),
    );
    return rows;
  }

  @override
  Future<SubmissionResult> submitActivity(
    PlayerProfile me,
    ActivitySubmission a,
  ) async {
    await Future<void>.delayed(latency);
    if (!_seen.add(a.id)) {
      return const SubmissionResult(accepted: true, reason: 'duplicate');
    }
    final day = dayKey(a.playedAt.toLocal());
    if (a.kind == ActivityKind.daily) {
      if (_myDailyScores.containsKey(day)) {
        return const SubmissionResult(
          accepted: false,
          reason: 'already_played',
        );
      }
      _myDailyScores[day] = a.score;
    }
    int capped(Map<String, int> used, int amount, int? cap) {
      if (cap == null) return amount;
      final key = '$day|${a.kind.name}';
      final got = min(amount, max(0, cap - (used[key] ?? 0)));
      used[key] = (used[key] ?? 0) + got;
      return got;
    }

    final (xp, points) = switch (a.kind) {
      ActivityKind.daily => (Xp.forDaily(a.score), Points.forDaily(a.score)),
      ActivityKind.practice => (
        capped(_xpToday, Xp.forPractice(a.score), Xp.practiceDailyCap),
        capped(
          _pointsToday,
          Points.forPractice(a.score),
          Points.practiceDailyCap,
        ),
      ),
      ActivityKind.note => (Xp.noteRead, 0),
      ActivityKind.duel => (
        capped(
          _xpToday,
          a.won == true ? Xp.duelWin : Xp.duelLoss,
          Xp.duelDailyCap,
        ),
        Points.simulatedDuel,
      ),
    };
    final week = dayKey(weekStart(a.playedAt.toLocal()));
    _myPoints[week] = (_myPoints[week] ?? 0) + points;
    return SubmissionResult(
      accepted: true,
      xpAwarded: xp,
      pointsAwarded: points,
    );
  }

  /// Attempts "on the server", by id.
  final Map<String, Attempt> attempts = {};

  /// When true, [submitAttempts] fails as if the server were unreachable.
  bool attemptsOffline = false;

  @override
  Future<AttemptSyncResult> submitAttempts(
    PlayerProfile me,
    AttemptSession session,
    List<Attempt> batch,
  ) async {
    await Future<void>.delayed(latency);
    if (attemptsOffline) throw StateError('offline');
    final touched = <String>{};
    for (final a in batch) {
      if (attempts.containsKey(a.id)) continue;
      attempts[a.id] = a.markSynced();
      touched.addAll(a.objectives);
    }
    final all = attempts.values.toList();
    return AttemptSyncResult(
      rejected: const {},
      states: [for (final id in touched) ?_serverState(id, all)],
    );
  }

  @override
  Future<List<ObjectiveState>> fetchObjectiveStates() async {
    final all = attempts.values.toList();
    final ids = {for (final a in all) ...a.objectives};
    return [for (final id in ids) ?_serverState(id, all)];
  }

  @override
  Future<List<WeightedAttempt>> explainMastery(String objectiveId) async =>
      MasteryEngine.weigh(
        objectiveId,
        attempts.values.toList(),
      ).reversed.toList();

  /// The engine's state, as the server would store it (not provisional).
  static ObjectiveState? _serverState(String id, List<Attempt> all) {
    final s = MasteryEngine.state(id, all);
    return s == null ? null : ObjectiveState.fromServer(s.toServerJson());
  }

  static const _firstNames = [
    'Amina',
    'Brian',
    'Chloe',
    'David',
    'Esther',
    'Faith',
    'George',
    'Hassan',
    'Imani',
    'James',
    'Kevin',
    'Lina',
    'Moses',
    'Nia',
    'Omar',
    'Priya',
    'Quinn',
    'Ruth',
    'Samuel',
    'Tariq',
    'Uma',
    'Victor',
    'Wanjiru',
    'Xavier',
    'Yusuf',
    'Zara',
    'Aisha',
    'Ben',
    'Grace',
    'Ivy',
    'Joy',
    'Leo',
    'Mercy',
    'Noah',
    'Peter',
    'Sarah',
    'Tom',
    'Wendy',
  ];
  static const _initials = 'ABCDEGHJKLMNOPRSTW';
  static const _schoolSuffixes = [
    'High School',
    'Academy',
    'Secondary School',
    'Girls\' School',
    'Boys\' School',
    'International School',
  ];
  static const _schoolPrefixes = [
    'Hillside',
    'Riverside',
    'Sunrise',
    'Greenfield',
    'Lakeview',
    'St. Mary\'s',
    'Unity',
    'Highland',
    'Valley',
    'Starlight',
    'Victory',
    'Cedar',
  ];
  static const _otherRegions = [
    'Northern',
    'Coastal',
    'Central',
    'Western',
    'Eastern',
    'Highlands',
    'Lakeside',
    'Southern',
  ];

  List<_Rival> _population(PlayerProfile me) {
    // Seed from the player's location so the population stays stable
    // between sessions.
    final rng = Random(
      Object.hash(me.school, me.region, me.nation) & 0x7fffffff,
    );
    String name() =>
        '${_firstNames[rng.nextInt(_firstNames.length)]} ${_initials[rng.nextInt(_initials.length)]}.';
    String school() =>
        '${_schoolPrefixes[rng.nextInt(_schoolPrefixes.length)]} ${_schoolSuffixes[rng.nextInt(_schoolSuffixes.length)]}';

    final regionSchools = <String>{};
    while (regionSchools.length < 4) {
      final s = school();
      if (s != me.school) regionSchools.add(s);
    }
    final regions = _otherRegions.where((r) => r != me.region).toList()
      ..shuffle(rng);

    final rivals = <_Rival>[];
    var id = 0;
    // Classmates.
    for (var i = 0; i < 12; i++) {
      rivals.add(
        _Rival(
          id++,
          name(),
          me.school,
          me.region,
          0.3 + rng.nextDouble() * 0.6,
        ),
      );
    }
    // Others in the region.
    for (final s in regionSchools) {
      for (var i = 0; i < 6; i++) {
        rivals.add(
          _Rival(id++, name(), s, me.region, 0.3 + rng.nextDouble() * 0.65),
        );
      }
    }
    // Rest of the nation.
    for (final r in regions.take(5)) {
      for (var i = 0; i < 8; i++) {
        rivals.add(
          _Rival(id++, name(), school(), r, 0.3 + rng.nextDouble() * 0.7),
        );
      }
    }
    return rivals;
  }

  int _rivalDailyScore(_Rival r, String day) {
    final rng = Random(Object.hash(r.id, day) & 0x7fffffff);
    // ~15% of players skip any given day.
    if (rng.nextDouble() < 0.15) return 0;
    final base = 2400 * r.skill;
    return (base + rng.nextInt(600) - 300).clamp(150, 3000).round();
  }

  int _rivalWeekly(_Rival r, String week) {
    final rng = Random(Object.hash(r.id, week, 'w') & 0x7fffffff);
    // ~20% of players have a quiet week.
    if (rng.nextDouble() < 0.2) return 0;
    return (r.skill * 1800 + rng.nextInt(500) - 250).clamp(20, 2600).round();
  }

  @override
  Future<List<LeaderboardEntry>> leaderboard({
    required PlayerProfile me,
    required LeaderboardScope scope,
    required LeaderboardPeriod period,
    required String day,
  }) async {
    await Future<void>.delayed(latency);
    final today = DateTime.parse(day);
    final week = dayKey(weekStart(today));
    final lastWeek = dayKey(weekStart(today).subtract(const Duration(days: 7)));
    final rivals = _population(me).where(
      (r) => switch (scope) {
        LeaderboardScope.school => r.school == me.school,
        LeaderboardScope.region => r.region == me.region,
        LeaderboardScope.nation => true,
      },
    );

    final entries = <LeaderboardEntry>[
      for (final r in rivals)
        LeaderboardEntry(
          name: r.name,
          school: r.school,
          region: r.region,
          score: switch (period) {
            LeaderboardPeriod.today => _rivalDailyScore(r, day),
            LeaderboardPeriod.week => _rivalWeekly(r, week),
            LeaderboardPeriod.lastWeek => _rivalWeekly(r, lastWeek),
          },
        ),
    ].where((e) => e.score > 0).toList();

    final myScore = switch (period) {
      LeaderboardPeriod.today =>
        _myDailyScores[day] ?? me.dailyScores[day] ?? 0,
      LeaderboardPeriod.week => _myPoints[week] ?? 0,
      LeaderboardPeriod.lastWeek => _myPoints[lastWeek] ?? 0,
    };
    if (myScore > 0) {
      entries.add(
        LeaderboardEntry(
          name: me.name,
          school: me.school,
          region: me.region,
          score: myScore,
          isMe: true,
        ),
      );
    }
    entries.sort((a, b) => b.score.compareTo(a.score));
    return entries;
  }

  @override
  Future<DuelConnection> findDuel(PlayerProfile me) async {
    final rng = Random();
    // Simulate matchmaking wait.
    await Future<void>.delayed(
      Duration(milliseconds: 1500 + rng.nextInt(2000)),
    );
    final pop = _population(me);
    final r = pop[rng.nextInt(pop.length)];
    return _MockDuel(
      DuelOpponent(
        name: r.name,
        school: r.school,
        region: r.region,
        level: 1 + (r.skill * 12).round(),
      ),
      seed: rng.nextInt(1 << 30),
      accuracy: 0.45 + r.skill * 0.45,
    );
  }

  // Ranked play needs the server: sealed questions and real ratings can't
  // be simulated on the phone. No ladders, so the app never starts a run.
  @override
  Future<List<RankedLadder>> rankedLadders(PlayerProfile me) async => const [];

  @override
  Future<RankedStart> rankedFindMatch(
    PlayerProfile me,
    String ladderId,
  ) async => const RankedStart(error: 'closed');

  @override
  Future<RankedStep> rankedNext(String runId) =>
      throw UnsupportedError('Ranked play needs the server');

  @override
  Future<String?> rankedAnswer(String runId, int index, int answer) =>
      throw UnsupportedError('Ranked play needs the server');

  @override
  Future<List<RankedResult>> rankedHistory() async => const [];

  @override
  Future<List<LeaderboardEntry>> ladderLeaderboard({
    required PlayerProfile me,
    required String ladderId,
    required LeaderboardScope scope,
  }) async => const [];
}

class _Rival {
  _Rival(this.id, this.name, this.school, this.region, this.skill);
  final int id;
  final String name;
  final String school;
  final String region;
  final double skill; // 0..1
}

class _MockDuel implements DuelConnection {
  _MockDuel(this.opponent, {required this.seed, required this.accuracy});

  @override
  final DuelOpponent opponent;
  @override
  final int seed;
  final double accuracy;
  final _rng = Random();
  bool _closed = false;

  @override
  Future<OpponentAnswer> opponentAnswer(int index) async {
    final ms = 2500 + _rng.nextInt(6000);
    await Future<void>.delayed(Duration(milliseconds: ms));
    if (_closed) return const OpponentAnswer(correct: false, elapsedMs: 0);
    return OpponentAnswer(correct: _rng.nextDouble() < accuracy, elapsedMs: ms);
  }

  @override
  void sendAnswer(int index, {required bool correct, required int elapsedMs}) {
    // A real backend would publish this to the opponent.
  }

  @override
  void close() => _closed = true;
}
