import 'syllabus_topics.dart';

/// One node of a BEC syllabus: a module (depth 1), topic (2) or sub-topic (3).
/// The full list is generated from supabase/seed/topics.csv by
/// tool/gen_topics.py.
class SyllabusTopic {
  const SyllabusTopic(
    this.id,
    this.subjectCode,
    this.parentId,
    this.name, {
    this.number,
    this.choose,
    this.strand,
  });

  /// Stable id: subject code plus one segment per level, e.g.
  /// `0563/1/1.1/fractions`.
  final String id;

  /// BEC syllabus code, e.g. `0563`; see `ExamSubject.code`.
  final String subjectCode;
  final String? parentId;
  final String name;

  /// Syllabus numbering, e.g. `1.1`, if the syllabus numbers this node.
  final String? number;

  /// If set, students study only this many of this node's children (History
  /// "choose either"), so unpractised children are not weak areas.
  final int? choose;

  /// English only: listening, speaking, reading, writing or language.
  final String? strand;

  int get depth => '/'.allMatches(id).length;

  /// "1.1 Numbers and operations", or the name alone if unnumbered.
  String get label => number == null ? name : '$number $name';
}

final Map<String, SyllabusTopic> _byId = {
  for (final t in syllabusTopics) t.id: t,
};

SyllabusTopic? topicById(String id) => _byId[id];

/// The topic and its ancestors, from the module down.
List<SyllabusTopic> topicPath(String id) {
  final path = <SyllabusTopic>[];
  for (var t = _byId[id]; t != null; t = _byId[t.parentId ?? '']) {
    path.insert(0, t);
  }
  return path;
}
