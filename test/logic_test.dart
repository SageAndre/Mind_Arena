import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindarena/core/daily.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/data/question_bank.dart';
import 'package:mindarena/games/speed_math_game.dart';
import 'package:mindarena/games/stone_duel_game.dart';
import 'package:mindarena/screens/duel_screen.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('question bank', () {
    test('every question is well-formed', () {
      final ids = <String>{};
      for (final q in questionBank) {
        expect(ids.add(q.id), isTrue, reason: 'duplicate id ${q.id}');
        expect(q.options.length, 4, reason: q.id);
        expect(q.answerIndex, inInclusiveRange(0, 3), reason: q.id);
        expect(q.options.toSet().length, 4, reason: '${q.id} duplicate option');
        expect(q.explanation, isNotEmpty);
      }
      // The hand-written set all have study tips; the syllabus set may not.
      expect(starterQuestions.every((q) => q.tip.isNotEmpty), isTrue);
    });

    test('daily picks are deterministic per seed', () {
      expect(
        pickQuestions(20261209, 5).map((q) => q.id),
        pickQuestions(20261209, 5).map((q) => q.id),
      );
      expect(dailyPlan(20261209).map((r) => r.title).toList(), hasLength(3));
    });

    test('subject filter', () {
      final qs = pickQuestions(1, 3, subject: Subject.science);
      expect(qs.every((q) => q.subject == Subject.science), isTrue);
    });
  });

  group('Stone Duel rules', () {
    test('multiples of 4 are losing positions', () {
      expect(StoneDuelRules.isLosingPosition(8), isTrue);
      expect(StoneDuelRules.winningMove(8), isNull);
      expect(StoneDuelRules.winningMove(10), 2);
    });

    test('starting pile is always winnable for the first player', () {
      final rng = Random(3);
      for (var i = 0; i < 200; i++) {
        expect(
          StoneDuelRules.isLosingPosition(StoneDuelRules.startingPile(rng)),
          isFalse,
        );
      }
    });

    test('perfect AI never takes more stones than exist', () {
      final rng = Random(5);
      for (var pile = 1; pile <= 30; pile++) {
        final m = StoneDuelRules.aiMove(pile, 0.5, rng);
        expect(m, inInclusiveRange(1, min(3, pile)));
      }
    });
  });

  test('speed maths problems contain the answer exactly once', () {
    final rng = Random(9);
    for (var level = 0; level < 8; level++) {
      for (var i = 0; i < 50; i++) {
        final p = MathProblem.generate(rng, level);
        expect(p.options.where((o) => o == p.answer).length, 1);
        expect(p.options.toSet().length, 4);
        expect(p.options.every((o) => o >= 0), isTrue);
      }
    }
  });

  test('duel scoring rewards speed', () {
    expect(DuelScreen.points(correct: false, elapsedMs: 100), 0);
    expect(DuelScreen.points(correct: true, elapsedMs: 0), 150);
    expect(DuelScreen.points(correct: true, elapsedMs: 15000), 100);
  });

  group('AppState', () {
    late DateTime now;
    late AppState app;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      now = DateTime(2026, 12, 9, 10);
      app = AppState(
        backend: MockBackend(latency: Duration.zero),
        prefs: await SharedPreferences.getInstance(),
        clock: () => now,
      );
      await app.createProfile(
        name: 'Test Student',
        school: 'Hilltop High',
        region: 'Central',
        nation: 'Kenya',
        level: StudyLevel.form5,
        subjects: ['mathematics', 'english'],
      );
    });

    test('streak grows on consecutive days and resets after a gap', () async {
      await app.completeDaily(900);
      expect(app.currentStreak, 1);
      expect(app.profile.xp, Xp.forDaily(900));

      // Second attempt the same day is ignored.
      await app.completeDaily(3000);
      expect(app.todayScore, 900);

      now = now.add(const Duration(days: 1));
      expect(app.playedDailyToday, isFalse);
      await app.completeDaily(1200);
      expect(app.currentStreak, 2);

      now = now.add(const Duration(days: 2));
      expect(app.currentStreak, 0, reason: 'missed a day');
      await app.completeDaily(500);
      expect(app.currentStreak, 1);
    });

    test('profile persists across restarts', () async {
      await app.recordPractice('speed_math', 700);
      final reloaded = AppState(
        backend: MockBackend(latency: Duration.zero),
        prefs: await SharedPreferences.getInstance(),
        clock: () => now,
      );
      expect(reloaded.isOnboarded, isTrue);
      expect(reloaded.profile.bestScores['speed_math'], 700);
      expect(reloaded.profile.school, 'Hilltop High');
    });

    test('leaderboards are scoped and include me', () async {
      await app.completeDaily(2500);
      final b = app.backend;
      Future<List<String>> schools(LeaderboardScope s) async =>
          (await b.leaderboard(
            me: app.profile,
            scope: s,
            period: LeaderboardPeriod.today,
            day: app.today,
          )).map((e) => e.school).toList();

      final school = await schools(LeaderboardScope.school);
      expect(school.every((s) => s == 'Hilltop High'), isTrue);

      final nation = await b.leaderboard(
        me: app.profile,
        scope: LeaderboardScope.nation,
        period: LeaderboardPeriod.today,
        day: app.today,
      );
      expect(nation.length, greaterThan(school.length));
      expect(nation.where((e) => e.isMe).single.score, 2500);
      for (var i = 1; i < nation.length; i++) {
        expect(nation[i - 1].score, greaterThanOrEqualTo(nation[i].score));
      }
    });
  });
}
