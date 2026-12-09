import 'package:flutter_test/flutter_test.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/core/scoring.dart';
import 'package:mindarena/services/app_state.dart';
import 'package:mindarena/services/backend.dart';
import 'package:mindarena/services/mock_backend.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A server stand-in: can go offline, and keeps its own XP and Daily
/// Challenge scores the way Supabase does.
class _FakeServer extends MockBackend {
  _FakeServer() : super(latency: Duration.zero);

  bool offline = false;
  int xp = 0;
  final Map<String, int> daily = {};
  final List<ActivitySubmission> received = [];

  @override
  Future<SubmissionResult> submitActivity(
    PlayerProfile me,
    ActivitySubmission a,
  ) async {
    if (offline) throw Exception('offline');
    received.add(a);
    final r = await super.submitActivity(me, a);
    if (a.kind == ActivityKind.daily && r.accepted) {
      daily[dayKey(a.playedAt)] = a.score;
    }
    xp += r.xpAwarded;
    return SubmissionResult(
      accepted: r.accepted,
      reason: r.reason,
      xpAwarded: r.xpAwarded,
      pointsAwarded: r.pointsAwarded,
      totalXp: xp,
    );
  }

  @override
  Future<ServerStanding?> fetchStanding(String day) async {
    if (offline) throw Exception('offline');
    return ServerStanding(xp: xp, todayScore: daily[day]);
  }
}

void main() {
  test('points weeks start on Friday', () {
    expect(weekStart(DateTime(2026, 12, 11)), DateTime(2026, 12, 11)); // Fri
    expect(weekStart(DateTime(2026, 12, 17)), DateTime(2026, 12, 11)); // Thu
    expect(weekStart(DateTime(2026, 12, 12, 23)), DateTime(2026, 12, 11));
    expect(weekStart(DateTime(2026, 12, 10)), DateTime(2026, 12, 4));
  });

  test('practice XP and points are capped per day', () async {
    final b = MockBackend(latency: Duration.zero);
    final me = PlayerProfile(name: 'A', school: '', region: 'R', nation: 'N');
    var xp = 0, points = 0;
    for (var i = 0; i < 10; i++) {
      final r = await b.submitActivity(
        me,
        ActivitySubmission(
          id: 'p$i',
          kind: ActivityKind.practice,
          activityId: 'memory_grid',
          score: 1500,
          duration: const Duration(minutes: 1),
          playedAt: DateTime(2026, 12, 9, 10),
        ),
      );
      xp += r.xpAwarded;
      points += r.pointsAwarded;
    }
    expect(xp, Xp.practiceDailyCap);
    expect(points, Points.practiceDailyCap);
  });

  group('AppState with a server', () {
    late _FakeServer server;
    late DateTime now;

    Future<AppState> start() async => AppState(
      backend: server,
      prefs: await SharedPreferences.getInstance(),
      clock: () => now,
    );

    Future<void> signUp(AppState app) => app.createProfile(
      name: 'Neo',
      school: '',
      region: 'Kweneng',
      nation: 'Botswana',
      level: StudyLevel.form4,
      subjects: ['mathematics'],
    );

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      server = _FakeServer();
      now = DateTime(2026, 12, 9, 10);
    });

    test('offline results are queued, kept across restarts and sent '
        'later', () async {
      final app = await start();
      await signUp(app);
      await app.syncWithServer();
      server.offline = true;
      await app.recordPractice(
        'memory_grid',
        900,
        duration: const Duration(seconds: 50),
      );
      await app.syncWithServer();
      expect(app.pendingCount, 1);

      // The app restarts while still offline: the result survives.
      final restarted = await start();
      expect(restarted.pendingCount, 1);

      server.offline = false;
      await restarted.syncWithServer();
      expect(restarted.pendingCount, 0);
      expect(server.received.single.activityId, 'memory_grid');
      expect(server.received.single.duration, const Duration(seconds: 50));
      expect(restarted.profile.xp, Xp.forPractice(900));
    });

    test('the server XP replaces the phone estimate', () async {
      final app = await start();
      await signUp(app);
      server.xp = 5000; // e.g. earned on this account before
      await app.markNoteRead('n1', duration: const Duration(seconds: 30));
      await app.syncWithServer();
      expect(app.profile.xp, 5000 + Xp.noteRead);
    });

    test('a reset cannot replay today\'s Daily Challenge', () async {
      final app = await start();
      await signUp(app);
      await app.completeDaily(1800, duration: const Duration(minutes: 4));
      await app.syncWithServer();
      expect(server.daily[app.today], 1800);

      await app.resetProgress();
      expect(app.isOnboarded, isFalse);
      await signUp(app);
      await app.syncWithServer();
      expect(app.playedDailyToday, isTrue);
      expect(app.todayScore, 1800);
      expect(app.profile.xp, Xp.forDaily(1800), reason: 'XP restored');

      // Even if the phone tried again, the server refuses it.
      final r = await server.submitActivity(
        app.profile,
        ActivitySubmission(
          id: 'again',
          kind: ActivityKind.daily,
          activityId: 'daily',
          score: 3000,
          duration: const Duration(minutes: 4),
          playedAt: now,
        ),
      );
      expect(r.accepted, isFalse);
      expect(r.reason, 'already_played');
    });
  });
}
