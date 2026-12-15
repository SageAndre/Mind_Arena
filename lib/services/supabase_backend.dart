import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/mastery_engine.dart';
import '../core/models.dart';
import '../data/bec_centres.dart';
import 'backend.dart';
import 'mock_backend.dart';

/// [ArenaBackend] backed by Supabase (Postgres). See `supabase/schema.sql`
/// for the tables, security rules and server functions.
///
/// Each device signs in anonymously the first time it goes online; that
/// account owns the player's row. The server, not the app, decides XP and
/// weekly points (`submit_activity`). Live duels are not online yet, so they
/// are delegated to [duels] (simulated on the device by default) and the UI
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

  /// Creates or updates the player's public row. XP is deliberately not
  /// sent: only the server changes it.
  Future<String> _upsertPlayer(PlayerProfile me) async {
    final id = await _userId();
    await client.from('players').upsert({
      'id': id,
      'name': me.name,
      'school': me.hasSchool ? me.school : null,
      'region': me.region,
      'nation': me.nation,
      'centre_code': me.hasSchool
          ? centreForSchool(me.school, me.region)?.code
          : null,
      'study_level': me.level?.name,
      'subjects': me.subjects,
    });
    return id;
  }

  @override
  Future<void> syncProfile(PlayerProfile me) => _upsertPlayer(me);

  @override
  Future<SubmissionResult> submitActivity(
    PlayerProfile me,
    ActivitySubmission a,
  ) async {
    await _upsertPlayer(me);
    final List<dynamic> rows;
    try {
      rows = await client.rpc<List<dynamic>>(
        'submit_activity',
        params: {
          'p_id': a.id,
          'p_kind': a.kind.name,
          'p_activity_id': a.activityId,
          'p_score': a.score,
          'p_duration_ms': a.duration.inMilliseconds,
          'p_played_at': a.playedAt.toUtc().toIso8601String(),
          'p_won': a.won,
        },
      );
    } on PostgrestException catch (e) {
      // Bad data (Postgres classes 22 and 23) will never be accepted, so
      // report it as rejected instead of letting the app retry forever.
      // Anything else (auth, network, server) is retried later.
      final code = e.code ?? '';
      if (code.startsWith('22') || code.startsWith('23')) {
        return SubmissionResult(accepted: false, reason: 'invalid:$code');
      }
      rethrow;
    }
    final r = rows.cast<Map<String, dynamic>>().single;
    return SubmissionResult(
      accepted: r['accepted'] as bool,
      reason: r['reason'] as String?,
      xpAwarded: (r['xp_awarded'] as num).toInt(),
      pointsAwarded: (r['points_awarded'] as num).toInt(),
      totalXp: (r['total_xp'] as num?)?.toInt(),
    );
  }

  @override
  Future<ServerStanding?> fetchStanding(String day) async {
    final id = await _userId();
    final player = await client
        .from('players')
        .select('xp')
        .eq('id', id)
        .maybeSingle();
    if (player == null) return null;
    final daily = await client
        .from('daily_scores')
        .select('score')
        .eq('player_id', id)
        .eq('day', day)
        .maybeSingle();
    return ServerStanding(
      xp: (player['xp'] as num).toInt(),
      todayScore: (daily?['score'] as num?)?.toInt(),
    );
  }

  @override
  Future<List<LeaderboardEntry>> leaderboard({
    required PlayerProfile me,
    required LeaderboardScope scope,
    required LeaderboardPeriod period,
    required String day,
  }) async {
    await _upsertPlayer(me);
    final rows = await client.rpc<List<dynamic>>(
      'leaderboard',
      params: {'p_scope': scope.name, 'p_period': period.name, 'p_day': day},
    );
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        LeaderboardEntry(
          name: r['name'] as String,
          school: r['school'] as String? ?? '',
          region: r['region'] as String,
          score: (r['score'] as num).toInt(),
          isMe: r['is_me'] as bool? ?? false,
          rank: (r['rank'] as num).toInt(),
          boardSize: (r['board_size'] as num).toInt(),
        ),
    ];
  }

  @override
  Future<List<Map<String, dynamic>>> fetchQuestions({DateTime? since}) async {
    const page = 500;
    final rows = <Map<String, dynamic>>[];
    while (true) {
      var query = client
          .from('questions')
          .select(
            // Every column, so rows keep downloading before and after
            // mastery.sql adds the typed-answer columns.
            '*',
          );
      if (since != null) {
        query = query.gt('updated_at', since.toUtc().toIso8601String());
      }
      final batch = await query
          .order('updated_at')
          .order('id')
          .range(rows.length, rows.length + page - 1);
      rows.addAll(batch);
      if (batch.length < page) return rows;
    }
  }

  @override
  Future<DuelConnection> findDuel(PlayerProfile me) => _duels.findDuel(me);

  @override
  Future<AttemptSyncResult> submitAttempts(
    PlayerProfile me,
    AttemptSession session,
    List<Attempt> attempts,
  ) async {
    await _upsertPlayer(me);
    // See submit_attempts() in supabase/mastery.sql. Only the answer is
    // sent: the server marks it against its own answer key.
    final res = await client.rpc<Map<String, dynamic>>(
      'submit_attempts',
      params: {
        'p_session': {
          'id': session.id,
          'mode': session.mode.wire,
          'started_at': session.startedAt.toUtc().toIso8601String(),
        },
        'p_attempts': [
          for (final a in attempts)
            {
              'id': a.id,
              'question_id': a.questionId,
              'answer': a.choice < 0 || a.response != null ? null : a.choice,
              if (a.response != null) 'response': a.response,
              'response_ms': a.responseMs,
              'hinted': a.hinted,
              'answered_at': a.answeredAt.toUtc().toIso8601String(),
            },
        ],
      },
    );
    return AttemptSyncResult(
      rejected: {
        for (final r in (res['rejected'] as List).cast<Map<String, dynamic>>())
          r['id'] as String,
      },
      states: [
        for (final r in (res['states'] as List).cast<Map<String, dynamic>>())
          ObjectiveState.fromServer(r),
      ],
    );
  }

  @override
  Future<List<ObjectiveState>> fetchObjectiveStates() async {
    await _userId();
    final rows = await client.from('student_objective_state').select();
    return [for (final r in rows) ObjectiveState.fromServer(r)];
  }

  @override
  Future<List<WeightedAttempt>> explainMastery(String objectiveId) async {
    await _userId();
    final rows = await client.rpc<List<dynamic>>(
      'explain_mastery',
      params: {'p_objective': objectiveId},
    );
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        WeightedAttempt.fromServer(r),
    ];
  }

  @override
  Future<List<RankedLadder>> rankedLadders(PlayerProfile me) async {
    // Eligibility reads the study level, so the profile goes up first.
    await _upsertPlayer(me);
    final rows = await client.rpc<List<dynamic>>('ranked_ladders');
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        RankedLadder.fromJson(r),
    ];
  }

  @override
  Future<RankedStart> rankedFindMatch(PlayerProfile me, String ladderId) async {
    await _upsertPlayer(me);
    return RankedStart.fromJson(
      await client.rpc<Map<String, dynamic>>(
        'ranked_find_match',
        params: {'p_ladder': ladderId},
      ),
    );
  }

  @override
  Future<RankedStep> rankedNext(String runId) async => RankedStep.fromJson(
    await client.rpc<Map<String, dynamic>>(
      'ranked_next',
      params: {'p_run': runId},
    ),
  );

  @override
  Future<String?> rankedAnswer(String runId, int index, int answer) async =>
      (await client.rpc<Map<String, dynamic>>(
            'ranked_answer',
            params: {
              'p_run': runId,
              'p_index': index,
              'p_answer': answer,
              'p_client_answered_at': DateTime.now().toUtc().toIso8601String(),
            },
          ))['error']
          as String?;

  @override
  Future<List<RankedResult>> rankedHistory() async {
    await _userId();
    final rows = await client.rpc<List<dynamic>>(
      'my_ranked_runs',
      params: {'p_limit': rankedHistoryLimit},
    );
    return [
      for (final r in rows.cast<Map<String, dynamic>>())
        RankedResult.fromJson(r),
    ];
  }

  // TODO: call the ladder rankings function once ranked.sql has one.
  @override
  Future<List<LeaderboardEntry>> ladderLeaderboard({
    required PlayerProfile me,
    required String ladderId,
    required LeaderboardScope scope,
  }) async => const [];
}
