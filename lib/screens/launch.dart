import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../core/catalog.dart';
import '../core/mastery.dart';
import '../core/models.dart';
import '../core/theme.dart';
import '../data/question_bank.dart';
import '../data/syllabus_topic.dart';
import '../data/exam_subjects.dart';
import '../data/study_notes.dart';
import '../games/memory_grid_game.dart';
import '../games/speed_math_game.dart';
import '../games/stone_duel_game.dart';
import '../games/trivia_game.dart';
import '../services/app_state.dart';
import '../services/backend.dart';
import 'daily_challenge_screen.dart';
import 'duel_screen.dart';
import 'note_screen.dart';
import 'practice_screen.dart';
import 'ranked_screen.dart';
import 'topics_screen.dart';

/// Every way into an activity goes through here, so each one is presented
/// consistently and counted in "recently practised".

int _freshSeed() => DateTime.now().microsecondsSinceEpoch;

void _push(BuildContext context, Widget screen) {
  Navigator.push(context, MaterialPageRoute<void>(builder: (_) => screen));
}

/// Opens an untimed, explain-as-you-go practice quiz for [s].
void openSubjectPractice(BuildContext context, Subject s) {
  AppScope.read(context).recordVisit(s.activityId);
  _push(
    context,
    PracticeScreen(
      countsAnswers: true,
      spec: ActivitySpec(
        title: s.label,
        eyebrow: 'Subject practice',
        description:
            '${s.blurb}. Untimed: every answer is explained, and '
            'wrong answers come with a study tip.',
        art: s.art,
        color: s.color,
        bestKey: s.practiceId,
        length: '$subjectQuizQuestions questions',
        rules: const [
          'Read each question carefully. Pick an answer, or type one in.',
          'There is no timer. Take the time you need.',
          'After every answer you see why it is right or wrong.',
        ],
      ),
      builder: (done, onAnswer) => TriviaGame(
        // Fresh shuffle each attempt.
        questions: pickQuestions(
          _freshSeed(),
          subjectQuizQuestions,
          subject: s,
        ),
        gameId: s.practiceId,
        title: '${s.label} practice',
        onFinished: done,
        onAnswer: onAnswer,
      ),
    ),
  );
}

/// Opens a practice quiz on one syllabus topic. Does nothing if no questions
/// test it yet (callers only offer it when some do).
void openTopicPractice(BuildContext context, SyllabusTopic topic) {
  final pool = questionsForTopic(topic.id);
  if (pool.isEmpty) return;
  // Results count as practice in the questions' own app subject, which is
  // what the server knows how to score.
  final s = pool.first.subject;
  AppScope.read(context).recordVisit(s.activityId);
  _push(
    context,
    PracticeScreen(
      countsAnswers: true,
      spec: ActivitySpec(
        title: topic.name,
        eyebrow: 'Topic practice',
        description:
            'Questions on ${topic.label}. Untimed: every answer is '
            'explained, and counts towards your mastery of this topic.',
        art: s.art,
        color: s.color,
        bestKey: s.practiceId,
        length:
            '${pool.length.clamp(1, subjectQuizQuestions)} '
            '${pool.length == 1 ? 'question' : 'questions'}',
        rules: const [
          'Read each question carefully. Pick an answer, or type one in.',
          'There is no timer. Take the time you need.',
          'After every answer you see why it is right or wrong.',
        ],
      ),
      builder: (done, onAnswer) => TriviaGame(
        questions: ([
          ...pool,
        ]..shuffle(Random(_freshSeed()))).take(subjectQuizQuestions).toList(),
        gameId: s.practiceId,
        title: '${topic.name} practice',
        onFinished: done,
        onAnswer: onAnswer,
      ),
    ),
  );
}

void openGame(BuildContext context, GameInfo g) {
  AppScope.read(context).recordVisit(g.activityId);
  _push(
    context,
    PracticeScreen(
      spec: gameSpec(g),
      builder: (done, _) => switch (g.id) {
        'speed_math' => SpeedMathGame(seed: _freshSeed(), onFinished: done),
        'memory_grid' => MemoryGridGame(seed: _freshSeed(), onFinished: done),
        _ => StoneDuelGame(seed: _freshSeed(), onFinished: done),
      },
    ),
  );
}

void openNote(BuildContext context, StudyNote note) {
  AppScope.read(context).recordVisit(noteActivityId(note.id));
  _push(context, NoteScreen(note: note));
}

void openTopics(BuildContext context, ExamSubject subject) =>
    _push(context, TopicsScreen(subject: subject));

void openDaily(BuildContext context) =>
    _push(context, const DailyChallengeScreen());

void openDuel(BuildContext context) => _push(context, const DuelScreen());

/// Completes when the student leaves the ranked match, so the caller can
/// refresh ratings and results.
Future<void> openRanked(BuildContext context, RankedLadder ladder) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => RankedScreen(ladder: ladder)),
    );

/// Opens whatever a "recently practised" id points at.
void openActivity(BuildContext context, String activityId) {
  final r = resolveActivity(activityId);
  if (r == null) return;
  switch (r.target) {
    case Subject s:
      openSubjectPractice(context, s);
    case GameInfo g:
      openGame(context, g);
    case StudyNote n:
      openNote(context, n);
  }
}

/// Display details for an activity id, or null if it no longer exists.
class ResolvedActivity {
  const ResolvedActivity({
    required this.title,
    required this.kind,
    required this.art,
    required this.color,
    required this.target,
  });

  final String title;

  /// "Subject", "Game" or "Study skills".
  final String kind;
  final ArtKind art;
  final Color color;
  final Object target;
}

ResolvedActivity? resolveActivity(String id) {
  final sep = id.indexOf(':');
  if (sep < 0) return null;
  final type = id.substring(0, sep), key = id.substring(sep + 1);
  switch (type) {
    case 'learn':
      for (final s in Subject.values) {
        if (s.name == key) {
          return ResolvedActivity(
            title: s.label,
            kind: 'Subject',
            art: s.art,
            color: s.color,
            target: s,
          );
        }
      }
    case 'game':
      final g = gameById(key);
      if (g != null) {
        return ResolvedActivity(
          title: g.title,
          kind: '${g.skill} game',
          art: g.art,
          color: g.color,
          target: g,
        );
      }
    case 'note':
      for (final n in studyNotes) {
        if (n.id == key) {
          return ResolvedActivity(
            title: n.title,
            kind: 'Study skills',
            art: ArtKind.studySkills,
            color: Brand.amber,
            target: n,
          );
        }
      }
  }
  return null;
}
