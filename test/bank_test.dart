import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/data/syllabus_topics.dart';
import 'package:mindarena/services/question_sync.dart';

/// The draft question bank in supabase/seed/bank: every question the app
/// can mark must mark its own answers right and its known wrong answers
/// wrong, and point at a real syllabus topic.
void main() {
  final files = Directory('supabase/seed/bank')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'));
  final topicIds = {for (final t in syllabusTopics) t.id};

  for (final file in files) {
    final name = file.uri.pathSegments.last;
    final bank = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    final questions = (bank['questions'] as List).cast<Map<String, dynamic>>();
    final excluded = {
      for (final e in (bank['meta']['excluded'] as List? ?? const []))
        (e as Map)['id'] as String,
    };
    final live = [
      for (final q in questions)
        if (!excluded.contains(q['id'])) q,
    ];

    group(name, () {
      test('ids are unique and every topic exists in the app', () {
        final ids = [for (final q in questions) q['id']];
        expect(ids.toSet().length, ids.length);
        for (final q in live) {
          expect(topicIds, contains(q['app_topic']), reason: q['id']);
        }
      });

      test('multiple choice has four different options, one right', () {
        for (final q in live.where((q) => q['type'] == 'mcq')) {
          final options = (q['options'] as List).cast<Map>();
          expect(options, hasLength(4), reason: q['id']);
          expect(
            options.where((o) => o['correct'] == true),
            hasLength(1),
            reason: q['id'],
          );
          expect(
            {for (final o in options) (o['text'] as String).trim()},
            hasLength(4),
            reason: q['id'],
          );
        }
      });

      test('numeric answers mark right, and known wrong answers wrong', () {
        for (final q in live.where((q) => q['type'] == 'numeric')) {
          final a = q['answer'] as Map;
          final key = TypedAnswer.numeric(
            (a['value'] as num).toDouble(),
            tolerance: (a['tolerance'] as num? ?? 0).toDouble(),
            units: a['units'] as String?,
          );
          expect(key.accepts('${a['value']}'), isTrue, reason: q['id']);
          expect(key.accepts(key.display), isTrue, reason: q['id']);
          for (final w in (q['common_wrong_answers'] as List? ?? const [])) {
            expect(
              key.accepts('${(w as Map)['answer']}'),
              isFalse,
              reason: '${q['id']} wrong answer ${w['answer']}',
            );
          }
        }
      });

      test('every accepted short answer marks right on its own', () {
        for (final q in live.where((q) => q['type'] == 'short')) {
          final accepted = ((q['answer'] as Map)['accepted'] as List)
              .cast<String>();
          final key = TypedAnswer.short(accepted);
          for (final a in accepted) {
            expect(key.accepts(a), isTrue, reason: '${q['id']}: $a');
          }
          for (final w in (q['common_wrong_answers'] as List? ?? const [])) {
            final text = '${(w as Map)['answer']}';
            expect(
              key.accepts(text),
              isFalse,
              reason: '${q['id']} wrong answer $text',
            );
          }
        }
      });

      test('bank.sql holds every question the app can show, and works', () {
        final sql = File('supabase/bank.sql').readAsStringSync();
        for (final q in live.where((q) => q['type'] != 'structured')) {
          expect(sql, contains("  ('${q['id']}', "), reason: q['id']);
          // The row the phone downloads, as bank.sql stores it.
          final mcq = q['type'] == 'mcq';
          final options = mcq ? (q['options'] as List).cast<Map>() : null;
          final a = q['answer'] as Map?;
          final question = questionFromRow({
            'id': q['id'],
            'subject': q['subject_code'] == '0563' ? 'math' : 'science',
            'topics': [q['app_topic']],
            'prompt': q['prompt'],
            'options': options?.map((o) => o['text']).toList(),
            'answer_index': options?.indexWhere((o) => o['correct'] == true),
            'format': q['type'],
            'answer_key': switch (q['type']) {
              'numeric' => {
                'value': a!['value'],
                'tolerance': a['tolerance'],
                'units': a['units'],
              },
              'short' => {'accepted': a!['accepted']},
              _ => null,
            },
            'explanation': q['explanation'],
            'tip': '',
            'difficulty': 'easy',
          });
          expect(question, isNotNull, reason: q['id']);
          expect(question!.isMultipleChoice, mcq, reason: q['id']);
        }
        for (final id in excluded) {
          expect(sql, isNot(contains("  ('$id', ")), reason: id);
        }
      });
    });
  }
}
