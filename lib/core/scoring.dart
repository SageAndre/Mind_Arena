// Scoring rules. The server (`submit_activity` in supabase/schema.sql) is the
// authority; these mirror it so the phone can show rewards instantly and the
// offline preview behaves the same. Change both together.

/// XP rewards. XP is lifetime progress (levels) and never resets.
abstract final class Xp {
  static int forDaily(int score) => score ~/ 3;
  static int forPractice(int score) => score ~/ 10;
  static const noteRead = 25;
  static const duelWin = 150;
  static const duelLoss = 50;

  /// Most XP a student can earn per day from each repeatable source.
  static const practiceDailyCap = 600;
  static const duelDailyCap = 900;
}

/// Weekly points fill the school, region and national boards and reset
/// every Friday at 00:00 Botswana time.
abstract final class Points {
  static int forDaily(int score) => score ~/ 10;
  static int forPractice(int score) => score ~/ 50;

  /// Duels against simulated opponents earn XP but no ranked points.
  static const simulatedDuel = 0;

  static const practiceDailyCap = 150;
}

/// First day (a Friday) of the points week containing [day].
DateTime weekStart(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  // DateTime.friday == 5; days since the most recent Friday.
  return d.subtract(Duration(days: (d.weekday - DateTime.friday + 7) % 7));
}
