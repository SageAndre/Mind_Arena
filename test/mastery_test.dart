import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindarena/app.dart';
import 'package:mindarena/core/mastery.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/data/exam_subjects.dart';
import 'package:mindarena/data/question_bank.dart';
import 'package:mindarena/screens/topics_screen.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

Question _q(String id) => questionBank.firstWhere((q) => q.id == id);

void main() {
  group('mastery log', () {
    test('a topic needs a few answers before it has a score', () {
      final log = MasteryLog();
      log.record(_q('m1'), correct: true, day: '2026-12-10');
      log.record(_q('m1'), correct: false, day: '2026-12-10');
      final m = log.of('0563/1/1.1/fractions', today: '2026-12-10');
      expect(m.answered, 2);
      expect(m.isPractised, isFalse);
      // Not practised enough, so not a weak area either.
      expect(log.weakest(['0563'], today: '2026-12-10'), isEmpty);
    });

    test('scores roll up from sub-topics to topics and modules', () {
      final log = MasteryLog();
      for (var i = 0; i < 3; i++) {
        log.record(_q('m1'), correct: false, day: '2026-12-10'); // fractions
        log.record(_q('m6'), correct: true, day: '2026-12-10'); // indices
      }
      expect(log.of('0563/1/1.1/fractions', today: '2026-12-10').percent, 0);
      expect(log.of('0563/1/1.1/indices', today: '2026-12-10').percent, 100);
      expect(log.of('0563/1/1.1', today: '2026-12-10').percent, 50);
      expect(log.of('0563/1', today: '2026-12-10').answered, 6);
    });

    test('weakest topics are the lowest practised ones in my subjects', () {
      final log = MasteryLog();
      for (var i = 0; i < 4; i++) {
        log.record(_q('m1'), correct: i == 0, day: '2026-12-10'); // 25%
        log.record(_q('m2'), correct: i < 2, day: '2026-12-10'); // 50%
        log.record(_q('m6'), correct: true, day: '2026-12-10'); // 100%
      }
      final weak = log.weakest(['0563'], today: '2026-12-10');
      expect(weak.map((w) => w.$1.id), [
        '0563/1/1.1/fractions',
        '0563/3/3.3/equations',
      ]);
      // Other subjects' topics are not mine.
      expect(log.weakest(['0584'], today: '2026-12-10'), isEmpty);
    });

    test('one answer counts in every syllabus the question is tagged in', () {
      final log = MasteryLog();
      log.record(_q('s6'), correct: true, day: '2026-12-10');
      expect(log.coverage('0572').practised, 1); // Biology
      expect(log.coverage('0573').practised, 1); // Human & Social Biology
      expect(log.coverage('0563').practised, 0);
    });

    test('the change compares with a week ago', () {
      final log = MasteryLog();
      for (var i = 0; i < 4; i++) {
        log.record(_q('m1'), correct: i == 0, day: '2026-12-01'); // 25%
      }
      for (var i = 0; i < 4; i++) {
        log.record(_q('m1'), correct: true, day: '2026-12-09');
      }
      final m = log.of('0563/1/1.1/fractions', today: '2026-12-10');
      expect(m.percent, 63); // 5 of 8
      expect(m.change, 38); // from 25%
      // No earlier history: no change shown.
      expect(log.of('0563/1/1.1/indices', today: '2026-12-10').change, isNull);
    });

    test('only the most recent answers count', () {
      final log = MasteryLog();
      for (var i = 0; i < 30; i++) {
        log.record(_q('m1'), correct: i >= 10, day: '2026-12-10');
      }
      final m = log.of('0563/1/1.1/fractions', today: '2026-12-10');
      expect(m.answered, MasteryLog.window);
      expect(m.percent, 100);
    });

    test('optional History topics count once each towards coverage', () {
      final log = MasteryLog();
      final c = log.coverage('0583');
      // Topics 1.1 to 7.1 count 7; 7.2 "choose either" counts 1 and 7.3
      // "choose any two" counts 2, not their 4 and 5 options.
      expect(c.total, 10);
      expect(c.practised, 0);
    });

    test('survives a save and load', () {
      final log = MasteryLog()
        ..record(_q('m1'), correct: true, day: '2026-12-10');
      final back = MasteryLog.decode(log.encode());
      expect(back.of('0563/1/1.1/fractions', today: '2026-12-10').correct, 1);
    });

    test('topics find their questions, including in sub-topics', () {
      final ids = questionsForTopic('0563/1/1.1').map((q) => q.id).toList();
      expect(ids, containsAll(['m1', 'm4', 'm6', '0563-001', '0563-006']));
      expect(ids, isNot(contains('0563-010')), reason: 'that is 2.1');
      expect(questionsForTopic('0563/1/1.1/fractions').map((q) => q.id), [
        'm1',
        '0563-006',
      ]);
      expect(questionsForTopic('0562/writing'), isEmpty);
    });
  });

  group('app', () {
    Future<AppState> start() async {
      SharedPreferences.setMockInitialValues({});
      final s = AppState(
        backend: MockBackend(latency: Duration.zero),
        prefs: await SharedPreferences.getInstance(),
        clock: () => DateTime(2026, 12, 10, 10),
      );
      await s.createProfile(
        name: 'Neo',
        school: '',
        region: 'Central',
        nation: 'Botswana',
        level: StudyLevel.form5,
        subjects: ['mathematics', 'geography'],
      );
      return s;
    }

    test('answers are saved per topic and cleared by a reset', () async {
      final s = await start();
      for (var i = 0; i < 3; i++) {
        await s.recordAnswer(_q('m1'), correct: false);
      }
      expect(s.subjectCodes, ['0563', '0584']);
      expect(s.mastery.weakest(s.subjectCodes, today: s.today), hasLength(1));

      // A fresh start on the same phone keeps the log.
      final again = AppState(
        backend: MockBackend(latency: Duration.zero),
        prefs: s.prefs,
        clock: () => DateTime(2026, 12, 10, 10),
      );
      expect(
        again.mastery.of('0563/1/1.1/fractions', today: again.today).answered,
        3,
      );

      await again.resetProgress();
      expect(again.mastery.isEmpty, isTrue);
    });

    testWidgets('weak topics show on Home and on the topics screen', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(400, 900) * 2;
      tester.view.devicePixelRatio = 2;
      addTearDown(tester.view.reset);

      final s = await tester.runAsync(start);
      await tester.runAsync(() async {
        await s!.syncWithServer();
        for (var i = 0; i < 3; i++) {
          await s.recordAnswer(_q('m1'), correct: false);
          await s.recordAnswer(_q('m6'), correct: true);
        }
      });
      await tester.pumpWidget(MindArenaApp(state: s!));
      await tester.pumpAndSettle();

      // Home: the weak topic, with a way to practise it.
      expect(find.byKey(const Key('focusAreas')), findsOneWidget);
      expect(find.text('Fractions'), findsOneWidget);
      expect(
        find.byKey(const Key('practise-0563/1/1.1/fractions')),
        findsOneWidget,
      );

      // The subject's topics screen.
      await tester.pumpWidget(
        MaterialApp(
          home: AppScope(
            state: s,
            child: TopicsScreen(subject: examSubjectById('mathematics')!),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Practised 1 of'), findsOneWidget);
      expect(find.text('Work on next'), findsOneWidget);
      expect(find.text('0%'), findsWidgets);
      expect(find.text('Not practised yet'), findsWidgets);
    });
  });
}
