import 'package:material_ui/material_ui.dart';

import '../data/exam_subjects.dart';
import 'catalog.dart';
import 'models.dart';
import 'theme.dart';

/// Read-only views over [PlayerProfile]. Everything here is derived from data
/// the app already stores, so nothing new is persisted.

/// The longest run of consecutive days in [days] (yyyy-mm-dd keys).
int longestStreak(Iterable<String> days) {
  // Parse as UTC so daylight-saving changes don't break day differences.
  final sorted = days.map((k) => DateTime.parse('${k}T00:00:00Z')).toList()
    ..sort();
  var best = 0, run = 0;
  DateTime? prev;
  for (final d in sorted) {
    run = (prev != null && d.difference(prev).inDays == 1) ? run + 1 : 1;
    if (run > best) best = run;
    prev = d;
  }
  return best;
}

/// The last [count] days ending at [today], oldest first, with the Daily
/// Challenge score for each (null when not played).
List<(DateTime, int?)> recentDailyHistory(
  PlayerProfile p,
  DateTime today,
  int count,
) {
  final base = DateTime(today.year, today.month, today.day);
  return [
    for (var i = count - 1; i >= 0; i--)
      () {
        final d = base.subtract(Duration(days: i));
        return (d, p.dailyScores[dayKey(d)]);
      }(),
  ];
}

class Achievement {
  const Achievement({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.progress,
    required this.target,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final int progress;
  final int target;

  bool get earned => progress >= target;
  double get fraction => (progress / target).clamp(0, 1).toDouble();
}

/// Milestones computed from the profile. [notesTotal] is the number of study
/// notes in the app.
List<Achievement> achievementsFor(PlayerProfile p, {required int notesTotal}) {
  final longest = longestStreak(p.dailyScores.keys);
  // "Every subject" means the student's own subjects that have quizzes.
  final mine = practiceSubjectsFor(p.subjects);
  final subjects = mine.isEmpty ? Subject.general : mine;
  final subjectsScored = subjects
      .where((s) => (p.bestScores[s.practiceId] ?? 0) > 0)
      .length;
  final sharpProgress = p.questionsAnswered >= 20 && p.accuracy >= 0.8 ? 1 : 0;
  return [
    Achievement(
      id: 'first-daily',
      title: 'First Steps',
      description: 'Complete your first Daily Challenge',
      icon: Icons.flag_rounded,
      color: Brand.indigo,
      progress: p.dailyScores.length.clamp(0, 1),
      target: 1,
    ),
    Achievement(
      id: 'streak-3',
      title: 'Warming Up',
      description: 'Train 3 days in a row',
      icon: Icons.local_fire_department_rounded,
      color: Brand.coral,
      progress: longest.clamp(0, 3),
      target: 3,
    ),
    Achievement(
      id: 'streak-7',
      title: 'Unstoppable',
      description: 'Train 7 days in a row',
      icon: Icons.whatshot_rounded,
      color: Brand.coral,
      progress: longest.clamp(0, 7),
      target: 7,
    ),
    Achievement(
      id: 'all-subjects',
      title: 'All-Rounder',
      description: 'Score in the quiz of every subject you take',
      icon: Icons.auto_awesome_rounded,
      color: Brand.teal,
      progress: subjectsScored,
      target: subjects.length,
    ),
    Achievement(
      id: 'sharp',
      title: 'Sharp Mind',
      description: '80% accuracy over 20+ answers',
      icon: Icons.track_changes_rounded,
      color: Brand.teal,
      progress: sharpProgress,
      target: 1,
    ),
    Achievement(
      id: 'scholar',
      title: 'Scholar',
      description: 'Read every study-skills guide',
      icon: Icons.menu_book_rounded,
      color: Brand.amber,
      progress: p.notesRead.length.clamp(0, notesTotal),
      target: notesTotal,
    ),
    Achievement(
      id: 'first-win',
      title: 'Duellist',
      description: 'Win a Live Duel',
      icon: Icons.bolt_rounded,
      color: Brand.indigo,
      progress: p.duelsWon.clamp(0, 1),
      target: 1,
    ),
    Achievement(
      id: 'ten-wins',
      title: 'Champion',
      description: 'Win 10 Live Duels',
      icon: Icons.emoji_events_rounded,
      color: Brand.amber,
      progress: p.duelsWon.clamp(0, 10),
      target: 10,
    ),
    Achievement(
      id: 'level-5',
      title: 'Rising Mind',
      description: 'Reach level 5',
      icon: Icons.trending_up_rounded,
      color: Brand.indigo,
      progress: p.xpLevel.clamp(0, 5),
      target: 5,
    ),
  ];
}

/// One row of the cognitive-skills overview. [fraction] is only set when the
/// game has a known maximum score, so no percentage is invented.
class SkillStat {
  const SkillStat({
    required this.label,
    required this.source,
    required this.color,
    required this.value,
    this.fraction,
  });

  final String label;

  /// What the number comes from, shown to the player.
  final String source;
  final Color color;

  /// Display value, or null when the player has no data yet.
  final String? value;
  final double? fraction;
}

List<SkillStat> skillStatsFor(PlayerProfile p) {
  SkillStat game(GameInfo g) {
    final best = p.bestScores[g.id];
    return SkillStat(
      label: g.skill,
      source: g.title,
      color: g.color,
      value: best?.toString(),
      fraction: best == null || g.maxScore == null ? null : best / g.maxScore!,
    );
  }

  return [
    SkillStat(
      label: 'Knowledge',
      source: 'Quiz accuracy',
      color: Brand.indigo,
      value: p.questionsAnswered == 0 ? null : '${(p.accuracy * 100).round()}%',
      fraction: p.questionsAnswered == 0 ? null : p.accuracy,
    ),
    game(memoryGridInfo),
    game(speedMathInfo),
    game(stoneDuelInfo),
  ];
}
