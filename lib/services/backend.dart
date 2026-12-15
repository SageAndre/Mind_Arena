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

  // Ranked play (supabase/ranked.sql). The server holds the questions and
  // the answers: the phone gets one question at a time and only learns
  // whether each answer was right. Throws when offline.

  /// The ranked ladders for this student, with their rating on each.
  /// Empty when this backend has no ranked play.
  Future<List<RankedLadder>> rankedLadders(PlayerProfile me);

  /// Find match: reserves an opponent's recorded run or a new set (the
  /// opponent stays hidden), or resumes the run in progress.
  Future<RankedStart> rankedFindMatch(PlayerProfile me, String ladderId);

  /// Start or continue: the open question, or the result once the run is
  /// over. The first call starts the match clock.
  Future<RankedStep> rankedNext(String runId);

  /// Locks in [answer] (0–3) for the question at [index]. Returns an error
  /// code, or null when locked. Right or wrong is not revealed.
  Future<String?> rankedAnswer(String runId, int index, int answer);

  /// This student's ranked runs, newest first, including results that
  /// arrived later.
  Future<List<RankedResult>> rankedHistory();

  /// Ratings on one ladder, highest first, with the rating as
  /// [LeaderboardEntry.score]. Empty until the server has ladder rankings.
  Future<List<LeaderboardEntry>> ladderLeaderboard({
    required PlayerProfile me,
    required String ladderId,
    required LeaderboardScope scope,
  });
}

/// The most runs [ArenaBackend.rankedHistory] returns (the server's cap).
const rankedHistoryLimit = 100;

/// One ranked ladder: All-rounder (mixed subjects, the overall rating) or
/// one subject's specialist ladder.
class RankedLadder {
  const RankedLadder({
    required this.id,
    required this.subject,
    required this.eligible,
    required this.open,
    required this.setSize,
    required this.seconds,
    required this.matches,
    required this.provisional,
    this.population = '',
    this.rating,
  });

  factory RankedLadder.fromJson(Map<String, dynamic> j) => RankedLadder(
    id: j['id'] as String,
    subject: j['kind'] == 'overall'
        ? null
        : Subject.values.asNameMap()[j['subject']],
    population: j['population'] as String? ?? '',
    eligible: j['eligible'] == true,
    open: j['open'] == true,
    setSize: (j['set_size'] as num?)?.toInt() ?? 0,
    seconds: (j['seconds'] as num?)?.toInt() ?? 0,
    rating: (j['rating'] as num?)?.toDouble(),
    matches: (j['matches'] as num?)?.toInt() ?? 0,
    provisional: j['provisional'] != false,
  );

  final String id;

  /// Null for the All-rounder ladder.
  final Subject? subject;

  /// Who the ladder is for, e.g. "Form 4".
  final String population;

  /// Whether this student belongs to the ladder's population.
  final bool eligible;

  /// Switched on and with enough ranked questions to deal a set.
  final bool open;
  final int setSize;
  final int seconds;

  /// Null before the first ranked match.
  final double? rating;
  final int matches;
  final bool provisional;

  /// Whether this student can start a match on it now.
  bool get playable => open && eligible;

  String get title =>
      subject == null ? 'All-rounder' : '${subject!.label} specialist';
}

/// The opponent, revealed only with the result (blind format).
class RankedOpponent {
  const RankedOpponent({
    required this.name,
    required this.region,
    this.school,
    this.score = 0,
  });

  factory RankedOpponent.fromJson(Map<String, dynamic> j) => RankedOpponent(
    name: j['name'] as String? ?? 'Opponent',
    school: j['school'] as String?,
    region: j['region'] as String? ?? '',
    score: (j['score'] as num?)?.toInt() ?? 0,
  );

  final String name;
  final String? school;
  final String region;
  final int score;
}

class RankedStart {
  const RankedStart({
    this.runId = '',
    this.total = 0,
    this.seconds = 0,
    this.error,
  });

  factory RankedStart.fromJson(Map<String, dynamic> j) => RankedStart(
    runId: j['run_id'] as String? ?? '',
    total: (j['total'] as num?)?.toInt() ?? 0,
    seconds: (j['seconds'] as num?)?.toInt() ?? 0,
    error: j['error'] as String?,
  );

  final String runId;
  final int total;

  /// The whole match's time allowance.
  final int seconds;

  /// `closed`, `not_eligible` or `pool_empty`; null when found.
  final String? error;
}

class RankedStep {
  const RankedStep({
    this.question,
    this.index = 0,
    this.total = 0,
    this.timeLeft = Duration.zero,
    this.result,
    this.error,
  });

  factory RankedStep.fromJson(Map<String, dynamic> j) {
    if (j['error'] != null) return RankedStep(error: j['error'] as String);
    if (j['done'] == true) {
      return RankedStep(
        result: RankedResult.fromJson(j['result'] as Map<String, dynamic>),
      );
    }
    final q = j['question'] as Map<String, dynamic>;
    return RankedStep(
      // The answer is not sent: answerIndex stays -1.
      question: Question(
        id: q['id'] as String,
        subject: Subject.values.asNameMap()[q['subject']] ?? Subject.math,
        prompt: q['prompt'] as String,
        options: List<String>.from(q['options'] as List),
        explanation: '',
        topics: const [],
      ),
      index: (j['index'] as num).toInt(),
      total: (j['total'] as num).toInt(),
      timeLeft: Duration(milliseconds: (j['remaining_ms'] as num).toInt()),
    );
  }

  final Question? question;
  final int index;
  final int total;

  /// Until the match deadline, which the server keeps.
  final Duration timeLeft;

  /// Set when the run is over.
  final RankedResult? result;

  /// `lapsed`: the reservation ran out before Start.
  final String? error;
  bool get done => result != null;
}

/// One settled match from a run's point of view.
class RankedMatchResult {
  const RankedMatchResult({
    required this.opponent,
    required this.outcome,
    this.net,
    this.matchChange,
    this.recalcChange,
    this.ratingAfter,
  });

  factory RankedMatchResult.fromJson(Map<String, dynamic> j) {
    final r = j['rating'];
    double? n(String k) => r is Map ? (r[k] as num?)?.toDouble() : null;
    return RankedMatchResult(
      opponent: RankedOpponent.fromJson(j['opponent'] as Map<String, dynamic>),
      outcome: j['outcome'] as String? ?? 'draw',
      net: n('net'),
      matchChange: n('match'),
      recalcChange: n('recalc'),
      ratingAfter: n('rating_after'),
    );
  }

  final RankedOpponent opponent;

  /// `win`, `draw` or `loss`.
  final String outcome;

  /// Rating change, net of any recalculation it caused.
  final double? net;
  final double? matchChange;
  final double? recalcChange;
  final double? ratingAfter;
}

/// reserved/playing: not finished. pending: recorded, waiting for an
/// opponent. settled: at least one result. void: never matched (set
/// expired, or the run was unfinished); no rating change.
enum RankedStatus { reserved, playing, pending, settled, void_ }

class RankedResult {
  const RankedResult({
    required this.runId,
    required this.ladderId,
    required this.status,
    required this.score,
    required this.total,
    this.answered = 0,
    this.xp = 0,
    this.startedAt,
    this.results = const [],
  });

  factory RankedResult.fromJson(Map<String, dynamic> j) => RankedResult(
    runId: j['run_id'] as String,
    ladderId: j['ladder_id'] as String,
    startedAt: DateTime.tryParse('${j['started_at']}'),
    status: switch (j['status']) {
      'reserved' => RankedStatus.reserved,
      'playing' => RankedStatus.playing,
      'settled' => RankedStatus.settled,
      'void' => RankedStatus.void_,
      _ => RankedStatus.pending,
    },
    score: (j['score'] as num?)?.toInt() ?? 0,
    answered: (j['answered'] as num?)?.toInt() ?? 0,
    total: (j['total'] as num?)?.toInt() ?? 0,
    xp: (j['xp'] as num?)?.toInt() ?? 0,
    results: [
      for (final r in (j['results'] as List? ?? const []))
        RankedMatchResult.fromJson(r as Map<String, dynamic>),
    ],
  );

  final String runId;
  final String ladderId;
  final DateTime? startedAt;
  final RankedStatus status;

  /// Correct answers.
  final int score;
  final int answered;
  final int total;
  final int xp;
  final List<RankedMatchResult> results;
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
