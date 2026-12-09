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

  /// Publishes the player's public details (name, school, region, nation,
  /// XP) so they appear on the boards. Safe to call often.
  Future<void> syncProfile(PlayerProfile me);

  /// Removes everything the server holds about this player. Used when the
  /// player resets their progress on this device.
  Future<void> deletePlayer();

  /// Records the player's Daily Challenge score for [day].
  Future<void> submitDailyScore(PlayerProfile me, String day, int score);

  /// Ranked entries for the given scope/period, highest score first. The
  /// current player is included (with [LeaderboardEntry.isMe]) if they have
  /// a score.
  Future<List<LeaderboardEntry>> leaderboard({
    required PlayerProfile me,
    required LeaderboardScope scope,
    required LeaderboardPeriod period,
    required String day,
  });

  /// Matchmaking for a live 1v1 duel.
  Future<DuelConnection> findDuel(PlayerProfile me);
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
