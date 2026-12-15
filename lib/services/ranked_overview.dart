import '../core/models.dart';
import 'backend.dart';

/// The student's ranked ladders and recent runs, as last loaded. Play,
/// Ranks and Profile all read this one copy.
class RankedOverview {
  const RankedOverview({this.ladders = const [], this.runs = const []});

  final List<RankedLadder> ladders;

  /// Newest first.
  final List<RankedResult> runs;

  /// The All-rounder ladder, whose rating is the Overall rating.
  RankedLadder? get overall =>
      ladders.where((l) => l.subject == null).firstOrNull;

  /// One subject's Specialist ladder, or null when it has none yet.
  RankedLadder? specialist(Subject s) =>
      ladders.where((l) => l.subject == s).firstOrNull;

  /// The Specialist ladders a student taking [mine] can play now.
  List<RankedLadder> playable(Iterable<Subject> mine) => [
    for (final s in mine)
      if (specialist(s) case final l? when l.playable) l,
  ];

  /// Whether a student taking [mine] can play any ranked match now.
  bool isOpen(Iterable<Subject> mine) =>
      (overall?.playable ?? false) || playable(mine).isNotEmpty;

  RankedRecord get record => RankedRecord.of(runs);

  /// Rating points won or lost on [ladderId] in runs started since [since].
  int changeSince(String ladderId, DateTime since) {
    var sum = 0.0;
    for (final r in runs) {
      if (r.ladderId != ladderId || r.status != RankedStatus.settled) continue;
      if (r.startedAt?.toLocal().isBefore(since) ?? true) continue;
      for (final m in r.results) {
        sum += m.net ?? 0;
      }
    }
    return sum.round();
  }
}

/// Wins, losses and draws from settled ranked matches only. Practice duels
/// are kept in the profile and never reach this.
class RankedRecord {
  const RankedRecord({
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.waiting = 0,
  });

  factory RankedRecord.of(Iterable<RankedResult> runs) {
    var wins = 0, losses = 0, draws = 0, waiting = 0;
    for (final r in runs) {
      switch (r.status) {
        case RankedStatus.settled:
          // One recorded run can meet several opponents.
          for (final m in r.results) {
            switch (m.outcome) {
              case 'win':
                wins++;
              case 'loss':
                losses++;
              default:
                draws++;
            }
          }
        case RankedStatus.pending:
          waiting++;
        case RankedStatus.playing || RankedStatus.reserved:
          // Finished by the student, not settled by the server yet.
          if (r.total > 0 && r.answered >= r.total) waiting++;
        case RankedStatus.void_:
          break;
      }
    }
    return RankedRecord(
      wins: wins,
      losses: losses,
      draws: draws,
      waiting: waiting,
    );
  }

  final int wins;
  final int losses;
  final int draws;

  /// Runs played whose result hasn't arrived.
  final int waiting;

  int get played => wins + losses + draws;

  /// Whole percent, or null before the first settled match.
  int? get winRate => played == 0 ? null : (wins / played * 100).round();
}
