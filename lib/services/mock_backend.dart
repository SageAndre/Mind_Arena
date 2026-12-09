import 'dart:async';
import 'dart:math';

import '../core/models.dart';
import 'backend.dart';

/// In-memory stand-in for the real server. It generates a believable
/// population of rival players around the current player's school, region
/// and nation so leaderboards and duels can be tested end-to-end.
class MockBackend implements ArenaBackend {
  MockBackend({this.latency = const Duration(milliseconds: 350)});

  final Duration latency;
  final Map<String, int> _myDailyScores = {};

  @override
  bool get simulatedRankings => true;

  @override
  bool get simulatedDuels => true;

  @override
  Future<void> syncProfile(PlayerProfile me) async {}

  @override
  Future<void> deletePlayer() async => _myDailyScores.clear();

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

  int _rivalAllTime(_Rival r) {
    final rng = Random(r.id * 7919);
    return (r.skill * 6000 + rng.nextInt(1500)).round();
  }

  @override
  Future<void> submitDailyScore(PlayerProfile me, String day, int score) async {
    await Future<void>.delayed(latency);
    _myDailyScores[day] = max(_myDailyScores[day] ?? 0, score);
  }

  @override
  Future<List<LeaderboardEntry>> leaderboard({
    required PlayerProfile me,
    required LeaderboardScope scope,
    required LeaderboardPeriod period,
    required String day,
  }) async {
    await Future<void>.delayed(latency);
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
          score: period == LeaderboardPeriod.today
              ? _rivalDailyScore(r, day)
              : _rivalAllTime(r),
        ),
    ].where((e) => e.score > 0).toList();

    final myScore = period == LeaderboardPeriod.today
        ? (_myDailyScores[day] ?? me.dailyScores[day] ?? 0)
        : me.xp;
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
