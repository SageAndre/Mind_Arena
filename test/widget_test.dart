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
  testWidgets('onboarding leads to the home screen', (tester) async {
    // Typical phone screen: 412 x 915 logical pixels.
    tester.view.physicalSize = const Size(1236, 2745);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final state = await _state();
    await tester.pumpWidget(MindArenaApp(state: state));

    final enter = find.text('Enter the Arena');
    expect(enter, findsOneWidget);
    await tester.ensureVisible(enter);
    await tester.pumpAndSettle();
    await tester.tap(enter);
    await tester.pump();
    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Choose your school'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('name')), 'Amina Otieno');

    String fieldText(String key) => tester
        .widget<TextField>(
          find.descendant(
            of: find.byKey(Key(key)),
            matching: find.byType(TextField),
          ),
        )
        .controller!
        .text;

    // Type part of the name and pick the suggestion.
    final school = find.byKey(const Key('school'));
    await tester.ensureVisible(school);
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
    await tester.ensureVisible(enter);
    await tester.pumpAndSettle();
    await tester.tap(enter);
    await tester.pumpAndSettle();

    // Greeting is time-of-day based ("Good morning, Amina", ...).
    expect(find.textContaining(', Amina'), findsOneWidget);
    expect(find.byKey(const Key('startDaily')), findsOneWidget);
    expect(state.profile.school, 'Swaneng Hill School');
    expect(state.profile.region, 'Central');
    expect(state.profile.nation, 'Botswana');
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
