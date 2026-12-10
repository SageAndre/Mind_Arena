import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mindarena/core/catalog.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/data/bec_questions.dart';
import 'package:mindarena/data/exam_subjects.dart';
import 'package:mindarena/data/question_bank.dart';
import 'package:mindarena/data/syllabus_topic.dart';
import 'package:mindarena/data/syllabus_topics.dart';

void main() {
  test('subjects have unique ids and codes', () {
    final ids = examSubjects.map((s) => s.id).toSet();
    final codes = examSubjects.map((s) => s.code).toSet();
    expect(ids.length, examSubjects.length);
    expect(codes.length, examSubjects.length);
    // Both curricula have Accounting and English; labels tell them apart.
    final labels = examSubjects.map((s) => s.label).toSet();
    expect(labels.length, examSubjects.length);
    expect(examSubjectById('accounting_bsse')!.label, 'Accounting (BSSE)');
  });

  test('ids already saved in profiles still resolve', () {
    for (final id in const [
      'mathematics', 'english', 'setswana', 'science_single', 'science_double',
      'chemistry', 'physics', 'biology', 'human_social_biology', 'history',
      'geography', 'social_studies', 'hospitality_tourism', 'animal_production',
      'field_crop_production', 'horticulture', 'development_studies',
      'literature_english', 'religious_education', 'design_technology',
      'computer_studies', 'commerce', 'agriculture', 'food_nutrition',
      'fashion_fabric', 'home_management', 'accounting', 'business_studies',
      'physical_education', 'music', //
    ]) {
      expect(examSubjectById(id), isNotNull, reason: id);
    }
    for (final s in Subject.values) {
      expect(examSubjectById(s.bgcseId)?.practice, s);
    }
  });

  test('the app and the database list the same subjects', () {
    final sql = File('supabase/schema.sql').readAsStringSync();
    for (final s in examSubjects) {
      expect(
        sql,
        contains(
          "('${s.id}', '${s.name}', '${s.code}', "
          "'${s.curriculum.name}', ",
        ),
        reason: s.id,
      );
    }
  });

  test('topic tree is well formed', () {
    final codes = examSubjects.map((s) => s.code).toSet();
    final seen = <String>{};
    for (final t in syllabusTopics) {
      expect(seen.add(t.id), isTrue, reason: 'duplicate ${t.id}');
      expect(codes, contains(t.subjectCode), reason: t.id);
      expect(t.id, startsWith('${t.subjectCode}/'));
      expect(t.depth, inInclusiveRange(1, 3));
      if (t.parentId == null) {
        expect(t.depth, 1, reason: t.id);
      } else {
        // Parents come first.
        expect(seen, contains(t.parentId), reason: t.id);
        expect(t.id, startsWith('${t.parentId}/'));
      }
      expect(t.name, isNot(contains('not retrieved')));
    }
    // Every subject has a syllabus.
    expect(syllabusTopics.map((t) => t.subjectCode).toSet(), codes);
  });

  test('topic clean-up rules', () {
    // "1.0 General Physics" numbers as 1.
    expect(topicById('0569/physics/1')!.label, '1 General Physics');
    // A child that only repeats its parent is dropped.
    expect(
      syllabusTopics.where((t) => t.parentId == '0569/biology/18'),
      isEmpty,
    );
    // History options: only some children are studied.
    expect(topicById('0583/7/7.2')!.choose, 1);
    expect(topicById('0583/7/7.3')!.choose, 2);
    expect(topicById('0583/7/7.3')!.name, 'International Relations');
    // BSSE English is reported by skill.
    expect(topicById('1234/2/2.8')!.strand, 'language');
    expect(
      syllabusTopics
          .where((t) => t.subjectCode == '1234' && t.depth > 1)
          .every((t) => t.strand != null),
      isTrue,
    );
    expect(topicPath('0563/1/1.1/fractions').map((t) => t.label), [
      '1 Number',
      '1.1 Numbers and operations',
      'Fractions',
    ]);
  });

  test('every question is tagged with real topics', () {
    const offSyllabus = {'g1', 'g3', 'g4', 'h5'};
    for (final q in questionBank) {
      if (offSyllabus.contains(q.id)) {
        expect(q.topics, isEmpty, reason: q.id);
        continue;
      }
      expect(q.topics, isNotEmpty, reason: q.id);
      for (final id in q.topics) {
        expect(topicById(id), isNotNull, reason: '${q.id}: $id');
      }
      // At least one tag is in the question's own subject.
      final own = examSubjectById(q.subject.bgcseId)!.code;
      expect(
        q.topics.any((id) => id.startsWith('$own/')),
        isTrue,
        reason: q.id,
      );
    }
  });

  test('the server accepts a quiz score for every subject', () {
    final sql = File('supabase/schema.sql').readAsStringSync();
    for (final s in Subject.values) {
      expect(sql, contains("'${s.practiceId}'"), reason: s.name);
    }
  });

  test('questions are well formed', () {
    final ids = <String>{};
    for (final q in questionBank) {
      expect(ids.add(q.id), isTrue, reason: 'duplicate ${q.id}');
      expect(q.options, hasLength(4), reason: q.id);
      expect(
        q.options.map((o) => o.toLowerCase()).toSet(),
        hasLength(4),
        reason: '${q.id} repeats an option',
      );
      expect(q.answerIndex, inInclusiveRange(0, 3), reason: q.id);
      expect(q.prompt.trim(), isNotEmpty, reason: q.id);
      expect(q.explanation.trim(), isNotEmpty, reason: q.id);
    }
  });

  test('the daily set only uses subjects everyone takes', () {
    for (var seed = 0; seed < 50; seed++) {
      for (final q in pickQuestions(seed, 5)) {
        expect(Subject.general, contains(q.subject), reason: q.id);
      }
    }
  });

  test('generated questions are in step with the CSV', () {
    final rows = File('supabase/seed/questions.csv')
        .readAsLinesSync()
        .skip(1)
        .where((l) => RegExp(r'^\d{4}-\d{3},').hasMatch(l))
        .map((l) => l.substring(0, l.indexOf(',')))
        .toList();
    expect(becQuestions.map((q) => q.id), rows);
    // Siblings that share a number keep their own topics (Chemistry 4.5).
    expect(becQuestions.firstWhere((q) => q.id == '0570-021').topics, [
      '0570/4/4.5-carbon-and-carbonates',
    ]);
  });

  test('generated files are in step with the CSV', () {
    final csv = File('supabase/seed/topics.csv').readAsStringSync();
    final sql = File('supabase/topics.sql').readAsStringSync();
    for (final t in syllabusTopics) {
      expect(sql, contains("('${t.id.replaceAll("'", "''")}', "), reason: t.id);
    }
    expect(csv, contains('0561,English Language'));
  });
}
