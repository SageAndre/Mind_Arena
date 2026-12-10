import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindarena/app.dart';
import 'package:mindarena/core/catalog.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/core/progress.dart';
import 'package:mindarena/core/theme.dart';
import 'package:mindarena/games/memory_grid_game.dart';
import 'package:mindarena/games/speed_math_game.dart';
import 'package:mindarena/games/stone_duel_game.dart';
import 'package:mindarena/games/trivia_game.dart';
import 'package:mindarena/data/question_bank.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:mindarena/data/study_notes.dart';
import 'package:mindarena/screens/daily_challenge_screen.dart';
import 'package:mindarena/screens/duel_screen.dart';
import 'package:mindarena/screens/launch.dart';
import 'package:mindarena/screens/note_screen.dart';
import 'package:mindarena/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state({
  Map<String, Object> prefs = const {},
  bool withProfile = true,
}) async {
  SharedPreferences.setMockInitialValues(prefs);
  final s = AppState(
    backend: MockBackend(latency: Duration.zero),
    prefs: await SharedPreferences.getInstance(),
    clock: () => DateTime(2026, 12, 9, 10),
  );
  if (withProfile) {
    await s.createProfile(
      name: 'Amina Wanjiru Otieno',
      school: 'Hilltop International Secondary School',
      region: 'Central Highlands',
      nation: 'Kenya',
      level: StudyLevel.form5,
      subjects: ['mathematics', 'english'],
    );
  }
  return s;
}

void _setSize(WidgetTester tester, Size logical) {
  tester.view.physicalSize = logical * 2;
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

void main() {
  group('progress', () {
    test('longest streak counts consecutive days only', () {
      expect(longestStreak(const []), 0);
      expect(
        longestStreak(const [
          '2026-12-01', '2026-12-02', '2026-12-03', // 3
          '2026-12-05', '2026-12-06', // 2
        ]),
        3,
      );
      // Across a month boundary and unsorted input.
      expect(
        longestStreak(const ['2026-12-01', '2026-11-30', '2026-11-29']),
        3,
      );
    });

    test('achievements derive from profile data', () {
      final p = PlayerProfile(
        name: 'A',
        school: 'S',
        region: 'R',
        nation: 'N',
        dailyScores: {'2026-12-08': 900, '2026-12-09': 1000, '2026-12-10': 50},
        duelsWon: 1,
        duelsPlayed: 3,
      );
      final a = {for (final x in achievementsFor(p, notesTotal: 6)) x.id: x};
      expect(a['first-daily']!.earned, isTrue);
      expect(a['streak-3']!.earned, isTrue);
      expect(a['streak-7']!.progress, 3);
      expect(a['first-win']!.earned, isTrue);
      expect(a['ten-wins']!.earned, isFalse);
      expect(a['scholar']!.earned, isFalse);
    });

    test('skill fractions only exist where a max score is known', () {
      final p = PlayerProfile(
        name: 'A',
        school: 'S',
        region: 'R',
        nation: 'N',
        bestScores: {'speed_math': 900, 'memory_grid': 750},
      );
      final s = {for (final x in skillStatsFor(p)) x.source: x};
      expect(s['Speed Maths']!.fraction, isNull, reason: 'uncapped');
      expect(s['Memory Grid']!.fraction, 750 / memoryGridMaxScore);
      expect(s['Stone Duel']!.value, isNull);
      expect(s['Quiz accuracy']!.value, isNull);
    });

    test('max scores match the game rules', () {
      expect(memoryGridMaxScore, 1500);
      expect(stoneDuelMaxScore, 1050);
    });
  });

  group('preferences', () {
    test('theme mode persists and reset keeps it', () async {
      final s = await _state();
      expect(s.themeMode, ThemeMode.system);
      await s.setThemeMode(ThemeMode.dark);
      final reloaded = AppState(
        backend: MockBackend(latency: Duration.zero),
        prefs: s.prefs,
      );
      expect(reloaded.themeMode, ThemeMode.dark);
      await reloaded.resetProgress();
      expect(reloaded.themeMode, ThemeMode.dark);
    });

    test(
      'recent activities are de-duplicated, capped and cleared on reset',
      () async {
        final s = await _state();
        for (final id in ['a', 'b', 'c', 'a', 'd', 'e', 'f', 'g']) {
          await s.recordVisit(id);
        }
        expect(s.recentActivities, ['g', 'f', 'e', 'd', 'a', 'c']);
        await s.resetProgress();
        expect(s.recentActivities, isEmpty);
      },
    );

    // Only additions (level, subjects); older saved profiles still load.
    test('profile JSON format only gains fields', () async {
      final s = await _state();
      expect(s.profile.toJson().keys.toSet(), {
        'name',
        'school',
        'region',
        'nation',
        'level',
        'subjects',
        'xp',
        'streak',
        'lastDailyDay',
        'dailyScores',
        'bestScores',
        'questionsAnswered',
        'questionsCorrect',
        'duelsWon',
        'duelsPlayed',
        'notesRead',
      });
    });
  });

  // Layout sweep: every tab, both themes, smallest common phone and a tablet.
  // Overflows surface as test exceptions, which fail the test.
  for (final mode in [ThemeMode.light, ThemeMode.dark]) {
    for (final size in const [Size(320, 640), Size(1024, 1366)]) {
      testWidgets('all tabs render: ${mode.name} ${size.width.toInt()}w', (
        tester,
      ) async {
        _setSize(tester, size);
        // Real async: the mock backend uses timers, which fake time in
        // testWidgets would never fire.
        final state = (await tester.runAsync(() async {
          final s = await _state(prefs: {'settings.themeMode': mode.name});
          // Give the profile history so filled-in layouts are exercised.
          await s.completeDaily(1840);
          await s.recordPractice('speed_math', 1234);
          await s.recordPractice('learn_math', 400);
          await s.recordDuel(won: true);
          await s.recordVisit('learn:math');
          await s.recordVisit('game:speed_math');
          await s.recordVisit('note:active-recall');
          // Let queued results reach the (mock) server before the UI runs
          // on fake time.
          await s.syncWithServer();
          return s;
        }))!;

        await tester.pumpWidget(MindArenaApp(state: state));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('startDaily')),
          findsNothing,
          reason: 'daily already played',
        );

        for (final tab in ['Learn', 'Arena', 'Ranks', 'Profile', 'Home']) {
          await tester.tap(find.byKey(ValueKey('nav-$tab')));
          await tester.pumpAndSettle();
          // Scroll to the bottom to build every section.
          for (var i = 0; i < 4; i++) {
            await tester.fling(
              find.byType(Scrollable).first,
              const Offset(0, -3000),
              3000,
            );
            await tester.pumpAndSettle();
          }
        }
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('appearance setting switches the theme', (tester) async {
    _setSize(tester, const Size(412, 915));
    final state = (await tester.runAsync(
      () => _state(prefs: {'settings.themeMode': 'light'}),
    ))!;
    await tester.pumpWidget(MindArenaApp(state: state));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('nav-Profile')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Appearance'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Appearance'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(state.themeMode, ThemeMode.dark);
    final ctx = tester.element(find.byKey(const ValueKey('nav-Profile')));
    expect(ctx.arena.isDark, isTrue);
  });

  // Every game and the quiz at a small phone size in both themes.
  for (final dark in [false, true]) {
    testWidgets('games render on a small phone (dark: $dark)', (tester) async {
      _setSize(tester, const Size(320, 568));
      final games = <Widget>[
        TriviaGame(
          questions: pickQuestions(1, 2),
          perQuestion: const Duration(seconds: 20),
          onFinished: (_) {},
        ),
        SpeedMathGame(seed: 1, onFinished: (_) {}),
        MemoryGridGame(seed: 1, onFinished: (_) {}),
        StoneDuelGame(seed: 1, onFinished: (_) {}),
      ];
      for (final g in games) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildArenaTheme(dark ? Brightness.dark : Brightness.light),
            home: Scaffold(body: g),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull, reason: '${g.runtimeType}');
      }
      // Answer a quiz question to render the explanation panel.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildArenaTheme(dark ? Brightness.dark : Brightness.light),
          home: Scaffold(
            body: TriviaGame(
              questions: pickQuestions(2, 2),
              onFinished: (_) {},
            ),
          ),
        ),
      );
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      expect(find.text('Next question'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('results view shows level-up and survives small screens', (
    tester,
  ) async {
    _setSize(tester, const Size(320, 568));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildArenaTheme(Brightness.light),
        home: Scaffold(
          body: ResultsView(
            eyebrow: 'Speed Maths · complete',
            title: '24 solved, 3 missed',
            score: 1320,
            art: ArtKind.speedMath,
            color: Brand.coral,
            badges: const ['New personal best'],
            stats: const [
              ResultStat('Previous best', '980'),
              ResultStat('Personal best', '1320'),
            ],
            reward: const XpReward(before: 950, after: 1082),
            lessons: const ['Accuracy beats speed.'],
            primaryLabel: 'Play again',
            onPrimary: () {},
            secondaryLabel: 'Done',
            onSecondary: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('LEVEL UP'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('LEVEL UP'), findsOneWidget);
    expect(find.text('+132 XP'), findsOneWidget);
    expect(find.text('1320'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testWidgets('activity screens render on a small phone (dark: $dark)', (
      tester,
    ) async {
      _setSize(tester, const Size(320, 568));
      final state = (await tester.runAsync(
        () => _state(prefs: {'settings.themeMode': dark ? 'dark' : 'light'}),
      ))!;
      await tester.pumpWidget(MindArenaApp(state: state));
      await tester.pumpAndSettle();
      final ctx = tester.element(find.byKey(const ValueKey('nav-Home')));

      Future<void> visit(void Function() open) async {
        open();
        await tester.pumpAndSettle();
        await tester.fling(
          find.byType(Scrollable).last,
          const Offset(0, -3000),
          3000,
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        Navigator.of(ctx).popUntil((r) => r.isFirst);
        await tester.pumpAndSettle();
      }

      for (final g in practiceGames) {
        await visit(() => openGame(ctx, g));
      }
      await visit(() => openSubjectPractice(ctx, Subject.history));
      await visit(
        () => Navigator.of(ctx).push(
          MaterialPageRoute<void>(
            builder: (_) => NoteScreen(note: studyNotes[2]),
          ),
        ),
      );
      await visit(
        () => Navigator.of(ctx).push(
          MaterialPageRoute<void>(builder: (_) => const DailyChallengeScreen()),
        ),
      );
      expect(state.recentActivities.first, 'learn:history');

      // Duel: matchmaking, then the first question.
      Navigator.of(ctx)
          .push(MaterialPageRoute<void>(builder: (_) => const DuelScreen()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Finding an opponent…'), findsOneWidget);
      expect(find.textContaining('simulated'), findsOneWidget);
      // Matchmaking takes a random 1.5–3.5 s, then 2 s on the VS screen.
      var sawMatch = false;
      for (var i = 0; i < 80 && find.text('Q1/5').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(milliseconds: 100));
        sawMatch |= find.text('Simulated opponent').evaluate().isNotEmpty;
      }
      expect(sawMatch, isTrue, reason: 'opponent labelled as simulated');
      expect(find.text('Q1/5'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Leave the page so pending duel timers are cleaned up.
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 20));
    });
  }
}
