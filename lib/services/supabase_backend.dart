import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/models.dart';
import '../data/bec_centres.dart';
import 'backend.dart';
import 'mock_backend.dart';

/// [ArenaBackend] backed by Supabase (Postgres). See `supabase/schema.sql`
/// for the tables, security rules and the `leaderboard` function.
///
/// Each device signs in anonymously the first time it goes online; that
/// account owns the player's row. Live duels are not online yet, so they are
/// delegated to [duels] (simulated on the device by default) and the UI
/// labels them as such.
class SupabaseBackend implements ArenaBackend {
  SupabaseBackend(this.client, {ArenaBackend? duels})
    : _duels = duels ?? MockBackend();

  final SupabaseClient client;
  final ArenaBackend _duels;
  Future<String>? _signingIn;

  @override
  bool get simulatedRankings => false;

  @override
  bool get simulatedDuels => _duels.simulatedDuels;

  /// The signed-in user's id, signing in anonymously when needed. Concurrent
  /// callers share one sign-in so a device never creates two accounts.
  Future<String> _userId() {
    final user = client.auth.currentUser;
    if (user != null) return Future.value(user.id);
    return _signingIn ??= () async {
      try {
        final res = await client.auth.signInAnonymously();
        return res.user!.id;
      } finally {
        _signingIn = null;
      }
    }();
  }

  Future<String> _upsertPlayer(PlayerProfile me) async {
    final id = await _userId();
    await client.from('players').upsert({
      'id': id,
      'name': me.name,
      'school': me.school,
      'region': me.region,
      'nation': me.nation,
      'centre_code': centreForSchool(me.school, me.region)?.code,
      'xp': me.xp,
    });
    return id;
  }

  /// Inserts a Daily Challenge score. The first score each day is final, so
  /// a duplicate is ignored rather than treated as an error.
  Future<void> _insertDaily(String id, String day, int score) async {
    try {
      await client.from('daily_scores').insert({
        'player_id': id,
        'day': day,
        'score': score,
      });
    } on PostgrestException catch (e) {
      if (e.code != '23505') rethrow; // unique_violation: already submitted.
    }
  }

  @override
  Future<void> syncProfile(PlayerProfile me) => _upsertPlayer(me);

  @override
  Future<void> submitDailyScore(PlayerProfile me, String day, int score) async {
    final id = await _upsertPlayer(me);
    await _insertDaily(id, day, score);
  }

  @override
  Future<List<LeaderboardEntry>> leaderboard({
    required PlayerProfile me,
    required LeaderboardScope scope,
    required LeaderboardPeriod period,
    required String day,
  }) async {
    final id = await _upsertPlayer(me);
    // Catch up on a score saved while offline.
    final mine = me.dailyScores[day];
    if (period == LeaderboardPeriod.today && mine != null) {
      await _insertDaily(id, day, mine);
    }
    final rows = await client.rpc<List<dynamic>>(
      'leaderboard',
      params: {'p_scope': scope.name, 'p_period': period.name, 'p_day': day},
    );
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        LeaderboardEntry(
          name: r['name'] as String,
          school: r['school'] as String,
          region: r['region'] as String,
          score: (r['score'] as num).toInt(),
          isMe: r['is_me'] as bool? ?? false,
          rank: (r['rank'] as num).toInt(),
          boardSize: (r['board_size'] as num).toInt(),
        ),
    ];
  }

  @override
  Future<void> deletePlayer() async {
    final id = client.auth.currentUser?.id;
    if (id == null) return;
    await client.from('players').delete().eq('id', id);
  }

  @override
  Future<DuelConnection> findDuel(PlayerProfile me) => _duels.findDuel(me);
}
