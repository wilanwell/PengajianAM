import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/network/domain/services/network_request_executor.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/data/repositories/supabase_leaderboard_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/entities/leaderboard_period.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Executor extends NetworkRequestExecutor {
  _Executor(this.response);
  final Map<String, Object?> response;
  @override
  Future<T> run<T>({
    required Future<T> Function() request,
    Duration? timeout,
  }) async => response as T;
}

void main() {
  for (final period in LeaderboardPeriod.values) {
    test(
      'reads saved participant avatars for ${period.name} and supports older responses',
      () async {
        final client = SupabaseClient(
          'https://example.supabase.co',
          'test-key',
          authOptions: const AuthClientOptions(autoRefreshToken: false),
        );
        addTearDown(client.dispose);
        final response = <String, Object?>{
          'period': period.name,
          'generatedAt': '2026-10-16T12:00:00Z',
          'periodStartsAt': '2026-10-12T00:00:00+08:00',
          'periodEndsAt': '2026-10-19T00:00:00+08:00',
          'timezone': 'Asia/Kuala_Lumpur',
          'isParticipating': true,
          'currentUserXp': 100,
          'participantCount': 3,
          'entries': [
            {
              'entryId': 'one',
              'nickname': 'Aina',
              'rank': 1,
              'xp': 100,
              'isCurrentUser': true,
              'avatarId': 'book',
              'photoPath': 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.jpg',
            },
            {
              'entryId': 'two',
              'nickname': 'Pelajar-B222',
              'rank': 2,
              'xp': 50,
              'isCurrentUser': false,
              'avatarId': 'graduation',
              'photoPath': 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb.png',
            },
            {
              'entryId': 'three',
              'nickname': 'Pelajar-C333',
              'rank': 3,
              'xp': 0,
              'isCurrentUser': false,
            },
          ],
        };
        final repository = SupabaseLeaderboardRepository(
          client,
          _Executor(response),
        );
        final snapshot = await repository.fetchLeaderboard(period: period);
        expect(snapshot.entries.map((entry) => entry.avatarId), [
          'book',
          'graduation',
          'initials',
        ]);
        expect(snapshot.entries[1].nickname, 'Pelajar-B222');
        expect(
          snapshot.entries[0].photoPath,
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.jpg',
        );
        expect(
          snapshot.entries[1].photoPath,
          'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb.png',
        );
        expect(snapshot.entries[2].photoPath, isNull);
        expect(
          snapshot.entries.singleWhere((entry) => entry.isCurrentUser).avatarId,
          'book',
        );
      },
    );
  }
}
