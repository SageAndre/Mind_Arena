import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindarena/app.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/screens/leaderboard_screen.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/backend.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:mindarena/services/ranked_overview.dart';
import 'package:mindarena/widgets/ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A server with ranked ladders, runs and one ladder board.
class _Server extends MockBackend {
  _Server({
    this.ladders = const [],
    this.runs = const [],
    this.board = const [],
  }) : super(latency: Duration.zero);

  final List<RankedLadder> ladders;
  final List<RankedResult> runs;
  final List<LeaderboardEntry> board;
  bool offline = false;

  @override
  Future<List<RankedLadder>> rankedLadders(PlayerProfile me) async =>
      offline ? throw StateError('offline') : ladders;

  @override
  Future<List<RankedResult>> rankedHistory() async => runs;

  @override
  Future<List<LeaderboardEntry>> ladderLeaderboard({
    required PlayerProfile me,
    required String ladderId,
    required LeaderboardScope scope,
  }) async => board;
}

RankedLadder _ladder(
  Subject? subject, {
  bool open = true,
  double? rating,
  bool provisional = false,
}) => RankedLadder(
  id: subject?.name ?? 'overall',
  subject: subject,
  population: 'Form 4',
  eligible: true,
  open: open,
  setSize: 10,
  seconds: 300,
  matches: rating == null ? 0 : 5,
  provisional: provisional || rating == null,
  rating: rating,
);

RankedResult _run(
  RankedStatus status, {
  List<String> outcomes = const [],
  int answered = 10,
  double net = 0,
  DateTime? at,
}) => RankedResult(
  runId: 'r',
  ladderId: 'overall',
  status: status,
  score: 5,
  answered: answered,
  total: 10,
  startedAt: at,
  results: [
    for (final o in outcomes)
      RankedMatchResult(
        opponent: const RankedOpponent(name: 'Rival', region: 'x'),
        outcome: o,
        net: net,
      ),
  ],
);

LeaderboardEntry _place(int rank, {bool me = false}) => LeaderboardEntry(
  name: 'P$rank',
  school: 'S',
  region: 'R',
  score: 2000 - rank,
  rank: rank,
  boardSize: 400,
  isMe: me,
);

Future<AppState> _state(ArenaBackend backend) async {
  SharedPreferences.setMockInitialValues({});
  final s = AppState(
    backend: backend,
    prefs: await SharedPreferences.getInstance(),
    // A Wednesday; the points week began on Friday 11 December.
    clock: () => DateTime(2026, 12, 16, 10),
  );
  await s.createProfile(
    name: 'Thato M',
    school: 'Moeng College',
    region: 'Central',
    nation: 'Botswana',
    level: StudyLevel.form4,
    subjects: ['mathematics', 'biology'],
  );
  return s;
}

Future<AppState> _launch(
  WidgetTester tester,
  ArenaBackend backend, {
  Future<void> Function(AppState)? before,
}) async {
  // Tall enough to build every section without scrolling.
  tester.view.physicalSize = const Size(412, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = (await tester.runAsync(() async {
    final s = await _state(backend);
    await before?.call(s);
    await s.syncWithServer();
    return s;
  }))!;
  await tester.pumpWidget(MindArenaApp(state: state));
  await tester.pumpAndSettle();
  return state;
}

Future<void> _tab(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(ValueKey('nav-$name')));
  await tester.pumpAndSettle();
}

Finder _in(Key key, String text) =>
    find.descendant(of: find.byKey(key), matching: find.text(text));

void main() {
  group('ranked record', () {
    test('counts settled results and the runs still waiting', () {
      final r = RankedRecord.of([
        _run(RankedStatus.settled, outcomes: ['win', 'win', 'loss']),
        _run(RankedStatus.settled, outcomes: ['draw']),
        _run(RankedStatus.pending),
        _run(RankedStatus.playing), // Finished, not settled yet.
        _run(RankedStatus.playing, answered: 3),
        _run(RankedStatus.reserved, answered: 0),
        _run(RankedStatus.void_, outcomes: ['loss']),
      ]);
      expect((r.wins, r.losses, r.draws), (2, 1, 1));
      expect(r.waiting, 2);
      expect(r.winRate, 50);
      expect(RankedRecord.of(const []).winRate, isNull);
    });

    test('the weekly change counts this ladder and this week only', () {
      final week = DateTime(2026, 12, 11);
      final o = RankedOverview(
        runs: [
          _run(
            RankedStatus.settled,
            outcomes: ['win', 'win'],
            net: 9.2,
            at: DateTime(2026, 12, 12),
          ),
          _run(
            RankedStatus.settled,
            outcomes: ['win'],
            net: 50,
            at: DateTime(2026, 12, 10),
          ),
        ],
      );
      expect(o.changeSince('overall', week), 18);
      expect(o.changeSince('math', week), 0);
    });
  });

  group('around you', () {
    List<int> ranks(List<LeaderboardEntry> b) => [
      for (final i in aroundMe(b)) b.rankAt(i),
    ];

    test('two above, you, two below', () {
      final b = [for (var r = 1; r <= 20; r++) _place(r, me: r == 12)];
      expect(ranks(b), [10, 11, 12, 13, 14]);
    });

    test('nobody from the top five is repeated', () {
      expect(ranks([for (var r = 1; r <= 9; r++) _place(r, me: r == 6)]), [
        6,
        7,
        8,
      ]);
      expect(
        ranks([for (var r = 1; r <= 9; r++) _place(r, me: r == 5)]),
        isEmpty,
      );
      expect(ranks([for (var r = 1; r <= 9; r++) _place(r)]), isEmpty);
    });

    test('far places the server skipped to are not neighbours', () {
      final b = [
        for (var r = 1; r <= 100; r++) _place(r),
        _place(211),
        _place(212, me: true),
      ];
      expect(ranks(b), [211, 212]);
    });
  });

  test('numbers are grouped in thousands', () {
    expect(
      [
        for (final n in [0, 999, 1284.4, 1234567]) formatNumber(n),
      ],
      ['0', '999', '1,284', '1,234,567'],
    );
  });

  testWidgets('a full-screen loader sits in the middle', (tester) async {
    // Laid out as on the Daily Challenge while the score is saved.
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AnimatedSwitcher(
            duration: Duration(milliseconds: 100),
            child: LoadingState(label: 'Saving your score…'),
          ),
        ),
      ),
    );
    final screen = tester.getCenter(find.byType(Scaffold));
    expect(tester.getCenter(find.byType(Column)), screen);
  });

  testWidgets('the Daily Challenge leads while no ladder is open', (
    tester,
  ) async {
    await _launch(
      tester,
      _Server(
        ladders: [
          _ladder(null, open: false),
          _ladder(Subject.math, open: false),
        ],
      ),
    );
    expect(find.byKey(const Key('startDaily')), findsOneWidget);
    expect(find.byKey(const Key('findRanked')), findsNothing);
    expect(_in(const Key('arenaSoon'), 'Opens soon'), findsOneWidget);
    expect(find.text('Unranked'), findsOneWidget);
    // Biology has no ladder yet and reads the same as a closed one.
    for (final s in ['math', 'biology']) {
      expect(_in(ValueKey('ladder-$s'), 'Opens soon'), findsOneWidget);
    }
    expect(find.textContaining('at school'), findsNothing);

    await _tab(tester, 'Ranks');
    expect(find.text('Today'), findsOneWidget, reason: 'opens on Daily');
    await tester.tap(find.text('Arena'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ladder rankings appear once ranked duels open'),
      findsOneWidget,
    );
  });

  testWidgets('an open ladder brings the Arena first', (tester) async {
    await _launch(
      tester,
      _Server(
        ladders: [
          _ladder(null, rating: 1284.4),
          _ladder(Subject.math, rating: 1302),
          _ladder(Subject.science, rating: 1700), // Not their subject.
        ],
      ),
    );
    expect(find.text('Overall rating 1,284'), findsOneWidget);
    expect(find.text('1,700'), findsNothing);
    final hero = tester.getTopLeft(find.byKey(const Key('findRanked'))).dy;
    final daily = tester.getTopLeft(find.byKey(const Key('startDaily'))).dy;
    final duel = tester.getTopLeft(find.byKey(const Key('findMatch'))).dy;
    expect(hero < daily && daily < duel, isTrue);

    await tester.tap(find.text('Specialist').first);
    await tester.pumpAndSettle();
    expect(find.text('Maths rating 1,302'), findsOneWidget);
  });

  testWidgets('the weekly tile opens the weekly board', (tester) async {
    await _launch(tester, _Server());
    await tester.tap(find.byKey(const Key('weeklyTile')));
    await tester.pumpAndSettle();
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Resets Friday'), findsOneWidget);
  });

  testWidgets('offline, ranked details offer a retry', (tester) async {
    final server = _Server(ladders: [_ladder(null)])..offline = true;
    await _launch(tester, server);
    expect(find.byKey(const Key('startDaily')), findsOneWidget);
    expect(find.text('Opens soon'), findsNothing, reason: 'not known');
    server.offline = false;
    await tester.tap(find.byKey(const Key('arenaSoon')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('findRanked')), findsOneWidget);
  });

  testWidgets('a ladder board shows the top, the student and their trend', (
    tester,
  ) async {
    await _launch(
      tester,
      _Server(
        ladders: [_ladder(null, rating: 1988)],
        runs: [
          _run(
            RankedStatus.settled,
            outcomes: ['win'],
            net: 18,
            at: DateTime(2026, 12, 15),
          ),
        ],
        board: [for (var r = 1; r <= 20; r++) _place(r, me: r == 12)],
      ),
    );
    await _tab(tester, 'Ranks');
    expect(find.text('Around you'), findsOneWidget);
    expect(find.text('P5'), findsOneWidget);
    expect(find.text('P6'), findsNothing);
    expect(find.text('P10'), findsOneWidget);
    expect(_in(const Key('youCard'), 'Overall rating 1,988'), findsOneWidget);
    expect(_in(const Key('youCard'), '#12 at school'), findsOneWidget);
    expect(_in(const Key('youCard'), '+18 this week'), findsOneWidget);
  });

  testWidgets(
    'Profile: ranked record without practice duels, provisional tag',
    (tester) async {
      await _launch(
        tester,
        _Server(
          ladders: [
            _ladder(null, rating: 1284),
            _ladder(Subject.math, rating: 1251, provisional: true),
          ],
          runs: [
            _run(RankedStatus.settled, outcomes: ['win', 'win', 'loss']),
            _run(RankedStatus.pending),
          ],
        ),
        before: (s) async {
          await s.recordDuel(won: true);
          await s.recordDuel(won: false);
        },
      );
      await _tab(tester, 'Profile');
      expect(_in(const Key('record-0'), '2'), findsOneWidget);
      expect(_in(const Key('record-1'), '1'), findsOneWidget);
      expect(_in(const Key('record-2'), '0'), findsOneWidget);
      expect(find.text('67% win rate'), findsOneWidget);
      expect(
        find.text(
          '1 match waiting for results. Practice duels aren\'t counted.',
        ),
        findsOneWidget,
      );
      expect(_in(const ValueKey('rating-math'), 'Provisional'), findsOneWidget);
      expect(
        _in(const ValueKey('rating-overall'), 'Provisional'),
        findsNothing,
      );
      // No ladder for biology yet: unrated, and not called provisional.
      expect(_in(const ValueKey('rating-biology'), 'Unrated'), findsOneWidget);
    },
  );

  testWidgets('Profile starts at zero for a new player', (tester) async {
    await _launch(tester, _Server(), before: (s) => s.recordDuel(won: true));
    await _tab(tester, 'Profile');
    for (var i = 0; i < 3; i++) {
      expect(_in(Key('record-$i'), '0'), findsOneWidget);
    }
    expect(find.textContaining('win rate'), findsNothing);
    expect(find.text('Unranked'), findsOneWidget);
    expect(find.text('Unrated'), findsNWidgets(2));
    expect(find.text('Level 1 · Form 4'), findsOneWidget);
    expect(
      find.text('Play today\'s Daily Challenge to start your chart'),
      findsOneWidget,
    );
  });

  testWidgets('Study shows only the student\'s subjects, with coverage', (
    tester,
  ) async {
    final state = await _launch(tester, _Server());
    await _tab(tester, 'Study');
    final total = state.mastery.coverage('0563').total;
    expect(find.byKey(const Key('syllabus-mathematics')), findsOneWidget);
    expect(find.text('0 of $total topics practised'), findsWidgets);
    expect(
      find.byWidgetPredicate((w) => '${w.key}'.contains('syllabus-')),
      findsNWidgets(2),
    );
    expect(find.textContaining('Progress'), findsNothing);

    await tester.tap(find.byKey(const Key('subjectDrills')));
    await tester.pumpAndSettle();
    expect(find.byType(ActionChip), findsNWidgets(2));

    await tester.enterText(find.byType(TextField), 'fraction');
    await tester.pumpAndSettle();
    expect(find.text('Topics'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('Nothing matches "zzz"'), findsOneWidget);
  });
}
