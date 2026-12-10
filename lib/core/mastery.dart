import 'dart:convert';

import '../data/question_bank.dart';
import '../data/syllabus_topic.dart';
import '../data/syllabus_topics.dart';
import 'models.dart';

/// Topic mastery: how well a student answers questions on each syllabus
/// topic. Every answered question is recorded against the topics it is
/// tagged with; a topic's score also counts everything answered in its
/// sub-topics.
///
/// Mastery is the share correct over the most recent [window] answers, so it
/// reflects where the student is now rather than their first attempts. It is
/// only shown once a topic has [minAnswers] answers; before that the topic is
/// "not practised yet", never "weak".

/// One answer on a topic: the day (yyyy-mm-dd) and whether it was right.
typedef TopicAnswer = ({String day, bool correct});

class TopicMastery {
  const TopicMastery({
    required this.answered,
    required this.correct,
    this.change,
  });

  /// Answers counted (at most [MasteryLog.window]).
  final int answered;
  final int correct;

  /// Percentage points gained (or lost) over the last 7 days, when there is
  /// enough history from before them to compare with.
  final int? change;

  bool get isPractised => answered >= MasteryLog.minAnswers;
  double get ratio => answered == 0 ? 0 : correct / answered;
  int get percent => (ratio * 100).round();
}

class MasteryLog {
  MasteryLog([Map<String, List<TopicAnswer>>? answers])
    : _answers = answers ?? {};

  /// Answers kept per topic and used for the score.
  static const window = 20;

  /// Answers needed before a score (and a weak area) is shown.
  static const minAnswers = 3;

  /// Below this a practised topic is a weak area.
  static const weakBelow = 0.7;

  /// Topic id -> answers on that exact topic, oldest first.
  final Map<String, List<TopicAnswer>> _answers;

  bool get isEmpty => _answers.isEmpty;

  void record(Question q, {required bool correct, required String day}) {
    for (final id in q.topics) {
      final list = _answers.putIfAbsent(id, () => []);
      list.add((day: day, correct: correct));
      if (list.length > window) list.removeRange(0, list.length - window);
    }
  }

  /// Answers on [topicId] and everything under it, oldest first.
  List<TopicAnswer> _subtree(String topicId) {
    final prefix = '$topicId/';
    final all = <TopicAnswer>[
      for (final MapEntry(:key, :value) in _answers.entries)
        if (key == topicId || key.startsWith(prefix)) ...value,
    ]..sort((a, b) => a.day.compareTo(b.day));
    return all;
  }

  /// Mastery of [topicId]. [today] (yyyy-mm-dd) dates the 7-day change.
  TopicMastery of(String topicId, {required String today}) {
    final all = _subtree(topicId);
    TopicMastery score(List<TopicAnswer> a) {
      final recent = a.length > window ? a.sublist(a.length - window) : a;
      return TopicMastery(
        answered: recent.length,
        correct: recent.where((x) => x.correct).length,
      );
    }

    final now = score(all);
    final weekAgo = _shiftDay(today, -7);
    final before = score([
      for (final a in all)
        if (a.day.compareTo(weekAgo) <= 0) a,
    ]);
    final changed = before.isPractised && before.answered < all.length;
    return TopicMastery(
      answered: now.answered,
      correct: now.correct,
      change: changed ? now.percent - before.percent : null,
    );
  }

  /// Practised topics in the given syllabi scoring under [weakBelow],
  /// weakest first. Only topics answered directly are candidates, so a weak
  /// sub-topic is named rather than its whole module.
  List<(SyllabusTopic, TopicMastery)> weakest(
    Iterable<String> subjectCodes, {
    required String today,
    int limit = 3,
  }) {
    final codes = subjectCodes.toSet();
    final weak = <(SyllabusTopic, TopicMastery)>[];
    for (final id in _answers.keys) {
      final t = topicById(id);
      if (t == null || !codes.contains(t.subjectCode)) continue;
      final m = of(id, today: today);
      if (m.isPractised && m.ratio < weakBelow) weak.add((t, m));
    }
    weak.sort((a, b) {
      final byScore = a.$2.ratio.compareTo(b.$2.ratio);
      return byScore != 0 ? byScore : b.$2.answered.compareTo(a.$2.answered);
    });
    return weak.take(limit).toList();
  }

  /// How much of a syllabus has been practised: topics with any answers
  /// (counting a topic when it or a sub-topic was answered), out of all its
  /// depth-2 topics. Where students study only some options ("choose 1 of
  /// these"), only that many options count towards the total.
  ({int practised, int total}) coverage(String subjectCode) {
    var practised = 0, total = 0;
    void count(SyllabusTopic t) {
      final options = childrenOf(t.id);
      if (t.choose case final k? when options.isNotEmpty) {
        final done = options.where((c) => _subtree(c.id).isNotEmpty).length;
        practised += done < k ? done : k;
        total += k;
      } else {
        total++;
        if (_subtree(t.id).isNotEmpty) practised++;
      }
    }

    for (final module in childrenOf(null, subjectCode: subjectCode)) {
      final topics = childrenOf(module.id);
      if (topics.isEmpty) {
        count(module);
      } else {
        topics.forEach(count);
      }
    }
    return (practised: practised, total: total);
  }

  Map<String, dynamic> toJson() => {
    for (final MapEntry(:key, :value) in _answers.entries)
      key: [
        for (final a in value) [a.day, a.correct ? 1 : 0],
      ],
  };

  factory MasteryLog.fromJson(Map<String, dynamic> j) => MasteryLog({
    for (final MapEntry(:key, :value) in j.entries)
      key: [
        for (final a in value as List)
          (day: (a as List)[0] as String, correct: a[1] == 1),
      ],
  });

  String encode() => jsonEncode(toJson());
  static MasteryLog decode(String s) =>
      MasteryLog.fromJson(jsonDecode(s) as Map<String, dynamic>);
}

/// Children of [parentId] in syllabus order; with a null parent, the modules
/// of [subjectCode].
List<SyllabusTopic> childrenOf(String? parentId, {String? subjectCode}) =>
    _children[parentId ?? 'root:$subjectCode'] ?? const [];

final Map<String, List<SyllabusTopic>> _children = () {
  final map = <String, List<SyllabusTopic>>{};
  for (final t in syllabusTopics) {
    map.putIfAbsent(t.parentId ?? 'root:${t.subjectCode}', () => []).add(t);
  }
  return map;
}();

/// Bundled questions that test [topicId] or anything under it.
List<Question> questionsForTopic(String topicId) {
  final prefix = '$topicId/';
  return [
    for (final q in questionBank)
      if (q.topics.any((id) => id == topicId || id.startsWith(prefix))) q,
  ];
}

String _shiftDay(String day, int days) =>
    dayKey(DateTime.parse('${day}T00:00:00Z').add(Duration(days: days)));
