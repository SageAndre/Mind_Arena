import 'package:material_ui/material_ui.dart';

import '../data/question_bank.dart';
import '../games/memory_grid_game.dart';
import '../games/speed_math_game.dart';
import '../games/stone_duel_game.dart';
import '../games/trivia_game.dart';
import '../widgets/common.dart';
import 'models.dart';

enum RoundKind { trivia, miniGame, strategy }

/// One round of a Daily Challenge.
class DailyRound {
  const DailyRound({
    required this.kind,
    required this.title,
    required this.description,
    required this.icon,
    required this.build,
  });

  final RoundKind kind;
  final String title;
  final String description;
  final IconData icon;
  final Widget Function(GameFinished onFinished, AnswerRecorded? onAnswer)
  build;
}

/// Today's challenge is the same for every player, because everything is
/// derived from the date seed. That keeps leaderboards fair.
List<DailyRound> dailyPlan(int seed) {
  final questions = pickQuestions(seed, 5, multipleChoiceOnly: true);
  final mini = seed.isEven
      ? DailyRound(
          kind: RoundKind.miniGame,
          title: 'Speed Maths',
          description: '45 seconds of quick-fire arithmetic',
          icon: Icons.calculate_rounded,
          build: (done, _) => SpeedMathGame(seed: seed, onFinished: done),
        )
      : DailyRound(
          kind: RoundKind.miniGame,
          title: 'Memory Grid',
          description: 'Memorise and recall the lit tiles',
          icon: Icons.grid_view_rounded,
          build: (done, _) => MemoryGridGame(seed: seed, onFinished: done),
        );
  return [
    DailyRound(
      kind: RoundKind.trivia,
      title: 'Knowledge Sprint',
      description: '5 mixed-subject questions, 20 s each',
      icon: Icons.quiz_rounded,
      build: (done, onAnswer) => TriviaGame(
        questions: questions,
        perQuestion: const Duration(seconds: 20),
        gameId: 'daily_trivia',
        title: 'Knowledge Sprint',
        onFinished: done,
        onAnswer: onAnswer,
      ),
    ),
    mini,
    DailyRound(
      kind: RoundKind.strategy,
      title: 'Stone Duel',
      description: 'Outwit the Arena AI in a best-of-3 strategy duel',
      icon: Icons.psychology_rounded,
      build: (done, _) =>
          StoneDuelGame(seed: seed, aiSkill: 0.8, onFinished: done),
    ),
  ];
}

/// Subject of the day for the practice shortcut, rotating through the
/// student's own subjects ([mine]), or through all of them if none have
/// questions yet.
Subject subjectOfTheDay(int seed, {List<Subject> mine = const []}) {
  final from = mine.isEmpty ? Subject.values : mine;
  return from[seed % from.length];
}
