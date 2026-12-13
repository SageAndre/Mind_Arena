import '../core/mastery_engine.dart';
import '../core/models.dart';

/// Everything Mind Arena needs from a server. The app only talks to this
/// interface: [SupabaseBackend] is the online implementation and
/// [MockBackend] runs entirely on the device (tests and offline previews).
abstract class ArenaBackend {
  /// True when the other players on the leaderboards are generated on the
  /// device rather than being real students. The UI says so instead of
  /// presenting them as real people.
  bool get simulatedRankings;

  /// True when duel opponents are simulated on the device.
  bool get simulatedDuels;

  /// Publishes the player's public details (nickname, school, region,
  /// level, subjects) so they appear on the boards. Safe to call often. XP
  /// is not sent: the server works it out from [submitActivity].
  Future<void> syncProfile(PlayerProfile me);

  /// Reports a finished activity. The server checks it, awards XP and
  /// weekly points (within daily caps) and returns what it awarded.
  /// Submitting the same [ActivitySubmission.id] twice is safe.
  Future<SubmissionResult> submitActivity(
    PlayerProfile me,
    ActivitySubmission activity,
  );

  /// What the server holds for this player: XP and today's Daily Challenge
  /// score. Null when the player has nothing stored online yet.
  Future<ServerStanding?> fetchStanding(String day);

  /// Ranked entries for the given scope/period, highest score first. The
  /// current player is included (with [LeaderboardEntry.isMe]) if they have
  /// a score.
  Future<List<LeaderboardEntry>> leaderboard({
    required PlayerProfile me,
    required LeaderboardScope scope,
    required LeaderboardPeriod period,
    required String day,
  });

  /// Question rows changed on the server after [since] (every row when
  /// null), oldest change first, as stored: see the `questions` table in
  /// `supabase/schema.sql`. Retired questions come with `active` false.
  /// Needs no sign-in.
  Future<List<Map<String, dynamic>>> fetchQuestions({DateTime? since});

  /// Matchmaking for a live 1v1 duel.
  Future<DuelConnection> findDuel(PlayerProfile me);

  /// Sends answers (evidence) from one session. The server marks each
  /// answer itself, stores every attempt id once, and returns the
  /// recomputed state of every objective touched. Throws when offline or
  /// when the server can't take them yet, so they stay queued.
  Future<AttemptSyncResult> submitAttempts(
    PlayerProfile me,
    AttemptSession session,
    List<Attempt> attempts,
  );

  /// The server's knowledge model for this player: every objective with
  /// evidence. Empty when nothing is stored online.
  Future<List<ObjectiveState>> fetchObjectiveStates();

  /// Why the server's state for [objectiveId] is what it is: every attempt
  /// with its weight, newest first.
  Future<List<WeightedAttempt>> explainMastery(String objectiveId);
}

/// A sitting: the answers given in one mode in one go.
class AttemptSession {
  const AttemptSession({
    required this.id,
    required this.mode,
    required this.startedAt,
  });

  final String id;
  final AttemptMode mode;
  final DateTime startedAt;
}

class AttemptSyncResult {
  const AttemptSyncResult({required this.rejected, required this.states});

  /// Attempt ids the server will never accept (too old, unknown question).
  final Set<String> rejected;

  /// The server's recomputed state of every objective touched.
  final List<ObjectiveState> states;
}

class DuelOpponent {
  const DuelOpponent({
    required this.name,
    required this.school,
    required this.region,
    required this.level,
  });

  final String name;
  final String school;
  final String region;
  final int level;
}

class OpponentAnswer {
  const OpponentAnswer({required this.correct, required this.elapsedMs});
  final bool correct;
  final int elapsedMs;
}

/// A live duel session. Both players get the same questions (by [seed]).
abstract class DuelConnection {
  DuelOpponent get opponent;
  int get seed;

  /// Resolves when the opponent has answered question [index].
  Future<OpponentAnswer> opponentAnswer(int index);

  /// Sends our own answer to the opponent.
  void sendAnswer(int index, {required bool correct, required int elapsedMs});

  void close();
}

enum ActivityKind { daily, practice, note, duel }

/// One finished activity, queued on the phone until the server accepts it.
class ActivitySubmission {
  const ActivitySubmission({
    required this.id,
    required this.kind,
    required this.activityId,
    required this.score,
    required this.duration,
    required this.playedAt,
    this.won,
  });

  /// Random id made on the phone, so a retry is never counted twice.
  final String id;
  final ActivityKind kind;

  /// `daily`, a practice game id (e.g. `memory_grid`, `learn_math`),
  /// `note:<note id>` or `duel_simulated`.
  final String activityId;
  final int score;
  final Duration duration;
  final DateTime playedAt;
  final bool? won;

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'activityId': activityId,
    'score': score,
    'durationMs': duration.inMilliseconds,
    'playedAt': playedAt.toUtc().toIso8601String(),
    'won': won,
  };

  factory ActivitySubmission.fromJson(Map<String, dynamic> j) =>
      ActivitySubmission(
        id: j['id'] as String,
        kind: ActivityKind.values.byName(j['kind'] as String),
        activityId: j['activityId'] as String,
        score: j['score'] as int,
        duration: Duration(milliseconds: j['durationMs'] as int),
        playedAt: DateTime.parse(j['playedAt'] as String),
        won: j['won'] as bool?,
      );
}

class SubmissionResult {
  const SubmissionResult({
    required this.accepted,
    this.reason,
    this.xpAwarded = 0,
    this.pointsAwarded = 0,
    this.totalXp,
  });

  final bool accepted;

  /// Why it was rejected or reduced, e.g. 'already_played', 'xp_cap'.
  final String? reason;
  final int xpAwarded;
  final int pointsAwarded;

  /// The player's XP on the server afterwards. Null when the backend does
  /// not keep XP (offline preview).
  final int? totalXp;
}

class ServerStanding {
  const ServerStanding({required this.xp, this.todayScore});
  final int xp;
  final int? todayScore;
}
