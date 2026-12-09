import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/services/backend.dart';
import 'package:mindarena/services/supabase_backend.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs [SupabaseBackend] against a fake server, so no real project is
/// touched. Checks what the app sends and how it reads replies.
void main() {
  late List<http.Request> requests;
  late SupabaseBackend backend;

  http.Response json(Object body, http.Request req, [int status = 200]) =>
      http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json'},
        request: req,
      );

  PlayerProfile me() => PlayerProfile(
    name: 'Amina K',
    school: 'Swaneng Hill School',
    region: 'Central',
    nation: 'Botswana',
    level: StudyLevel.form5,
    subjects: ['mathematics', 'biology'],
  )..xp = 420;

  ActivitySubmission practice(String id) => ActivitySubmission(
    id: id,
    kind: ActivityKind.practice,
    activityId: 'memory_grid',
    score: 900,
    duration: const Duration(seconds: 50),
    playedAt: DateTime.utc(2026, 12, 9, 8),
  );

  setUp(() {
    requests = [];
    final fake = MockClient((req) async {
      requests.add(req);
      final path = req.url.path;
      if (path.endsWith('/auth/v1/signup')) {
        return json({
          'access_token': 'token',
          'token_type': 'bearer',
          'expires_in': 3600,
          'refresh_token': 'refresh',
          'user': {
            'id': 'user-1',
            'aud': 'authenticated',
            'role': 'authenticated',
            'is_anonymous': true,
            'app_metadata': {},
            'user_metadata': {},
            'created_at': '2026-12-09T00:00:00Z',
          },
        }, req);
      }
      if (path.endsWith('/rpc/leaderboard')) {
        return json([
          for (final (i, s) in [900, 800, 700].indexed)
            {
              'name': 'P$i',
              'school': i == 1 ? null : 'S',
              'region': 'Central',
              'score': s,
              'rank': i + 1,
              'board_size': 250,
              'is_me': false,
            },
          {
            'name': 'Ahead',
            'school': 'S',
            'region': 'Central',
            'score': 300,
            'rank': 148,
            'board_size': 250,
            'is_me': false,
          },
          {
            'name': 'Amina K',
            'school': 'Swaneng Hill School',
            'region': 'Central',
            'score': 290,
            'rank': 149,
            'board_size': 250,
            'is_me': true,
          },
        ], req);
      }
      if (path.endsWith('/rpc/submit_activity')) {
        final body = jsonDecode(req.body) as Map<String, dynamic>;
        if (body['p_id'] == 'bad') {
          return json(
            {'code': '23514', 'message': 'violates check constraint'},
            req,
            400,
          );
        }
        return json([
          {
            'accepted': true,
            'reason': 'daily_cap',
            'xp_awarded': 40,
            'points_awarded': 10,
            'total_xp': 1040,
          },
        ], req);
      }
      return http.Response('', 201, request: req);
    });
    backend = SupabaseBackend(
      SupabaseClient(
        'https://example.supabase.co',
        'sb_publishable_test',
        httpClient: fake,
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      ),
    );
  });

  test('labels rankings as real and duels as simulated', () {
    expect(backend.simulatedRankings, isFalse);
    expect(backend.simulatedDuels, isTrue);
  });

  test('syncs the public profile without XP', () async {
    await backend.syncProfile(me());
    expect(
      requests.where((r) => r.url.path.endsWith('/auth/v1/signup')),
      hasLength(1),
    );
    final upsert = requests.firstWhere((r) => r.url.path == '/rest/v1/players');
    expect(jsonDecode(upsert.body), {
      'id': 'user-1',
      'name': 'Amina K',
      'school': 'Swaneng Hill School',
      'region': 'Central',
      'nation': 'Botswana',
      'centre_code': 'BW801',
      'study_level': 'form5',
      'subjects': ['mathematics', 'biology'],
    });
  });

  test('independent learners send no school or centre', () async {
    await backend.syncProfile(me()..school = '');
    final upsert = requests.firstWhere((r) => r.url.path == '/rest/v1/players');
    final body = jsonDecode(upsert.body) as Map<String, dynamic>;
    expect(body['school'], isNull);
    expect(body['centre_code'], isNull);
  });

  test('submits activities and reads what the server awarded', () async {
    final result = await backend.submitActivity(me(), practice('id-1'));
    final rpc = requests.firstWhere(
      (r) => r.url.path.endsWith('/rpc/submit_activity'),
    );
    expect(jsonDecode(rpc.body), {
      'p_id': 'id-1',
      'p_kind': 'practice',
      'p_activity_id': 'memory_grid',
      'p_score': 900,
      'p_duration_ms': 50000,
      'p_played_at': '2026-12-09T08:00:00.000Z',
      'p_won': null,
    });
    expect(result.accepted, isTrue);
    expect(result.reason, 'daily_cap');
    expect(result.xpAwarded, 40);
    expect(result.pointsAwarded, 10);
    expect(result.totalXp, 1040);
  });

  test('data the server will never accept is reported, not retried', () async {
    final result = await backend.submitActivity(me(), practice('bad'));
    expect(result.accepted, isFalse);
    expect(result.reason, 'invalid:23514');
  });

  test('reads server ranks for the weekly board', () async {
    final board = await backend.leaderboard(
      me: me(),
      scope: LeaderboardScope.school,
      period: LeaderboardPeriod.week,
      day: '2026-12-09',
    );
    final rpc = requests.firstWhere((r) => r.url.path.endsWith('leaderboard'));
    expect(jsonDecode(rpc.body), {
      'p_scope': 'school',
      'p_period': 'week',
      'p_day': '2026-12-09',
    });
    expect(board.myRank, 149);
    expect(board.boardSize, 250);
    expect(board.rankAt(3), 148);
    expect(board[1].school, '', reason: 'independent learner');
  });
}
