import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/services/supabase_client_provider.dart';
import '../../domain/entities/leaderboard_entry.dart';
import '../../presentation/controllers/leaderboard_state.dart';

final contentSafetyRepositoryProvider = Provider<ContentSafetyRepository>(
  (ref) => SupabaseContentSafetyRepository(ref.read(supabaseClientProvider)),
);

const contentReportReasons = {
  'sexual': 'Kandungan seksual atau bogel',
  'violence': 'Keganasan atau ancaman',
  'hate': 'Kebencian, gangguan atau buli',
  'impersonation': 'Penyamaran atau pelanggaran privasi',
  'other': 'Kandungan tidak sesuai yang lain',
};

abstract interface class ContentSafetyRepository {
  Future<void> report(
    LeaderboardEntry entry,
    LeaderboardState state,
    String reason,
    String details,
  );
  Future<void> block(LeaderboardEntry entry, LeaderboardState state);
  Future<List<Map<String, dynamic>>> blockedUsers();
  Future<void> unblock(String blockId);
  Future<bool> isModerator();
  Future<List<Map<String, dynamic>>> reports({
    required bool includeReviewed,
    int offset = 0,
  });
  Future<void> review(String id, String action, String note);
}

class SupabaseContentSafetyRepository implements ContentSafetyRepository {
  SupabaseContentSafetyRepository(this.client);
  final SupabaseClient client;

  Future<dynamic> _rpc(String name, [Map<String, dynamic>? params]) async {
    final userId = client.auth.currentUser?.id;
    if (userId == null) throw StateError('Sila log masuk semula.');
    final result = await client
        .rpc(name, params: params)
        .timeout(const Duration(seconds: 20));
    if (client.auth.currentUser?.id != userId) {
      throw StateError('Sesi berubah. Sila buka semula halaman.');
    }
    return result;
  }

  Map<String, dynamic> _target(LeaderboardEntry entry, LeaderboardState state) {
    if (state.periodStartsAt == null || entry.isCurrentUser) {
      throw StateError('Sila muat semula ranking.');
    }
    return {
      'p_entry_id': entry.userId,
      'p_period': state.period.name,
      'p_start': state.periodStartsAt!.toUtc().toIso8601String(),
    };
  }

  @override
  Future<void> report(
    LeaderboardEntry entry,
    LeaderboardState state,
    String reason,
    String details,
  ) async {
    await _rpc('report_leaderboard_content', {
      ..._target(entry, state),
      'p_photo_path': entry.photoPath,
      'p_reason': reason,
      'p_details': details.trim(),
    });
  }

  @override
  Future<void> block(LeaderboardEntry entry, LeaderboardState state) async {
    await _rpc('block_leaderboard_user', _target(entry, state));
  }

  @override
  Future<List<Map<String, dynamic>>> blockedUsers() async =>
      _rows(await _rpc('get_blocked_leaderboard_users'));
  @override
  Future<void> unblock(String blockId) async {
    await _rpc('unblock_leaderboard_user', {'p_block_id': blockId});
  }

  @override
  Future<bool> isModerator() async =>
      await _rpc('is_content_moderator') == true;
  @override
  Future<List<Map<String, dynamic>>> reports({
    required bool includeReviewed,
    int offset = 0,
  }) async => _rows(
    await _rpc('get_content_reports', {
      'p_include_reviewed': includeReviewed,
      'p_offset': offset,
    }),
  );
  @override
  Future<void> review(String id, String action, String note) async {
    await _rpc('review_content_report', {
      'p_report_id': id,
      'p_action': action,
      'p_note': note.trim(),
    });
  }

  List<Map<String, dynamic>> _rows(dynamic value) => (value as List)
      .map((row) => Map<String, dynamic>.from(row as Map))
      .toList();
}
