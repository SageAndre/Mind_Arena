import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindarena/app.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/games/stone_duel_game.dart';
import 'package:mindarena/games/trivia_game.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:mindarena/widgets/common.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<AppState> _state() async {
  SharedPreferences.setMockInitialValues({});
  return AppState(
    backend: MockBackend(latency: Duration.zero),
    prefs: await SharedPreferences.getInstance(),
  );
}

void main() {
  Future<void> tapText(WidgetTester tester, String text) async {
    final f = find.text(text);
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    final f = find.byKey(key);
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  void phone(WidgetTester tester) {
    // Typical phone screen: 412 x 915 logical pixels.
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('sign-up at a school leads to the home screen', (tester) async {
    phone(tester);
    final state = await _state();
    await tester.pumpWidget(MindArenaApp(state: state));
    expect(find.text('STEP 1 OF 3'), findsOneWidget);

    // Step 1: nickname and level are required.
    await tapText(tester, 'Continue');
    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Choose your level'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('name')), 'Amina Otieno');
    await tapKey(tester, const Key('level-form5'));
    await tapText(tester, 'Continue');
    expect(find.text('STEP 2 OF 3'), findsOneWidget);

    String fieldText(String key) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;

    // Step 2: type part of the school name and pick the suggestion.
    await tapText(tester, 'Continue');
    expect(find.text('Choose your school'), findsOneWidget);
    final school = find.byKey(const Key('school'));
    await tester.tap(school);
    await tester.enterText(school, 'swan');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('centre-BW800')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('centre-BW801')));
    await tester.pumpAndSettle();
    expect(fieldText('school'), 'Swaneng Hill School');
    expect(fieldText('region'), 'Central');
    expect(fieldText('nation'), 'Botswana');

    // Editing the name away from the centre clears the auto-filled fields;
    // typing a full centre name selects it again.
    await tester.enterText(school, 'Swaneng Hill');
    await tester.pump();
    expect(fieldText('region'), isEmpty);
    expect(fieldText('nation'), isEmpty);
    await tester.enterText(school, 'swaneng hill school');
    await tester.pump();
    expect(fieldText('region'), 'Central');
    await tester.enterText(school, 'Swaneng Hill School');
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');
    expect(find.text('STEP 3 OF 3'), findsOneWidget);

    // Back keeps what was entered.
    await tapText(tester, 'Back');
    expect(fieldText('school'), 'Swaneng Hill School');
    await tapText(tester, 'Continue');

    // Step 3: at least one subject.
    await tapText(tester, 'Enter the Arena');
    expect(find.text('Choose at least one subject'), findsOneWidget);
    await tapKey(tester, const Key('subject-mathematics'));
    await tapKey(tester, const Key('subject-chemistry'));
    expect(find.text('2 subjects chosen'), findsOneWidget);
    await tapText(tester, 'Enter the Arena');

    // The app opens on Play.
    expect(find.text('Hi, Amina'), findsOneWidget);
    expect(find.byKey(const Key('startDaily')), findsOneWidget);
    final p = state.profile;
    expect(p.school, 'Swaneng Hill School');
    expect(p.region, 'Central');
    expect(p.nation, 'Botswana');
    expect(p.level, StudyLevel.form5);
    expect(p.subjects, ['mathematics', 'chemistry']);
  });

  testWidgets('independent learners pick a region instead', (tester) async {
    phone(tester);
    final state = await _state();
    await tester.pumpWidget(MindArenaApp(state: state));

    await tester.enterText(find.byKey(const Key('name')), 'Kabelo');
    await tapKey(tester, const Key('level-retake'));
    await tapText(tester, 'Continue');
    await tapText(tester, 'Independent');
    expect(find.byKey(const Key('school')), findsNothing);

    await tapText(tester, 'Continue');
    expect(find.text('Choose your region'), findsOneWidget);
    await tapKey(tester, const Key('regionPicker'));
    await tester.tap(find.text('Kweneng').last);
    await tester.pumpAndSettle();
    await tapText(tester, 'Continue');
    await tapKey(tester, const Key('subject-english'));
    await tapText(tester, 'Enter the Arena');

    final p = state.profile;
    expect(p.hasSchool, isFalse);
    expect(p.region, 'Kweneng');
    expect(p.nation, 'Botswana');
    expect(p.level, StudyLevel.retake);

    // No school board for independent learners.
    await tester.tap(find.byKey(const ValueKey('nav-Ranks')));
    await tester.pumpAndSettle();
    expect(find.text('School'), findsNothing);
    expect(find.text('Region'), findsOneWidget);
    expect(find.text('National'), findsOneWidget);
  });

  testWidgets('older profiles are asked for level and subjects once', (
    tester,
  ) async {
    phone(tester);
    // A profile saved before level and subjects existed.
    SharedPreferences.setMockInitialValues({
      'profile.v1':
          '{"name":"Thato","school":"Moeng College","region":"Central",'
          '"nation":"Botswana","xp":1200,"dailyScores":{},"bestScores":{}}',
    });
    final state = AppState(
      backend: MockBackend(latency: Duration.zero),
      prefs: await SharedPreferences.getInstance(),
    );
    expect(state.needsDetails, isTrue);
    await tester.pumpWidget(MindArenaApp(state: state));
    expect(find.text('A few quick questions'), findsOneWidget);
    expect(find.text('Mind Arena'), findsNothing, reason: 'no sign-up hero');

    await tapKey(tester, const Key('level-form4'));
    await tapText(tester, 'Continue');
    // The saved school is recognised as BEC centre BW800.
    expect(find.text('BEC centre BW800 · Moeng'), findsOneWidget);
    await tapText(tester, 'Continue');
    await tapKey(tester, const Key('subject-biology'));
    await tapText(tester, 'Save and continue');

    expect(state.needsDetails, isFalse);
    expect(state.profile.xp, 1200, reason: 'progress kept');
    expect(find.byKey(const Key('startDaily')), findsOneWidget);
  });

  testWidgets('a wrong trivia answer explains and teaches', (tester) async {
    const q = Question(
      id: 't',
      subject: Subject.math,
      prompt: 'What is 2 + 2?',
      options: ['3', '4', '5', '6'],
      answerIndex: 1,
      explanation: 'Two plus two is four.',
      tip: 'Count on your fingers.',
      topics: [],
    );
    GameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TriviaGame(questions: const [q], onFinished: (r) => result = r),
        ),
      ),
    );

    await tester.tap(find.text('5'));
    await tester.pump();
    expect(find.textContaining('Not quite'), findsOneWidget);
    expect(find.text('Two plus two is four.'), findsOneWidget);
    expect(find.textContaining('Count on your fingers.'), findsOneWidget);

    await tester.tap(find.text('Finish'));
    expect(result!.score, 0);
    expect(result!.lessons, ['Count on your fingers.']);
  });

  testWidgets('stone duel: taking the last stone wins the round', (
    tester,
  ) async {
    GameResult? result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StoneDuelGame(
            seed: 1,
            rounds: 1,
            aiSkill: 1,
            onFinished: (r) => result = r,
          ),
        ),
      ),
    );

    // Play perfectly: always leave a multiple of 4.
    while (find.text('See results').evaluate().isEmpty) {
      final pile = int.parse(
        tester
            .widget<Semantics>(find.byKey(const ValueKey('stonePile')))
            .properties
            .value!,
      );
      final move = StoneDuelRules.winningMove(pile)!;
      await tester.tap(find.byKey(ValueKey('take$move')));
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.tap(find.text('See results'));
    expect(result!.summary, 'Won 1 of 1 rounds');
  });
}
