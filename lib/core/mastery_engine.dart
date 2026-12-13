import 'dart:math' as math;

import 'models.dart';

/// Mastery model v0, from "Mind Arena Foundational Architecture & Product
/// Specification v1.1". The server runs the same formula in
/// `supabase/mastery.sql` (`mastery_v0`, `recompute_objective_state`);
/// change both together and bump [masteryFormulaVersion].
///
/// Until curriculum objectives are written, syllabus topics (depth 2, such
/// as "1.1 Numbers and operations") stand in for objectives: a question
/// tagged with a sub-topic counts for its topic. Most sub-topics have a
/// single question, too few for a level. The first tag is primary, the
/// others secondary (half weight). See [objectivesFor].
///
/// Rules the spec fixes:
///  * Only evidence moves mastery. Time passing never changes it, so
///    computing again with no new attempts gives the same result.
///  * Recency is by order, not by date: each newer counted attempt multiplies
///    an older one's weight by 0.85 (never below 0.1).
///  * Difficulty is depth, not a penalty.
///  * Retention never changes mastery; it only schedules reviews.
/// 2: confidence counts each distinct question once, without recency.
const masteryFormulaVersion = 2;

/// The stand-in objectives for a question's topic tags: each tag cut to
/// its depth-2 topic, duplicates dropped, primary first. Must match
/// `submit_attempts` in `supabase/mastery.sql`.
List<String> objectivesFor(List<String> topicIds) {
  final out = <String>[];
  for (final id in topicIds) {
    final parts = id.split('/');
    final o = parts.length > 3 ? parts.take(3).join('/') : id;
    if (!out.contains(o)) out.add(o);
  }
  return out;
}

/// How the questions were asked. The weight is factor m.
enum AttemptMode {
  quickPractice('quick_practice', 0.5),
  topicAssessment('topic_assessment', 1),
  diagnostic('diagnostic', 1),
  examDrill('exam_drill', 1),
  mock('mock', 1),
  revision('revision', 0.5),
  duel('duel', 0);

  const AttemptMode(this.wire, this.weight);

  /// Name stored on the server.
  final String wire;
  final double weight;

  static AttemptMode fromWire(String s) =>
      values.firstWhere((m) => m.wire == s, orElse: () => quickPractice);
}

/// Has the student seen this question before? Factor f.
enum Familiarity {
  first('first', 1),
  repeat('repeat', 0.5),
  repeatRecent('repeat_24h', 0.25);

  const Familiarity(this.wire, this.weight);
  final String wire;
  final double weight;

  static Familiarity fromWire(String s) =>
      values.firstWhere((f) => f.wire == s, orElse: () => first);
}

/// Adjudicated validity. Attempts made on this phone are always [valid];
/// the server may later exclude or void some.
enum Validity { valid, underReview, remarked, excluded, voided }

enum MasteryLevel {
  notAssessed('Not assessed'),
  emerging('Emerging'),
  developing('Developing'),
  secure('Secure'),
  mastered('Mastered');

  const MasteryLevel(this.label);
  final String label;

  String get wire => switch (this) {
    notAssessed => 'not_assessed',
    _ => name,
  };

  static MasteryLevel fromWire(String s) => s == 'not_assessed'
      ? notAssessed
      : values.firstWhere((l) => l.name == s, orElse: () => notAssessed);
}

/// Highest difficulty band demonstrated reliably.
enum Depth {
  none('None yet'),
  basic('Basic'),
  intermediate('Intermediate'),
  advanced('Advanced');

  const Depth(this.label);
  final String label;
}

enum EvidenceStatus {
  notAssessed('Not assessed'),
  insufficient('Insufficient evidence'),
  supports('Supports understanding'),
  gap('Shows a gap');

  const EvidenceStatus(this.label);
  final String label;

  static EvidenceStatus fromWire(String s) => switch (s) {
    'insufficient' => insufficient,
    'supports' => supports,
    'gap' => gap,
    _ => notAssessed,
  };
}

/// Review intervals in days, by review stage 0 to 6.
const reviewIntervals = [1, 3, 7, 14, 30, 60, 120];

/// Expected seconds for a question until questions carry their own.
const defaultExpectedMs = 30000;

/// One answer: the evidence. Never edited once made.
class Attempt {
  const Attempt({
    required this.id,
    required this.sessionId,
    required this.questionId,
    required this.objectives,
    required this.choice,
    required this.score,
    required this.responseMs,
    required this.mode,
    required this.familiarity,
    required this.answeredAt,
    this.hinted = false,
    this.multipleChoice = true,
    this.difficulty,
    this.response,
    this.synced = false,
  });

  /// Made on the phone; the server stores each id once.
  final String id;
  final String sessionId;
  final String questionId;

  /// Objective (topic) ids copied at answer time, primary first.
  final List<String> objectives;

  /// Option chosen, or -1 when time ran out. 0 for a typed answer.
  final int choice;

  /// What the student typed, for a typed question; null otherwise.
  final String? response;

  /// Marks earned over marks available, 0 to 1.
  final double score;
  final int responseMs;
  final AttemptMode mode;
  final Familiarity familiarity;
  final DateTime answeredAt;
  final bool hinted;
  final bool multipleChoice;
  final Difficulty? difficulty;

  /// Accepted by the server.
  final bool synced;

  Attempt markSynced() => Attempt(
    id: id,
    sessionId: sessionId,
    questionId: questionId,
    objectives: objectives,
    choice: choice,
    score: score,
    responseMs: responseMs,
    mode: mode,
    familiarity: familiarity,
    answeredAt: answeredAt,
    hinted: hinted,
    multipleChoice: multipleChoice,
    difficulty: difficulty,
    response: response,
    synced: true,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    's': sessionId,
    'q': questionId,
    'o': objectives,
    'c': choice,
    'sc': score,
    'ms': responseMs,
    'm': mode.wire,
    'f': familiarity.wire,
    'at': answeredAt.toUtc().toIso8601String(),
    if (hinted) 'h': true,
    if (!multipleChoice) 'mc': false,
    if (difficulty != null) 'd': difficulty!.name,
    if (response != null) 'r': response,
    if (synced) 'ok': true,
  };

  factory Attempt.fromJson(Map<String, dynamic> j) => Attempt(
    id: j['id'] as String,
    sessionId: j['s'] as String,
    questionId: j['q'] as String,
    objectives: (j['o'] as List).cast<String>(),
    choice: j['c'] as int,
    score: (j['sc'] as num).toDouble(),
    responseMs: j['ms'] as int,
    mode: AttemptMode.fromWire(j['m'] as String),
    familiarity: Familiarity.fromWire(j['f'] as String),
    answeredAt: DateTime.parse(j['at'] as String),
    hinted: j['h'] as bool? ?? false,
    multipleChoice: j['mc'] as bool? ?? true,
    difficulty: switch (j['d']) {
      final String d => Difficulty.values.byName(d),
      _ => null,
    },
    response: j['r'] as String?,
    synced: j['ok'] as bool? ?? false,
  );
}

/// An attempt's contribution to one objective, with every factor, so the
/// app can answer "why?".
class WeightedAttempt {
  const WeightedAttempt({
    required this.questionId,
    required this.answeredAt,
    required this.score,
    required this.mode,
    required this.familiarity,
    required this.hinted,
    required this.multipleChoice,
    required this.difficulty,
    required this.secondary,
    required this.m,
    required this.f,
    required this.h,
    required this.c,
    required this.g,
    required this.recency,
    required this.weight,
    this.validity = Validity.valid,
  });

  final String questionId;
  final DateTime answeredAt;
  final double score;
  final AttemptMode mode;
  final Familiarity familiarity;
  final bool hinted;
  final bool multipleChoice;
  final Difficulty? difficulty;
  final bool secondary;
  final double m, f, h, c, g, recency, weight;
  final Validity validity;

  bool get correct => score >= 0.8;
  bool get rapidGuess => g < 1;
  bool get counted => weight > 0;

  /// Plain-words reasons this attempt counts for less than a full one.
  List<String> get reasons => [
    if (validity == Validity.excluded || validity == Validity.voided)
      'Removed after a review of the question'
    else if (m == 0)
      'Duels don\'t count towards mastery'
    else ...[
      if (m < 1) 'Practice counts half',
      if (familiarity == Familiarity.repeat) 'Seen this question before',
      if (familiarity == Familiarity.repeatRecent)
        'Seen this question in the last 24 hours',
      if (hinted) 'Used a hint',
      if (c < 1) 'Multiple choice can be guessed',
      if (rapidGuess) 'Answered very fast',
      if (secondary) 'Only partly about this topic',
      if (recency < 1) 'Older answer',
    ],
  ];

  factory WeightedAttempt.fromServer(Map<String, dynamic> r) {
    double d(String k) => (r[k] as num).toDouble();
    return WeightedAttempt(
      questionId: r['question_id'] as String,
      answeredAt: DateTime.parse(r['answered_at'] as String),
      score: d('score'),
      mode: AttemptMode.fromWire(r['mode'] as String),
      familiarity: Familiarity.fromWire(r['familiarity'] as String),
      hinted: r['hinted'] as bool,
      multipleChoice: r['question_format'] == 'mcq',
      difficulty: switch (r['difficulty']) {
        final String s => Difficulty.values.byName(s),
        _ => null,
      },
      secondary: r['secondary'] as bool,
      m: d('m'),
      f: d('f'),
      h: d('h'),
      c: d('c'),
      g: d('g'),
      recency: d('recency'),
      weight: d('weight'),
      validity: switch (r['validity']) {
        'under_review' => Validity.underReview,
        'remarked' => Validity.remarked,
        'excluded' => Validity.excluded,
        'voided' => Validity.voided,
        _ => Validity.valid,
      },
    );
  }
}

/// The knowledge model for one student and one objective.
class ObjectiveState {
  const ObjectiveState({
    required this.objectiveId,
    required this.estimate,
    required this.confidence,
    required this.depth,
    required this.level,
    required this.evidence,
    required this.countedAttempts,
    required this.distinctQuestions,
    this.reviewStage,
    this.nextReview,
    this.lastSuccess,
    this.bestLevel = MasteryLevel.notAssessed,
    this.formulaVersion = masteryFormulaVersion,
    this.provisional = false,
  });

  final String objectiveId;

  /// 0 to 100. 50 with no evidence.
  final double estimate;

  /// 0 to 1: how much evidence supports the estimate.
  final double confidence;
  final Depth depth;
  final MasteryLevel level;
  final EvidenceStatus evidence;
  final int countedAttempts;
  final int distinctQuestions;

  /// 0 to 6, or null before the objective first reached Developing.
  final int? reviewStage;
  final DateTime? nextReview;
  final DateTime? lastSuccess;
  final MasteryLevel bestLevel;
  final int formulaVersion;

  /// Worked out on the phone and not yet confirmed by the server.
  final bool provisional;

  bool get assessed => level != MasteryLevel.notAssessed;

  bool dueForReview(DateTime now) =>
      nextReview != null && !now.isBefore(nextReview!);

  /// How likely the student can recall it now: 0.9 on the review date,
  /// falling after it. Null before reviews start. Never changes mastery.
  double? retention(DateTime now) {
    final stage = reviewStage, last = lastSuccess;
    if (stage == null || last == null) return null;
    final days = now.difference(last).inMinutes / (24 * 60);
    return math.pow(0.9, math.max(0, days) / reviewIntervals[stage]).toDouble();
  }

  factory ObjectiveState.fromServer(Map<String, dynamic> r) => ObjectiveState(
    objectiveId: r['objective_id'] as String,
    estimate: (r['estimate'] as num).toDouble(),
    confidence: (r['confidence'] as num).toDouble(),
    depth: Depth.values[(r['depth'] as num).toInt()],
    level: MasteryLevel.fromWire(r['level'] as String),
    evidence: EvidenceStatus.fromWire(r['evidence_status'] as String),
    countedAttempts: (r['counted_attempts'] as num).toInt(),
    distinctQuestions: (r['distinct_questions'] as num).toInt(),
    reviewStage: (r['review_stage'] as num?)?.toInt(),
    nextReview: _date(r['next_review_at']),
    lastSuccess: _date(r['last_success_at']),
    bestLevel: MasteryLevel.fromWire(
      r['best_level'] as String? ?? 'not_assessed',
    ),
    formulaVersion: (r['formula_version'] as num?)?.toInt() ?? 1,
  );

  Map<String, dynamic> toServerJson() => {
    'objective_id': objectiveId,
    'estimate': estimate,
    'confidence': confidence,
    'depth': depth.index,
    'level': level.wire,
    'evidence_status': switch (evidence) {
      EvidenceStatus.notAssessed => 'not_assessed',
      final e => e.name,
    },
    'counted_attempts': countedAttempts,
    'distinct_questions': distinctQuestions,
    'review_stage': reviewStage,
    'next_review_at': nextReview?.toUtc().toIso8601String(),
    'last_success_at': lastSuccess?.toUtc().toIso8601String(),
    'best_level': bestLevel.wire,
    'formula_version': formulaVersion,
  };

  static DateTime? _date(Object? v) => v is String ? DateTime.parse(v) : null;
}

/// The v0 formula. Pure functions over a student's attempts.
abstract final class MasteryEngine {
  /// Factor g: faster than 20% of the expected time and under 5 seconds.
  /// Only multiple choice: a typed answer can't be guessed in a tap.
  static bool isRapidGuess(Attempt a) =>
      a.multipleChoice &&
      a.choice >= 0 &&
      a.responseMs < 5000 &&
      a.responseMs < 0.2 * defaultExpectedMs;

  /// Every attempt on [objectiveId] with its factors, in answer order
  /// (oldest first). [all] is every attempt the student made, any order.
  static List<WeightedAttempt> weigh(String objectiveId, List<Attempt> all) {
    final mine = [
      for (final a in all)
        if (a.objectives.contains(objectiveId)) a,
    ]..sort(_byTime);
    final base = [for (final a in mine) _baseWeight(a, objectiveId)];
    final out = List<WeightedAttempt?>.filled(mine.length, null);
    var k = 0;
    for (var i = mine.length - 1; i >= 0; i--) {
      final a = mine[i];
      final counted = base[i] > 0;
      final r = counted ? math.max(0.1, math.pow(0.85, k).toDouble()) : 0.0;
      if (counted) k++;
      out[i] = WeightedAttempt(
        questionId: a.questionId,
        answeredAt: a.answeredAt,
        score: a.score,
        mode: a.mode,
        familiarity: a.familiarity,
        hinted: a.hinted,
        multipleChoice: a.multipleChoice,
        difficulty: a.difficulty,
        secondary: a.objectives.first != objectiveId,
        m: a.mode.weight,
        f: a.familiarity.weight,
        h: a.hinted ? 0.5 : 1,
        c: a.multipleChoice ? 0.6 : 1,
        g: isRapidGuess(a) ? 0.25 : 1,
        recency: r,
        weight: base[i] * r,
      );
    }
    return out.cast<WeightedAttempt>();
  }

  /// The knowledge-model state of [objectiveId] from [all] the student's
  /// attempts, or null when none are about it.
  static ObjectiveState? state(String objectiveId, List<Attempt> all) {
    final mine = [
      for (final a in all)
        if (a.objectives.contains(objectiveId)) a,
    ]..sort(_byTime);
    if (mine.isEmpty) return null;
    final base = [for (final a in mine) _baseWeight(a, objectiveId)];

    // Review schedule: starts when the objective first reaches Developing;
    // after that, a counted attempt on or after the review date is a review.
    int? stage;
    DateTime? next, lastOk;
    for (var i = 0; i < mine.length; i++) {
      if (base[i] <= 0) continue;
      final a = mine[i];
      if (a.score >= 0.8) lastOk = a.answeredAt;
      if (stage == null) {
        final s = _compute(mine, base, i + 1);
        if (s.level.index >= MasteryLevel.developing.index) {
          stage = 0;
          next = a.answeredAt.add(Duration(days: reviewIntervals[0]));
        }
      } else if (!a.answeredAt.isBefore(next!)) {
        stage = a.score >= 0.8
            ? math.min(6, stage + 1)
            : math.max(0, stage - 2);
        next = a.answeredAt.add(Duration(days: reviewIntervals[stage]));
      }
    }

    final s = _compute(mine, base, mine.length);
    final evidence = s.counted == 0
        ? EvidenceStatus.notAssessed
        : s.level == MasteryLevel.notAssessed
        ? EvidenceStatus.insufficient
        // Difficulty bands stand in for question categories for now.
        : s.estimate < 55 && s.confidence >= 0.4 && s.bandsSeen > 1
        ? EvidenceStatus.gap
        : s.estimate >= 55
        ? EvidenceStatus.supports
        : EvidenceStatus.insufficient;
    return ObjectiveState(
      objectiveId: objectiveId,
      estimate: s.estimate,
      confidence: s.confidence,
      depth: s.depth,
      level: s.level,
      evidence: evidence,
      countedAttempts: s.counted,
      distinctQuestions: s.distinctQuestions,
      reviewStage: stage,
      nextReview: next,
      lastSuccess: lastOk,
      bestLevel: s.level,
      provisional: true,
    );
  }

  static int _byTime(Attempt a, Attempt b) {
    final t = a.answeredAt.compareTo(b.answeredAt);
    return t != 0 ? t : a.id.compareTo(b.id);
  }

  static double _baseWeight(Attempt a, String objectiveId) =>
      a.mode.weight *
      a.familiarity.weight *
      (a.hinted ? 0.5 : 1) *
      (a.multipleChoice ? 0.6 : 1) *
      (isRapidGuess(a) ? 0.25 : 1) *
      (a.objectives.first == objectiveId ? 1 : 0.5);

  static int _band(Difficulty? d) => switch (d) {
    Difficulty.hard => 3,
    Difficulty.medium => 2,
    _ => 1,
  };

  /// `mastery_v0` over the first [n] attempts of [mine] (answer order).
  static ({
    double estimate,
    double confidence,
    Depth depth,
    MasteryLevel level,
    int distinctQuestions,
    int counted,
    int bandsSeen,
  })
  _compute(List<Attempt> mine, List<double> base, int n) {
    var sw = 0.0, sws = 0.0;
    final best = <String, double>{};
    var k = 0;
    final questions = <String>{};
    final bands = <int>{};
    for (var i = n - 1; i >= 0; i--) {
      if (base[i] <= 0) continue;
      final w = base[i] * math.max(0.1, math.pow(0.85, k).toDouble());
      sw += w;
      sws += w * mine[i].score;
      best[mine[i].questionId] = math.max(
        best[mine[i].questionId] ?? 0,
        base[i],
      );
      k++;
      questions.add(mine[i].questionId);
      bands.add(_band(mine[i].difficulty));
    }
    final q = questions.length;
    final estimate = 100 * (1 + sws) / (2 + sw);
    // Recency shapes the estimate only, so old evidence still counts. Each
    // distinct question counts once (its best weight): repeats show memory.
    final evidence = best.values.fold(0.0, (a, b) => a + b);
    final confidence = evidence / (evidence + 4) * math.min(1, q / 4);

    // Depth: two distinct questions scored 0.8+ at first sight without a
    // hint in the band; Advanced also needs one that isn't multiple choice.
    var depth = 0;
    for (var b = 1; b <= 3; b++) {
      final ok = <String>{};
      var open = false;
      for (var i = 0; i < n; i++) {
        final a = mine[i];
        if (base[i] > 0 &&
            a.familiarity == Familiarity.first &&
            !a.hinted &&
            _band(a.difficulty) == b &&
            a.score >= 0.8) {
          ok.add(a.questionId);
          if (!a.multipleChoice) open = true;
        }
      }
      if (ok.length >= 2 && (b < 3 || open)) depth = b;
    }

    final level = q < 3 || confidence < 0.3
        ? MasteryLevel.notAssessed
        : estimate >= 85 && depth == 3 && confidence >= 0.7
        ? MasteryLevel.mastered
        : estimate >= 70 && depth >= 2 && confidence >= 0.5
        ? MasteryLevel.secure
        : estimate >= 40
        ? MasteryLevel.developing
        : MasteryLevel.emerging;
    return (
      estimate: estimate,
      confidence: confidence,
      depth: Depth.values[depth],
      level: level,
      distinctQuestions: q,
      counted: k,
      bandsSeen: bands.length,
    );
  }
}

/// Roll-up of a topic from the objectives under it. Topic figures are never
/// scored on their own.
class TopicRollup {
  const TopicRollup(this.states);

  /// States of objectives at or under the topic that have any evidence.
  final List<ObjectiveState> states;

  List<ObjectiveState> get assessed => [
    for (final s in states)
      if (s.assessed) s,
  ];

  bool get hasEvidence => states.isNotEmpty;
  bool get provisional => states.any((s) => s.provisional);

  /// Mean estimate of the assessed objectives, or null when none are.
  double? get estimate {
    final a = assessed;
    if (a.isEmpty) return null;
    return a.map((s) => s.estimate).reduce((x, y) => x + y) / a.length;
  }

  /// For a single objective, its level; otherwise the lowest assessed
  /// level (the weakest link), or Not assessed.
  MasteryLevel get level {
    final a = assessed;
    if (a.isEmpty) return MasteryLevel.notAssessed;
    return a.map((s) => s.level).reduce((x, y) => x.index <= y.index ? x : y);
  }

  int count(MasteryLevel l) => states.where((s) => s.level == l).length;
}
