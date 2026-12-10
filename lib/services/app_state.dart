import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart' show ValueListenable, debugPrint;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/mastery.dart';
import '../core/models.dart';
import '../core/scoring.dart';
import '../data/exam_subjects.dart';
import 'backend.dart';
import 'question_sync.dart';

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
    _questions = QuestionSync(backend: backend, prefs: prefs)..load();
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

  /// Counts a quiz answer towards accuracy and towards the mastery of every
  /// topic the question is tagged with.
  Future<void> recordAnswer(Question question, {required bool correct}) async {
    profile.questionsAnswered++;
    if (correct) profile.questionsCorrect++;
    _mastery.record(question, correct: correct, day: today);
    await prefs.setString(_masteryKey, _mastery.encode());
    await _save();
  }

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
    _recent = const [];
    _mastery = MasteryLog();
    await prefs.remove(_profileKey);
    await prefs.remove(_recentKey);
    await prefs.remove(_masteryKey);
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
