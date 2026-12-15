import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/data/question_bank.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:mindarena/services/question_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> _row(
  String id, {
  String subject = 'math',
  String prompt = 'What is 2 + 2?',
  List<String> options = const ['3', '4', '5', '6'],
  int answer = 1,
  bool active = true,
  String at = '2026-12-10T08:00:00Z',
}) => {
  'id': id,
  'subject': subject,
  'topics': ['0563/1/1.1'],
  'prompt': prompt,
  'options': options,
  'answer_index': answer,
  'explanation': '2 + 2 = 4.',
  'tip': '',
  'difficulty': 'easy',
  'active': active,
  'updated_at': at,
};

Question? _find(String id) {
  for (final q in questionBank) {
    if (q.id == id) return q;
  }
  return null;
}

void main() {
  late MockBackend backend;

  Future<AppState> start({SharedPreferences? prefs}) async {
    if (prefs == null) SharedPreferences.setMockInitialValues({});
    return AppState(
      backend: backend,
      prefs: prefs ?? await SharedPreferences.getInstance(),
      clock: () => DateTime(2026, 12, 10, 10),
    );
  }

  setUp(() => backend = MockBackend(latency: Duration.zero));
  tearDown(() => useQuestions(bundledQuestions));

  test('rows that are not usable questions are skipped', () {
    expect(questionFromRow(_row('x1')), isNotNull);
    expect(questionFromRow(_row('x1'))!.difficulty, Difficulty.easy);
    expect(questionFromRow(_row('x1', subject: 'astrology')), isNull);
    expect(questionFromRow(_row('x1', answer: 4)), isNull);
    expect(questionFromRow(_row('x1', options: ['a', 'b', 'c'])), isNull);
    expect(questionFromRow(_row('x1', options: ['a', 'A', 'c', 'd'])), isNull);
    expect(questionFromRow(_row('x1', prompt: ' ')), isNull);
    expect(questionFromRow({'id': 'x1'}), isNull);
  });

  test('with nothing downloaded, the built-in questions are used', () async {
    await start();
    expect(questionBank.length, bundledQuestions.length);
  });

  test('downloads correct, add and retire questions, and are kept', () async {
    final m1 = bundledQuestions.firstWhere((q) => q.id == 'm1');
    backend.serverQuestions.addAll([
      _row('m1', prompt: 'Corrected: what is 15% of 80?'),
      _row('new-1'),
      _row('m2', active: false),
      _row('m3', subject: 'astrology'), // needs a newer app: ignored
    ]);
    final s = await start();
    await s.syncWithServer();

    expect(_find('m1')!.prompt, 'Corrected: what is 15% of 80?');
    expect(_find('m1')!.topics, ['0563/1/1.1'], reason: 'server tags win');
    expect(_find('new-1'), isNotNull);
    expect(_find('m2'), isNull);
    expect(_find('m3'), isNotNull, reason: 'built-in copy stays');
    expect(questionBank.length, bundledQuestions.length);
    expect(questionsFor(Subject.math).map((q) => q.id), contains('new-1'));
    expect(m1.prompt, isNot(startsWith('Corrected')));

    // Offline on the next launch: the downloaded questions are still used.
    useQuestions(bundledQuestions);
    backend.serverQuestions.clear();
    await start(prefs: s.prefs);
    expect(_find('m1')!.prompt, startsWith('Corrected'));
    expect(_find('m2'), isNull);
  });

  test('later syncs fetch only what changed since', () async {
    backend.serverQuestions.add(_row('new-1'));
    final s = await start();
    await s.syncWithServer();
    final notified = <int>[];
    s.addListener(() => notified.add(1));

    // Nothing new: no rebuild.
    await s.syncWithServer();
    expect(notified, isEmpty);

    backend.serverQuestions
      ..clear()
      ..add(_row('new-1', prompt: 'Edited', at: '2026-12-10T09:00:00Z'))
      // Older than the last download, beyond the overlap: not fetched.
      ..add(_row('old-1', at: '2026-12-01T00:00:00Z'));
    await s.syncWithServer();
    expect(_find('new-1')!.prompt, 'Edited');
    expect(_find('old-1'), isNull);
    expect(notified, isNotEmpty);
  });

  test('sealed ranked questions never reach practice, even from an old '
      'cache', () async {
    // A cache from before the lifecycle, holding a bank row.
    SharedPreferences.setMockInitialValues({
      'questions.v1':
          '{"newest":"2026-12-10T08:00:00Z","rows":[{"id":"MA-1-Q01",'
          '"subject":"math","topics":[],"prompt":"Sealed?","options":'
          '["a","b","c","d"],"answer_index":0,"explanation":"e",'
          '"active":true,"updated_at":"2026-12-10T08:00:00Z"}]}',
    });
    final prefs = await SharedPreferences.getInstance();
    backend.serverQuestions.addAll([
      _row('new-1')..['lifecycle'] = 'practice',
      _row('old-r')..['lifecycle'] = 'retired',
      _row('MA-2-Q01')..['lifecycle'] = 'ranked_active',
    ]);
    final s = await start(prefs: prefs);
    expect(_find('MA-1-Q01'), isNull, reason: 'old cache dropped');
    expect(prefs.getString('questions.v1'), isNull);
    await s.syncWithServer();
    expect(_find('new-1'), isNotNull);
    expect(_find('old-r'), isNotNull, reason: 'retired joins practice');
    expect(_find('MA-2-Q01'), isNull);
  });

  test('a corrupt cache falls back to the built-in questions', () async {
    SharedPreferences.setMockInitialValues({QuestionSync.cacheKey: '{oops'});
    await start(prefs: await SharedPreferences.getInstance());
    expect(questionBank.length, bundledQuestions.length);
  });

  test('the daily pick does not depend on the order questions arrive', () {
    final before = pickQuestions(7, 5).map((q) => q.id).toList();
    useQuestions(bundledQuestions.reversed.toList());
    expect(pickQuestions(7, 5).map((q) => q.id), before);
  });

  test('questions.sql is in step with the built-in questions', () {
    final sql = File('supabase/questions.sql').readAsStringSync();
    for (final q in bundledQuestions) {
      expect(sql, contains("  ('${q.id}', '${q.subject.name}', "));
    }
    // The database accepts every subject the app knows.
    final schema = File('supabase/schema.sql').readAsStringSync();
    for (final s in Subject.values) {
      expect(schema, contains("'${s.name}'"), reason: s.name);
    }
  });
}
