import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mindarena/core/models.dart';
import 'package:mindarena/services/supabase_backend.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Runs [SupabaseBackend] against a fake server, so no real project is
/// touched. Checks what the app sends and how it reads ranks back.
void main() {
  late List<http.Request> requests;
  late SupabaseBackend backend;

  final me = PlayerProfile(
    name: 'Amina K.',
    school: 'Maru-a-Pula',
    region: 'South',
    nation: 'Botswana',
  )..xp = 420;

  setUp(() {
    requests = [];
    final fake = MockClient((req) async {
      requests.add(req);
      final path = req.url.path;
      if (path.endsWith('/auth/v1/signup')) {
        return http.Response(
          jsonEncode({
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
          }),
          200,
          headers: {'content-type': 'application/json'},
          request: req,
        );
      }
      if (path.endsWith('/rpc/leaderboard')) {
        return http.Response(
          jsonEncode([
            for (final (i, s) in [900, 800, 700].indexed)
              {
                'name': 'P$i',
                'school': 'S',
                'region': 'South',
                'score': s,
                'rank': i + 1,
                'board_size': 250,
                'is_me': false,
              },
            {
              'name': 'Ahead',
              'school': 'S',
              'region': 'South',
              'score': 300,
              'rank': 148,
              'board_size': 250,
              'is_me': false,
            },
            {
              'name': 'Amina K.',
              'school': 'Maru-a-Pula',
              'region': 'South',
              'score': 290,
              'rank': 149,
              'board_size': 250,
              'is_me': true,
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: req,
        );
      }
      if (path.endsWith('/daily_scores') && req.method == 'POST') {
        // Already submitted today: the app must treat this as success.
        return http.Response(
          jsonEncode({'code': '23505', 'message': 'duplicate key'}),
          409,
          headers: {'content-type': 'application/json'},
          request: req,
        );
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

  test('signs in once, syncs the profile, and reads server ranks', () async {
    me.dailyScores['2026-12-09'] = 290;
    final board = await backend.leaderboard(
      me: me,
      scope: LeaderboardScope.school,
      period: LeaderboardPeriod.today,
      day: '2026-12-09',
    );

    final paths = [for (final r in requests) '${r.method} ${r.url.path}'];
    expect(paths.where((p) => p.endsWith('/auth/v1/signup')), hasLength(1));
    expect(paths, contains('POST /rest/v1/players'));
    expect(paths, contains('POST /rest/v1/daily_scores'));

    final upsert = requests.firstWhere((r) => r.url.path == '/rest/v1/players');
    expect(jsonDecode(upsert.body), {
      'id': 'user-1',
      'name': 'Amina K.',
      'school': 'Maru-a-Pula',
      'region': 'South',
      'nation': 'Botswana',
      'centre_code': null,
      'xp': 420,
    });
    final rpc = requests.firstWhere((r) => r.url.path.endsWith('leaderboard'));
    expect(jsonDecode(rpc.body), {
      'p_scope': 'school',
      'p_period': 'today',
      'p_day': '2026-12-09',
    });

    expect(board.myRank, 149);
    expect(board.boardSize, 250);
    expect(board.rankAt(3), 148);
    expect(board.last.isMe, isTrue);
  });

  test('a repeated daily submission is not an error', () async {
    await backend.submitDailyScore(me, '2026-12-09', 290);
  });
}
