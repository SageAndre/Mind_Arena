import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindarena/app.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/screens/launch.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/backend.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Plays the server's side of ranked.sql: one question at a time, one
/// match clock, answers locked and never marked back.
class _RankedServer extends MockBackend {
  _RankedServer({this.opponent}) : super(latency: Duration.zero);

  final RankedOpponent? opponent;
  static const answers = [1, 2];
  int served = -1;
  final sent = <int>[];

  static const ladder = RankedLadder(
    id: 'bgcse_form4/overall',
    subject: null,
    population: 'Form 4',
    eligible: true,
    open: true,
    setSize: 2,
    seconds: 40,
    matches: 0,
    provisional: true,
  );

  @override
  Future<List<RankedLadder>> rankedLadders(PlayerProfile me) async => const [
    ladder,
  ];

  @override
  Future<RankedStart> rankedFindMatch(PlayerProfile me, String id) async =>
      const RankedStart(runId: 'run-1', total: 2, seconds: 40);

  @override
  Future<RankedStep> rankedNext(String runId) async {
    if (served == -1 || sent.length > served) served++;
    if (served >= answers.length) {
      final score = [
        for (final (i, a) in sent.indexed)
          if (a == answers[i]) 1,
      ].length;
      return RankedStep(
        result: RankedResult(
          runId: runId,
          ladderId: ladder.id,
          status: opponent == null
              ? RankedStatus.pending
              : RankedStatus.settled,
          score: score,
          answered: 2,
          total: 2,
          xp: 60,
          results: [
            if (opponent != null)
              RankedMatchResult(
                opponent: opponent!,
                outcome: 'win',
                net: 162.2,
                matchChange: 162.2,
                recalcChange: 0,
                ratingAfter: 1662.2,
              ),
          ],
        ),
      );
    }
    return RankedStep.fromJson({
      'done': false,
      'index': served,
      'total': 2,
      'remaining_ms': 40000 - served * 1000,
      'question': {
        'id': 'MA-$served',
        'subject': 'math',
        'prompt': 'Ranked question $served?',
        'options': ['A$served', 'B$served', 'C$served', 'D$served'],
      },
    });
  }

  @override
  Future<String?> rankedAnswer(String runId, int index, int answer) async {
    sent.add(answer);
    return null;
  }
}

Future<AppState> _state(ArenaBackend backend) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(
    backend: backend,
    prefs: await SharedPreferences.getInstance(),
    clock: () => DateTime(2026, 12, 13, 10),
  );
  await s.createProfile(
    name: 'Thato M',
    school: '',
    region: 'South-East',
    nation: 'Botswana',
    level: StudyLevel.form4,
    subjects: ['mathematics'],
  );
  return s;
}

void main() {
  test('ranked replies are read as the server sends them', () {
    final step = RankedStep.fromJson({
      'done': false,
      'index': 3,
      'total': 10,
      'remaining_ms': 125000,
      'question': {
        'id': 'SC-1-Q2',
        'subject': 'science',
        'prompt': 'p',
        'options': ['a', 'b', 'c', 'd'],
      },
    });
    expect(step.done, isFalse);
    expect(step.question!.answerIndex, -1, reason: 'no answer on the phone');
    expect(step.question!.subject, Subject.science);
    expect(step.timeLeft, const Duration(milliseconds: 125000));
    expect(RankedStep.fromJson({'error': 'lapsed'}).error, 'lapsed');

    final r = RankedResult.fromJson({
      'run_id': 'r',
      'ladder_id': 'bgcse_form4/math',
      'status': 'settled',
      'score': 4,
      'answered': 10,
      'total': 10,
      'xp': 90,
      'results': [
        {
          'role': 'challenger',
          'outcome': 'loss',
          'opponent': {'name': 'Bravo', 'region': 'x', 'score': 9},
          'rating': {
            'net': -162.2,
            'match': -150.0,
            'recalc': -12.2,
            'rating_after': 1337.8,
          },
        },
      ],
    });
    expect(r.status, RankedStatus.settled);
    expect(r.results.single.net, -162.2);
    expect(r.results.single.recalcChange, -12.2);
    expect(r.results.single.opponent.score, 9);

    final pending = RankedResult.fromJson({
      'run_id': 'r',
      'ladder_id': 'l',
      'status': 'pending',
      'score': 0,
      'total': 10,
      'results': [],
    });
    expect(pending.results, isEmpty);
    expect(
      RankedResult.fromJson({
        ...{'run_id': 'r', 'ladder_id': 'l'},
        'status': 'void',
      }).status,
      RankedStatus.void_,
    );
  });

  for (final challenger in [true, false]) {
    testWidgets(
      'a ranked run plays through to its result (challenger: $challenger)',
      (tester) async {
        final server = _RankedServer(
          opponent: challenger
              ? const RankedOpponent(name: 'Bravo', region: 'x', score: 1)
              : null,
        );
        final state = (await tester.runAsync(() => _state(server)))!;
        await tester.pumpWidget(MindArenaApp(state: state));
        await tester.pumpAndSettle();
        final ctx = tester.element(find.byKey(const ValueKey('nav-Play')));
        openRanked(ctx, _RankedServer.ladder);
        await tester.pumpAndSettle();

        // Blind: nothing about the opponent before the result.
        expect(find.text('MATCH READY'), findsOneWidget);
        expect(find.textContaining('Bravo'), findsNothing);

        // The match clock runs: step time instead of pumpAndSettle.
        Future<void> brief() async {
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }

        await tester.tap(find.byKey(const Key('rankedStart')));
        await brief();
        await tester.ensureVisible(find.text('B0'));
        await tester.tap(find.text('B0'));
        await brief();
        // No right or wrong is shown; the next question follows.
        expect(find.text('Question 2 of 2'), findsOneWidget);
        expect(find.textContaining('Correct'), findsNothing);
        await tester.ensureVisible(find.text('A1'));
        await tester.tap(find.text('A1'));
        await tester.pumpAndSettle();
        expect(server.sent, [1, 0]);

        if (challenger) {
          expect(find.text('VICTORY'), findsOneWidget);
          expect(find.text('You vs Bravo'), findsOneWidget);
          expect(find.text('rating points gained'), findsOneWidget);
          expect(find.textContaining('rating: 1662'), findsOneWidget);
        } else {
          expect(find.text('Waiting for an opponent'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('Play leads with the open ranked ladder', (tester) async {
    final state = (await tester.runAsync(() => _state(_RankedServer())))!;
    await tester.pumpWidget(MindArenaApp(state: state));
    await tester.pumpAndSettle();
    expect(find.text('All-rounder'), findsOneWidget);
    expect(find.text('Unranked'), findsOneWidget);
    expect(find.text('Play to earn your rating'), findsOneWidget);
    expect(find.byKey(const Key('findRanked')), findsOneWidget);
    expect(find.byKey(const Key('arenaSoon')), findsNothing);
  });
}
