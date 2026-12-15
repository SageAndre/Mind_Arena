import 'package:material_ui/material_ui.dart';

import '../games/memory_grid_game.dart';
import '../games/stone_duel_game.dart';
import 'models.dart';
import 'theme.dart';

/// Which original illustration to draw (see `widgets/art.dart`).
enum ArtKind {
  math,
  science,
  english,
  geography,
  history,
  chemistry,
  physics,
  biology,
  health,
  computing,
  commerce,
  accounting,
  business,
  speedMath,
  memoryGrid,
  stoneDuel,
  liveDuel,
  quiz,
  daily,
  studySkills,
  brand,
}

/// Presentation details for the practice games. The game rules themselves
/// stay in `lib/games/`.
class GameInfo {
  const GameInfo({
    required this.id,
    required this.title,
    required this.skill,
    required this.tagline,
    required this.rules,
    required this.length,
    required this.color,
    required this.art,
    this.maxScore,
  });

  /// Matches the `gameId` the game reports, so personal bests line up.
  final String id;
  final String title;

  /// The cognitive skill the game trains.
  final String skill;
  final String tagline;
  final List<String> rules;
  final String length;
  final Color color;
  final ArtKind art;

  /// Highest possible score, when the rules cap it. Null when uncapped.
  final int? maxScore;

  String get activityId => 'game:$id';
}

/// Memory Grid: 5 rounds, tiles grow from 3 to 7 when every round is perfect.
const int memoryGridMaxScore =
    MemoryGridGame.pointsPerTile * (3 + 4 + 5 + 6 + 7) +
    MemoryGridGame.perfectBonus * 5;

/// Stone Duel: 3 rounds, all won.
const int stoneDuelMaxScore =
    3 * StoneDuelGame.pointsPerWin + 3 * StoneDuelGame.pointsPerRound;

const speedMathInfo = GameInfo(
  id: 'speed_math',
  title: 'Speed Maths',
  skill: 'Speed',
  tagline: 'Quick-fire arithmetic against the clock',
  rules: [
    'Solve as many sums as you can in 45 seconds.',
    'Correct answers in a row build a combo, worth up to ×6.',
    'A wrong answer resets your combo, so check before you tap.',
  ],
  length: '45 sec',
  color: Brand.coral,
  art: ArtKind.speedMath,
);

const memoryGridInfo = GameInfo(
  id: 'memory_grid',
  title: 'Memory Grid',
  skill: 'Memory',
  tagline: 'Hold a pattern in mind, then rebuild it',
  rules: [
    'Some tiles light up for a moment. Memorise them.',
    'Tap every tile you saw. Each perfect round adds a tile.',
    'You have 2 lives. A wrong tap costs one.',
  ],
  length: '5 rounds',
  color: Brand.teal,
  art: ArtKind.memoryGrid,
  maxScore: memoryGridMaxScore,
);

const stoneDuelInfo = GameInfo(
  id: 'stone_duel',
  title: 'Stone Duel',
  skill: 'Strategy',
  tagline: 'Outthink the Arena AI, one move at a time',
  rules: [
    'You and the AI take turns removing 1, 2 or 3 stones.',
    'Whoever takes the last stone wins the round.',
    'Best of 3 rounds. Look for the pattern.',
  ],
  length: '3 rounds',
  color: Brand.amber,
  art: ArtKind.stoneDuel,
  maxScore: stoneDuelMaxScore,
);

const practiceGames = [speedMathInfo, memoryGridInfo, stoneDuelInfo];

GameInfo? gameById(String id) {
  for (final g in practiceGames) {
    if (g.id == id) return g;
  }
  return null;
}

extension SubjectStyle on Subject {
  Color get color => Color(colorValue);

  ArtKind get art => switch (this) {
    Subject.math => ArtKind.math,
    Subject.science => ArtKind.science,
    Subject.english => ArtKind.english,
    Subject.geography => ArtKind.geography,
    Subject.history => ArtKind.history,
    Subject.scienceSingle => ArtKind.science,
    Subject.chemistry => ArtKind.chemistry,
    Subject.physics => ArtKind.physics,
    Subject.biology => ArtKind.biology,
    Subject.socialBiology => ArtKind.health,
    Subject.computerStudies => ArtKind.computing,
    Subject.commerce => ArtKind.commerce,
    Subject.accounting => ArtKind.accounting,
    Subject.businessStudies => ArtKind.business,
  };

  /// A name that fits chips and small cards.
  String get shortLabel => switch (this) {
    Subject.math => 'Maths',
    Subject.english => 'English',
    Subject.science || Subject.scienceSingle => 'Science',
    Subject.socialBiology => 'Social Biology',
    _ => label,
  };

  String get blurb => switch (this) {
    Subject.math => 'Numbers, algebra and shapes',
    Subject.science => 'Biology, chemistry and physics',
    Subject.english => 'Grammar, meaning and writing',
    Subject.geography => 'Places, maps and our planet',
    Subject.history => 'Government, citizenship and history',
    Subject.scienceSingle => 'Physics, chemistry and biology in one award',
    Subject.chemistry => 'Matter, reactions and carbon chemistry',
    Subject.physics => 'Forces, energy, waves and electricity',
    Subject.biology => 'Cells, life processes and ecology',
    Subject.socialBiology => 'The body, health and disease',
    Subject.computerStudies => 'Hardware, programming and systems',
    Subject.commerce => 'Trade, banking, insurance and transport',
    Subject.accounting => 'Double entry, statements and ratios',
    Subject.businessStudies => 'Running, staffing and marketing a business',
  };

  /// Key used for this subject's best score in [PlayerProfile.bestScores].
  String get practiceId => 'learn_$name';
  String get activityId => 'learn:$name';
}

/// Subject quizzes are 5 untimed questions at 100 points each.
const int subjectQuizQuestions = 5;
const int subjectQuizMaxScore = 500;

/// Activity ids for the "recently practised" list.
String noteActivityId(String noteId) => 'note:$noteId';
