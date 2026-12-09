import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, debugPrint;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/models.dart';
import 'backend.dart';

/// XP rewards. Kept in one place so balancing is easy.
abstract final class Xp {
  static int forDaily(int score) => score ~/ 3;
  static int forPractice(int score) => score ~/ 10;
  static const noteRead = 25;
  static const duelWin = 150;
  static const duelLoss = 50;
}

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
  }

  static const _profileKey = 'profile.v1';

  /// Device preferences, stored apart from the profile so the profile
  /// format is unchanged.
  static const _themeKey = 'settings.themeMode';
  static const _recentKey = 'recent.v1';
  static const _recentLimit = 6;

  final ArenaBackend backend;
  final SharedPreferences prefs;
  final DateTime Function() _clock;
  PlayerProfile? _profile;

  late final ValueNotifier<ThemeMode> _themeMode;
  late List<String> _recent;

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

  Future<void> createProfile({
    required String name,
    required String school,
    required String region,
    required String nation,
  }) async {
    _profile = PlayerProfile(
      name: name.trim(),
      school: school.trim(),
      region: region.trim(),
      nation: nation.trim(),
    );
    await _save();
    _publish();
  }

  Future<void> updateProfile({
    required String name,
    required String school,
    required String region,
    required String nation,
  }) async {
    profile
      ..name = name.trim()
      ..school = school.trim()
      ..region = region.trim()
      ..nation = nation.trim();
    await _save();
    _publish();
  }

  /// Records the Daily Challenge. Only the first attempt each day counts.
  Future<void> completeDaily(int score) async {
    final p = profile;
    if (p.dailyScores.containsKey(today)) return;
    final yesterday = dayKey(now.subtract(const Duration(days: 1)));
    p.streak = p.lastDailyDay == yesterday ? p.streak + 1 : 1;
    p.lastDailyDay = today;
    p.dailyScores[today] = score;
    p.xp += Xp.forDaily(score);
    await _save();
    try {
      await backend.submitDailyScore(p, today, score);
    } catch (e) {
      // Saved on the device; the next leaderboard load submits it again.
      debugPrint('Daily score not submitted yet: $e');
    }
  }

  Future<void> recordAnswer({required bool correct}) async {
    profile.questionsAnswered++;
    if (correct) profile.questionsCorrect++;
    await _save();
  }

  /// Records a practice game. Returns true for a new personal best.
  Future<bool> recordPractice(String gameId, int score) async {
    final p = profile;
    final best = p.bestScores[gameId] ?? 0;
    final isBest = score > best;
    if (isBest) p.bestScores[gameId] = score;
    p.xp += Xp.forPractice(score);
    await _save();
    _publish();
    return isBest;
  }

  Future<void> recordDuel({required bool won}) async {
    final p = profile;
    p.duelsPlayed++;
    if (won) p.duelsWon++;
    p.xp += won ? Xp.duelWin : Xp.duelLoss;
    await _save();
    _publish();
  }

  Future<void> markNoteRead(String id) async {
    if (profile.notesRead.add(id)) {
      profile.xp += Xp.noteRead;
      await _save();
      _publish();
    }
  }

  Future<void> resetProgress() async {
    unawaited(
      backend.deletePlayer().catchError(
        (Object e) => debugPrint('Could not remove online data: $e'),
      ),
    );
    _profile = null;
    _recent = const [];
    await prefs.remove(_profileKey);
    await prefs.remove(_recentKey);
    notifyListeners();
  }

  @override
  void dispose() {
    _themeMode.dispose();
    super.dispose();
  }

  /// Sends the player's public details and XP to the server in the
  /// background. Failures (e.g. offline) are fine: every leaderboard load
  /// syncs again.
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
