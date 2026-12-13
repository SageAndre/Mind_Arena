import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindarena/core/mastery_engine.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/games/trivia_game.dart';
import 'package:mindarena/services/question_sync.dart';

/// Typed answers: marking (kept the same as mark_typed() in
/// supabase/mastery.sql), server rows, saved attempts and the quiz screen.
/// Examples come from the Form 4 draft question bank.
void main() {
  group('numeric marking', () {
    const pula = TypedAnswer.numeric(6000, units: 'P');
    const minus3 = TypedAnswer.numeric(-3);
    const mean = TypedAnswer.numeric(16, tolerance: 0.01);
    const tiny = TypedAnswer.numeric(0.00072, tolerance: 0.000001);
    const half = TypedAnswer.numeric(0.5);

    test('accepts the ways students write the same number', () {
      for (final s in ['6000', '6 000', '6,000', 'P6000', 'P 6 000', '6000p']) {
        expect(pula.accepts(s), isTrue, reason: s);
      }
      for (final s in ['-3', '−3', '–3', ' -3 ', 'x = -3', '-3.']) {
        expect(minus3.accepts(s), isTrue, reason: s);
      }
      for (final s in ['16', '16.00', '16.01', '15.995']) {
        expect(mean.accepts(s), isTrue, reason: s);
      }
      for (final s in ['7.2 x 10^-4', '7.2×10⁻⁴', '7.2*10^-4', '0.00072']) {
        expect(tiny.accepts(s), isTrue, reason: s);
      }
      for (final s in ['1/2', '0.5', '.5', '+0.5']) {
        expect(half.accepts(s), isTrue, reason: s);
      }
    });

    test('rejects wrong numbers and things that are not numbers', () {
      for (final s in [
        '3',
        '6001',
        '600',
        '',
        'six thousand',
        '6000 or 7000',
        '6000or7000',
      ]) {
        expect((s == '3' ? minus3 : pula).accepts(s), isFalse, reason: s);
      }
      expect(mean.accepts('16.02'), isFalse);
      expect(minus3.accepts('-3 or 3'), isFalse);
      expect(minus3.accepts('-3-4'), isFalse);
      expect(half.accepts('0.5or1'), isFalse);
      expect(half.accepts('0.5 and1'), isFalse);
      expect(minus3.accepts('-3.4.1'), isFalse);
      expect(half.accepts('1/0'), isFalse);
      expect(half.accepts('1/2/3'), isFalse);
    });

    test('units are optional, and any units after the number are ignored', () {
      const time = TypedAnswer.numeric(2.5, units: 'h');
      for (final s in ['2.5', '2.5 h', '2.5 hours', '2.5hrs']) {
        expect(time.accepts(s), isTrue, reason: s);
      }
      const g = TypedAnswer.numeric(9.8, units: 'm/s²');
      for (final s in ['9.8 m/s²', '9.8 m/s2', '9.8 m s⁻¹', '9.8 m s^-2']) {
        expect(g.accepts(s), isTrue, reason: s);
      }
      expect(pula.accepts('6000 pula'), isTrue);
      expect(
        const TypedAnswer.numeric(1200, units: 'cm²').accepts('1.2 x 10³ cm²'),
        isTrue,
      );
    });

    test('shows the answer with its units', () {
      expect(pula.display, '6000 P');
      expect(mean.display, '16');
      expect(const TypedAnswer.numeric(19.2).display, '19.2');
    });
  });

  group('short-answer marking', () {
    const halogens = TypedAnswer.short(['halogens', 'Group VII', 'group 7']);
    const handles = TypedAnswer.short([
      'they are poor conductors',
      'insulators',
    ]);
    const heat = TypedAnswer.short(['radiation', 'infrared radiation']);

    test('ignores case, spacing, punctuation and a leading article', () {
      for (final s in [
        'halogens',
        'Halogens',
        '  HALOGENS. ',
        'the halogens',
        'group vii',
        'Group  7',
      ]) {
        expect(halogens.accepts(s), isTrue, reason: s);
      }
    });

    test('a short sentence around an accepted answer counts', () {
      expect(handles.accepts('they are poor conductors of heat'), isTrue);
      expect(handles.accepts('Because they are insulators.'), isTrue);
      expect(heat.accepts('it is radiation'), isTrue);
    });

    test('wrong answers, part words and long lists of guesses do not', () {
      expect(halogens.accepts('noble gases'), isFalse);
      expect(halogens.accepts(''), isFalse);
      expect(halogens.accepts('halogen'), isFalse);
      expect(heat.accepts('irradiation'), isFalse);
      expect(
        heat.accepts('conduction or convection or maybe it is radiation'),
        isFalse,
      );
    });
  });

  group('maths short answers', () {
    const factors = TypedAnswer.short(['(x + 3)(x + 4)', '(x + 4)(x + 3)']);

    test('spacing and symbol styles do not matter', () {
      for (final s in ['(x+3)(x+4)', '( x + 3 ) ( x + 4 )', '(x−4)(x−3)']) {
        expect(
          s.contains('4)(x') || s.contains('−')
              ? const TypedAnswer.short(['(x − 4)(x − 3)']).accepts(s)
              : factors.accepts(s),
          isTrue,
          reason: s,
        );
      }
      expect(const TypedAnswer.short(['a² + 7a']).accepts('a^2+7a'), isTrue);
      expect(
        const TypedAnswer.short(['2² × 3 × 7']).accepts('2^2*3*7'),
        isTrue,
      );
      expect(const TypedAnswer.short(['√5/5']).accepts('sqrt5/5'), isTrue);
      expect(const TypedAnswer.short(['x = 11/2']).accepts('11/2'), isTrue);
      expect(const TypedAnswer.short(['3½']).accepts('3 1/2'), isTrue);
      expect(const TypedAnswer.short(['1, 3, 2']).accepts('1,3,2'), isTrue);
      expect(const TypedAnswer.short(['1, 3, 2']).accepts('1 3 2'), isTrue);
    });

    test('brackets and digit spacing still matter', () {
      expect(factors.accepts('x+3x+4'), isFalse);
      expect(factors.accepts('x + 3 x + 4'), isFalse);
      expect(const TypedAnswer.short(['3½']).accepts('31/2'), isFalse);
    });

    test('lists of guesses and bare numbers in a list do not count', () {
      const heat = TypedAnswer.short(['radiation']);
      expect(heat.accepts('conduction or radiation'), isFalse);
      expect(const TypedAnswer.short(['2']).accepts('1 2 3 4'), isFalse);
    });
  });

  group('server rows', () {
    Map<String, dynamic> row(String format, Object? key) => {
      'id': 'MA-1',
      'subject': 'math',
      'topics': ['0563/1/1.1/directed-numbers'],
      'prompt': 'Work out −7 + 4.',
      'options': null,
      'answer_index': null,
      'format': format,
      'answer_key': key,
      'explanation': '−7 + 4 = −3.',
      'tip': '',
      'difficulty': 'easy',
      'active': true,
      'updated_at': '2026-12-12T08:00:00Z',
    };

    test('numeric and short rows become typed questions', () {
      final n = questionFromRow(
        row('numeric', {'value': -3, 'tolerance': 0, 'units': null}),
      )!;
      expect(n.isMultipleChoice, isFalse);
      expect(n.options, isEmpty);
      expect(n.typed!.accepts('−3'), isTrue);
      expect(n.answer, '-3');

      final s = questionFromRow(
        row('short', {
          'accepted': ['halogens', ''],
        }),
      )!;
      expect(s.typed!.accepted, ['halogens']);
    });

    test('unusable typed rows and formats this version lacks are skipped', () {
      expect(questionFromRow(row('numeric', {'value': 'x'})), isNull);
      expect(questionFromRow(row('short', {'accepted': []})), isNull);
      expect(questionFromRow(row('short', null)), isNull);
      expect(questionFromRow(row('structured', {'parts': []})), isNull);
    });

    test('rows without a format are still multiple choice', () {
      final q = questionFromRow({
        ...row('mcq', null),
        'format': null,
        'options': ['3', '4', '5', '6'],
        'answer_index': 1,
      })!;
      expect(q.isMultipleChoice, isTrue);
      expect(q.answer, '4');
    });
  });

  test('a typed attempt keeps its text and is never a rapid guess', () {
    final a = Attempt(
      id: 'a1',
      sessionId: 's',
      questionId: 'MA-1',
      objectives: const ['0563/1/1.1'],
      choice: 0,
      score: 1,
      responseMs: 1500,
      mode: AttemptMode.quickPractice,
      familiarity: Familiarity.first,
      answeredAt: DateTime.utc(2026, 12, 12),
      multipleChoice: false,
      response: '-3',
    );
    final back = Attempt.fromJson(a.toJson());
    expect(back.response, '-3');
    expect(back.multipleChoice, isFalse);
    expect(MasteryEngine.isRapidGuess(back), isFalse);
  });

  group('quiz screen', () {
    const q = Question(
      id: 'MA-1',
      subject: Subject.math,
      prompt: 'Work out −7 + 4.',
      typed: TypedAnswer.numeric(-3),
      explanation: 'Start at −7 and move 4 to the right.',
      topics: [],
    );

    Future<List<(bool, int, String?)>> play(
      WidgetTester tester, {
      Duration? perQuestion,
    }) async {
      final calls = <(bool, int, String?)>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TriviaGame(
              questions: const [q],
              perQuestion: perQuestion,
              onFinished: (_) {},
              onAnswer: (_, correct, choice, ms, typed) =>
                  calls.add((correct, choice, typed)),
            ),
          ),
        ),
      );
      return calls;
    }

    testWidgets('a typed answer is checked, marked and recorded', (
      tester,
    ) async {
      final calls = await play(tester);
      final check = find.widgetWithText(FilledButton, 'Check answer');
      expect(tester.widget<FilledButton>(check).onPressed, isNull);

      await tester.enterText(find.byType(TextField), '−3');
      await tester.pump();
      await tester.tap(check);
      await tester.pump();

      expect(calls, [(true, 0, '−3')]);
      expect(find.text('Correct!'), findsOneWidget);
      expect(find.text('Check answer'), findsNothing);
      expect(find.text('Finish'), findsOneWidget);
    });

    testWidgets('a wrong typed answer shows the right one', (tester) async {
      final calls = await play(tester);
      await tester.enterText(find.byType(TextField), '3');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();

      expect(calls, [(false, 0, '3')]);
      expect(find.textContaining('The answer is "-3"'), findsOneWidget);
    });

    testWidgets('running out of time on a typed question is wrong', (
      tester,
    ) async {
      final calls = await play(tester, perQuestion: const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 6));
      expect(calls, [(false, -1, null)]);
      expect(find.textContaining('Time\'s up'), findsOneWidget);
    });
  });
}
