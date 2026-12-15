import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable, debugPrint;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/mastery.dart';
import '../core/mastery_engine.dart';
import '../core/models.dart';
import '../core/scoring.dart';
import '../data/exam_subjects.dart';
import '../data/syllabus_topic.dart';
import 'backend.dart';
import 'question_sync.dart';
import 'ranked_overview.dart';

export '../core/scoring.dart' show Points, Xp;

class AppState extends ChangeNotifier {
  AppState({
    required this.backend,
    required this.prefs,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    final raw = prefs.getString(_profileKey);
    if (raw != null) {
      try {
        _profile = PlayerProfile.decode(raw);
      } catch (_) {
        _profile = null; // Corrupt data: fall back to onboarding.
      }
    }
    _themeMode = ValueNotifier(switch (prefs.getString(_themeKey)) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    });
    _recent = prefs.getStringList(_recentKey) ?? const [];
    _pending = [
      for (final raw in prefs.getStringList(_pendingKey) ?? const <String>[])
        ?_tryDecode(raw),
    ];
    try {
      _mastery = MasteryLog.decode(prefs.getString(_masteryKey) ?? '{}');
    } catch (_) {
      _mastery = MasteryLog(); // Corrupt data: start the log again.
    }
    _attempts = [
      for (final raw in prefs.getStringList(_attemptsKey) ?? const <String>[])
        ?_tryAttempt(raw),
    ];
    try {
      final raw = jsonDecode(prefs.getString(_statesKey) ?? '[]') as List;
      _serverStates = {
        for (final r in raw.cast<Map<String, dynamic>>())
          r['objective_id'] as String: ObjectiveState.fromServer(r),
      };
    } catch (_) {
      _serverStates = {}; // Refetched from the server on the next sync.
    }
    _questions = QuestionSync(backend: backend, prefs: prefs)..load();
  }

  static Attempt? _tryAttempt(String raw) {
    try {
      return Attempt.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static ActivitySubmission? _tryDecode(String raw) {
    try {
      return ActivitySubmission.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  static const _profileKey = 'profile.v1';

  /// Device preferences, stored apart from the profile so the profile
  /// format is unchanged.
  static const _themeKey = 'settings.themeMode';
  static const _recentKey = 'recent.v1';
  static const _recentLimit = 6;

  /// Finished activities the server hasn't confirmed yet (e.g. offline).
  static const _pendingKey = 'pending.v1';

  /// Answers per syllabus topic (see `core/mastery.dart`). Kept apart from
  /// the profile so the profile format is unchanged.
  static const _masteryKey = 'mastery.v1';

  /// Every answer as evidence for the mastery engine
  /// (`core/mastery_engine.dart`), oldest first, until the server has it.
  static const _attemptsKey = 'attempts.v1';
  static const _attemptLimit = 3000;

  /// The server's knowledge model, last fetched.
  static const _statesKey = 'objectiveStates.v1';

  /// A gap this long between answers starts a new session.
  static const _sessionGap = Duration(minutes: 30);

  final ArenaBackend backend;
  final SharedPreferences prefs;
  final DateTime Function() _clock;
  PlayerProfile? _profile;

  late final ValueNotifier<ThemeMode> _themeMode;
  late List<String> _recent;
  late List<ActivitySubmission> _pending;

  /// Downloads corrected and new questions (see `question_sync.dart`).
  late final QuestionSync _questions;
  late MasteryLog _mastery;
  late List<Attempt> _attempts;
  late Map<String, ObjectiveState> _serverStates;

  /// Derived from [_attempts] and [_serverStates]; cleared when either
  /// changes.
  final Map<String, ObjectiveState?> _localStates = {};
  Set<String>? _pendingObjectives;
  Set<String>? _knownObjectives;
  final Map<AttemptMode, ({String id, DateTime started, DateTime last})>
  _sessions = {};
  Future<void>? _sendingAttempts;
  Future<void>? _flushing;
  final _random = Random.secure();

  ThemeMode get themeMode => _themeMode.value;
  ValueListenable<ThemeMode> get themeModeListenable => _themeMode;

  Future<void> setThemeMode(ThemeMode mode) async {
    if (mode == _themeMode.value) return;
    _themeMode.value = mode;
    notifyListeners();
    await prefs.setString(_themeKey, mode.name);
  }

  /// Activity ids the player opened most recently, newest first.
  List<String> get recentActivities => _recent;

  /// Remembers that the player opened activity [id] (see `core/catalog.dart`).
  Future<void> recordVisit(String id) async {
    _recent = [
      id,
      ..._recent.where((r) => r != id),
    ].take(_recentLimit).toList();
    notifyListeners();
    await prefs.setStringList(_recentKey, _recent);
  }

  PlayerProfile? get profileOrNull => _profile;
  PlayerProfile get profile => _profile!;
  bool get isOnboarded => _profile != null;

  DateTime get now => _clock();
  String get today => dayKey(now);
  int get todaySeed => daySeed(now);

  bool get playedDailyToday =>
      _profile?.dailyScores.containsKey(today) ?? false;
  int? get todayScore => _profile?.dailyScores[today];

  /// The streak shown to the player: it lapses if yesterday was missed.
  int get currentStreak {
    final p = _profile;
    if (p == null || p.lastDailyDay == null) return 0;
    final yesterday = dayKey(now.subtract(const Duration(days: 1)));
    return (p.lastDailyDay == today || p.lastDailyDay == yesterday)
        ? p.streak
        : 0;
  }

  /// Profiles from before level and subjects were asked for.
  bool get needsDetails => _profile?.needsDetails ?? false;

  /// Activities waiting to reach the server.
  int get pendingCount => _pending.length;

  Future<void> createProfile({
    required String name,
    required String school,
    required String region,
    required String nation,
    StudyLevel? level,
    List<String> subjects = const [],
  }) async {
    _profile = PlayerProfile(
      name: name.trim(),
      school: school.trim(),
      region: region.trim(),
      nation: nation.trim(),
      level: level,
      subjects: [...subjects],
    );
    await _save();
    _publish();
    // A returning student (e.g. after a reset) gets their XP and today's
    // Daily Challenge back from the server.
    unawaited(syncWithServer());
  }

  Future<void> updateProfile({
    required String name,
    required String school,
    required String region,
    required String nation,
    StudyLevel? level,
    List<String>? subjects,
  }) async {
    profile
      ..name = name.trim()
      ..school = school.trim()
      ..region = region.trim()
      ..nation = nation.trim()
      ..level = level ?? profile.level
      ..subjects = subjects == null ? profile.subjects : [...subjects];
    await _save();
    _publish();
  }

  /// Records the Daily Challenge. Only the first attempt each day counts,
  /// on the phone and on the server.
  Future<void> completeDaily(int score, {Duration? duration}) async {
    final p = profile;
    if (p.dailyScores.containsKey(today)) return;
    _markDailyPlayed(p, score);
    p.xp += Xp.forDaily(score);
    await _save();
    await _submit(ActivityKind.daily, 'daily', score, duration);
  }

  void _markDailyPlayed(PlayerProfile p, int score) {
    final yesterday = dayKey(now.subtract(const Duration(days: 1)));
    p.streak = p.lastDailyDay == yesterday ? p.streak + 1 : 1;
    p.lastDailyDay = today;
    p.dailyScores[today] = score;
  }

  /// How well the student knows each syllabus topic.
  MasteryLog get mastery => _mastery;

  /// BEC syllabus codes of the student's subjects.
  List<String> get subjectCodes => [
    for (final id in _profile?.subjects ?? const <String>[])
      ?examSubjectById(id)?.code,
  ];

  /// Counts a quiz answer towards accuracy and, as evidence, towards the
  /// mastery of every topic the question is tagged with. [choice] is the
  /// option picked (-1 when time ran out), [response] what was typed for a
  /// typed question, and [responseMs] how long it took.
  Future<void> recordAnswer(
    Question question, {
    required bool correct,
    int? choice,
    String? response,
    int responseMs = 0,
    AttemptMode mode = AttemptMode.quickPractice,
  }) async {
    profile.questionsAnswered++;
    if (correct) profile.questionsCorrect++;
    _mastery.record(question, correct: correct, day: today);

    final at = now.toUtc();
    final prev = _attempts.lastWhereOrNull((a) => a.questionId == question.id);
    _attempts.add(
      Attempt(
        id: _newId(),
        sessionId: _session(mode, at),
        questionId: question.id,
        objectives: objectivesFor(question.topics),
        choice:
            choice ??
            (!question.isMultipleChoice
                ? 0
                : correct
                ? question.answerIndex
                : -1),
        score: correct ? 1 : 0,
        responseMs: responseMs.clamp(0, 3600000),
        mode: mode,
        familiarity: prev == null
            ? Familiarity.first
            : at.difference(prev.answeredAt) < const Duration(hours: 24)
            ? Familiarity.repeatRecent
            : Familiarity.repeat,
        answeredAt: at,
        multipleChoice: question.isMultipleChoice,
        difficulty: question.difficulty,
        response: question.isMultipleChoice ? null : response,
      ),
    );
    _trimAttempts();
    _derivedChanged();
    await prefs.setString(_masteryKey, _mastery.encode());
    await _saveAttempts();
    await _save();
    unawaited(_sendAttempts());
  }

  /// The session for [mode], continuing the last one unless there was a
  /// long gap.
  String _session(AttemptMode mode, DateTime at) {
    final s = _sessions[mode];
    if (s != null && at.difference(s.last) < _sessionGap) {
      _sessions[mode] = (id: s.id, started: s.started, last: at);
      return s.id;
    }
    final id = _newId();
    _sessions[mode] = (id: id, started: at, last: at);
    return id;
  }

  /// Keeps the log bounded: drops the oldest answers the server already
  /// has, and only then the oldest of the rest.
  void _trimAttempts() {
    var extra = _attempts.length - _attemptLimit;
    if (extra <= 0) return;
    _attempts.removeWhere((a) => a.synced && extra-- > 0);
    if (_attempts.length > _attemptLimit) {
      _attempts.removeRange(0, _attempts.length - _attemptLimit);
    }
  }

  void _derivedChanged() {
    _localStates.clear();
    _pendingObjectives = null;
    _knownObjectives = null;
  }

  Set<String> get _unsentObjectives => _pendingObjectives ??= {
    for (final a in _attempts)
      if (!a.synced) ...a.objectives,
  };

  Set<String> get _known => _knownObjectives ??= {
    ..._serverStates.keys,
    for (final a in _attempts) ...a.objectives,
  };

  /// Answers not yet accepted by the server.
  int get unsyncedAnswers => _attempts.where((a) => !a.synced).length;

  /// The knowledge-model state of one objective, or null with no evidence.
  /// The server's figure wins; the phone's own (marked provisional) shows
  /// while answers on it are still waiting to be sent.
  ObjectiveState? objectiveState(String objectiveId) {
    final server = _serverStates[objectiveId];
    if (server != null && !_unsentObjectives.contains(objectiveId)) {
      return server;
    }
    return _localStates.putIfAbsent(
          objectiveId,
          () => MasteryEngine.state(objectiveId, _attempts),
        ) ??
        server;
  }

  /// A topic rolled up from the objectives at and under it.
  TopicRollup rollup(String topicId) {
    final prefix = '$topicId/';
    return TopicRollup([
      for (final id in _known)
        if (id == topicId || id.startsWith(prefix)) ?objectiveState(id),
    ]);
  }

  /// One clear next step per objective, in the spec's priority order:
  /// due for review, below Secure, too little evidence, then stretch.
  /// Steps that need data the app doesn't have yet (prerequisite gaps,
  /// misconceptions, declared status) come later.
  List<NextStep> nextSteps(Iterable<String> subjectCodes, {int limit = 3}) {
    final codes = subjectCodes.toSet();
    final steps = <NextStep>[];
    for (final id in _known) {
      final topic = topicById(id);
      if (topic == null || !codes.contains(topic.subjectCode)) continue;
      final s = objectiveState(id);
      if (s == null) continue;
      // Below Secure because the answers are weak is "needs work"; below
      // Secure only for want of evidence (a high estimate, low confidence)
      // is a call to check what they know, never a weakness.
      final reason = s.dueForReview(now)
          ? StepReason.dueForReview
          : s.level == MasteryLevel.emerging ||
                (s.level == MasteryLevel.developing && s.estimate < 70)
          ? StepReason.needsWork
          : s.level == MasteryLevel.notAssessed ||
                s.level == MasteryLevel.developing
          ? StepReason.lowConfidence
          : s.level == MasteryLevel.secure && s.depth != Depth.advanced
          ? StepReason.stretch
          : null;
      if (reason != null) steps.add(NextStep(topic, s, reason));
    }
    steps.sort((a, b) {
      final p = a.reason.index.compareTo(b.reason.index);
      if (p != 0) return p;
      return switch (a.reason) {
        StepReason.dueForReview => a.state.nextReview!.compareTo(
          b.state.nextReview!,
        ),
        StepReason.needsWork => a.state.estimate.compareTo(b.state.estimate),
        StepReason.lowConfidence => b.state.confidence.compareTo(
          a.state.confidence,
        ),
        StepReason.stretch => a.topic.id.compareTo(b.topic.id),
      };
    });
    return steps.take(limit).toList();
  }

  /// Every answer behind [objectiveId]'s figure, newest first, with its
  /// weight. From the server when its figure is the one shown.
  Future<List<WeightedAttempt>> explainMastery(String objectiveId) async {
    if (_serverStates.containsKey(objectiveId) &&
        !_unsentObjectives.contains(objectiveId)) {
      try {
        return await backend.explainMastery(objectiveId);
      } catch (e) {
        debugPrint('Explanation from the phone instead: $e');
      }
    }
    return MasteryEngine.weigh(objectiveId, _attempts).reversed.toList();
  }

  /// Sends unsent answers, one session at a time. One send at a time.
  Future<void> _sendAttempts() => _sendingAttempts ??= _pushAttempts()
      .whenComplete(() => _sendingAttempts = null);

  Future<void> _pushAttempts() async {
    while (true) {
      final p = _profile;
      if (p == null) return;
      final unsent = [
        for (final a in _attempts)
          if (!a.synced) a,
      ];
      if (unsent.isEmpty) return;
      final sid = unsent.first.sessionId;
      final batch = [
        for (final a in unsent)
          if (a.sessionId == sid) a,
      ].take(100).toList();
      final session = AttemptSession(
        id: sid,
        mode: batch.first.mode,
        startedAt: batch.first.answeredAt,
      );
      final AttemptSyncResult result;
      try {
        result = await backend.submitAttempts(p, session, batch);
      } catch (e) {
        debugPrint('Answers not sent yet: $e');
        return; // Offline, or the server can't take them yet.
      }
      if (_profile != p) return;
      final sent = {for (final a in batch) a.id};
      _attempts = [
        for (final a in _attempts)
          if (!result.rejected.contains(a.id))
            sent.contains(a.id) ? a.markSynced() : a,
      ];
      for (final s in result.states) {
        _serverStates[s.objectiveId] = s;
      }
      _derivedChanged();
      await _saveAttempts();
      await _saveStates();
      notifyListeners();
    }
  }

  /// Replaces the cached knowledge model with the server's.
  Future<void> _refreshStates() async {
    if (_attempts.any((a) => !a.synced)) return;
    try {
      final states = await backend.fetchObjectiveStates();
      _serverStates = {for (final s in states) s.objectiveId: s};
      _derivedChanged();
      await _saveStates();
      notifyListeners();
    } catch (e) {
      debugPrint('Could not fetch mastery: $e');
    }
  }

  Future<void> _saveAttempts() => prefs.setStringList(_attemptsKey, [
    for (final a in _attempts) jsonEncode(a.toJson()),
  ]);

  Future<void> _saveStates() => prefs.setString(
    _statesKey,
    jsonEncode([for (final s in _serverStates.values) s.toServerJson()]),
  );

  /// Records a practice game. Returns true for a new personal best.
  Future<bool> recordPractice(
    String gameId,
    int score, {
    Duration? duration,
  }) async {
    final p = profile;
    final best = p.bestScores[gameId] ?? 0;
    final isBest = score > best;
    if (isBest) p.bestScores[gameId] = score;
    p.xp += Xp.forPractice(score);
    await _save();
    await _submit(ActivityKind.practice, gameId, score, duration);
    return isBest;
  }

  Future<void> recordDuel({
    required bool won,
    int score = 0,
    Duration? duration,
  }) async {
    final p = profile;
    p.duelsPlayed++;
    if (won) p.duelsWon++;
    p.xp += won ? Xp.duelWin : Xp.duelLoss;
    await _save();
    await _submit(
      ActivityKind.duel,
      backend.simulatedDuels ? 'duel_simulated' : 'duel',
      score,
      duration,
      won: won,
    );
  }

  Future<void> markNoteRead(String id, {Duration? duration}) async {
    if (profile.notesRead.add(id)) {
      profile.xp += Xp.noteRead;
      await _save();
      await _submit(ActivityKind.note, 'note:$id', 0, duration);
    }
  }

  /// Clears progress on this phone and returns to sign-up. What the server
  /// holds (XP, Daily Challenge scores, weekly points) stays with the
  /// account and comes back after sign-up, so a reset can't be used to
  /// replay today's Daily Challenge.
  Future<void> resetProgress() async {
    _profile = null;
    _ranked = null;
    _recent = const [];
    _mastery = MasteryLog();
    _attempts = [];
    _serverStates = {};
    _sessions.clear();
    _derivedChanged();
    await prefs.remove(_profileKey);
    await prefs.remove(_recentKey);
    await prefs.remove(_masteryKey);
    await prefs.remove(_attemptsKey);
    await prefs.remove(_statesKey);
    notifyListeners();
  }

  /// Downloads changed questions, sends queued activities, then adopts the
  /// server's XP and today's Daily Challenge score. Safe to call any time;
  /// does nothing offline.
  Future<void> syncWithServer() async {
    await _refreshQuestions();
    final p = _profile;
    if (p == null) return;
    await _flushPending();
    await _sendAttempts();
    if (_profile == p) await _refreshStates();
    if (_pending.isNotEmpty || _profile != p) return;
    try {
      final standing = await backend.fetchStanding(today);
      if (standing == null || _profile != p) return;
      p.xp = standing.xp;
      final serverScore = standing.todayScore;
      if (serverScore != null) {
        if (!p.dailyScores.containsKey(today)) _markDailyPlayed(p, 0);
        p.dailyScores[today] = serverScore;
      }
      await _save();
    } catch (e) {
      debugPrint('Could not refresh from the server: $e');
    }
  }

  Future<void> _refreshQuestions() async {
    try {
      if (await _questions.refresh()) notifyListeners();
    } catch (e) {
      debugPrint('Could not download questions: $e');
    }
  }

  Future<void> _submit(
    ActivityKind kind,
    String activityId,
    int score,
    Duration? duration, {
    bool? won,
  }) async {
    _pending.add(
      ActivitySubmission(
        id: _newId(),
        kind: kind,
        activityId: activityId,
        score: score,
        duration: duration ?? Duration.zero,
        playedAt: now,
        won: won,
      ),
    );
    await _savePending();
    // In the background: results screens must not wait on the network.
    unawaited(_flushPending());
  }

  /// A leaderboard, after sending anything still queued so the player's
  /// latest points are on it.
  Future<List<LeaderboardEntry>> leaderboard({
    required LeaderboardScope scope,
    required LeaderboardPeriod period,
  }) async {
    await _flushPending();
    return backend.leaderboard(
      me: profile,
      scope: scope,
      period: period,
      day: today,
    );
  }

  RankedOverview? _ranked;
  bool _rankedFailed = false;

  /// Ranked ladders and runs; null until they have loaded once.
  RankedOverview? get ranked => _ranked;

  /// True when they have never loaded and the last try failed (offline).
  bool get rankedFailed => _ranked == null && _rankedFailed;

  /// Reloads [ranked]. Keeps what is shown when the server can't be
  /// reached.
  Future<void> refreshRanked() async {
    final p = _profile;
    if (p == null) return;
    try {
      final ladders = await backend.rankedLadders(p);
      final runs = ladders.isEmpty
          ? const <RankedResult>[]
          : await backend.rankedHistory();
      if (_profile != p) return;
      _ranked = RankedOverview(ladders: ladders, runs: runs);
      _rankedFailed = false;
    } catch (e) {
      debugPrint('Could not load ranked play: $e');
      if (_profile != p) return;
      _rankedFailed = true;
    }
    notifyListeners();
  }

  /// One flush at a time; a call during a flush waits for it.
  Future<void> _flushPending() =>
      _flushing ??= _flush().whenComplete(() => _flushing = null);

  Future<void> _flush() async {
    while (_pending.isNotEmpty) {
      final p = _profile;
      if (p == null) return;
      final next = _pending.first;
      final SubmissionResult result;
      try {
        result = await backend.submitActivity(p, next);
      } catch (e) {
        debugPrint('Activity not submitted yet: $e');
        return; // Offline or server error: keep it queued for later.
      }
      _pending.removeAt(0);
      await _savePending();
      if (!result.accepted) {
        debugPrint('Server rejected ${next.activityId}: ${result.reason}');
      }
      // The server's XP is the truth once nothing else is waiting.
      final total = result.totalXp;
      if (total != null && _pending.isEmpty && _profile == p) {
        p.xp = total;
        await _save();
      }
    }
  }

  Future<void> _savePending() => prefs.setStringList(_pendingKey, [
    for (final a in _pending) jsonEncode(a.toJson()),
  ]);

  /// Random version 4 UUID.
  String _newId() {
    final b = List<int>.generate(16, (_) => _random.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
        '${h.substring(16, 20)}-${h.substring(20)}';
  }

  @override
  void dispose() {
    _themeMode.dispose();
    super.dispose();
  }

  /// Sends the player's public details to the server in the background.
  /// Failures (e.g. offline) are fine: every leaderboard load syncs again.
  void _publish() {
    final p = _profile;
    if (p == null) return;
    unawaited(
      backend
          .syncProfile(p)
          .catchError((Object e) => debugPrint('Profile not synced yet: $e')),
    );
  }

  Future<void> _save() async {
    notifyListeners();
    await prefs.setString(_profileKey, profile.encode());
  }
}

/// Why a topic is suggested next, in priority order.
enum StepReason {
  dueForReview('Due for review'),
  needsWork('Needs work'),
  lowConfidence('Check what you know'),
  stretch('Stretch');

  const StepReason(this.label);
  final String label;
}

class NextStep {
  const NextStep(this.topic, this.state, this.reason);
  final SyllabusTopic topic;
  final ObjectiveState state;
  final StepReason reason;
}

extension<T> on List<T> {
  T? lastWhereOrNull(bool Function(T) test) {
    for (var i = length - 1; i >= 0; i--) {
      if (test(this[i])) return this[i];
    }
    return null;
  }
}

/// Makes [AppState] available to the widget tree.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Access without subscribing to rebuilds (for callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
