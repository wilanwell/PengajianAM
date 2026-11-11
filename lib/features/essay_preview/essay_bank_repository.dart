import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/error_reporter.dart';
import '../../core/services/supabase_client_provider.dart';
import 'essay_pilots.dart';

typedef EssayRowsFetcher =
    Future<List<Map<String, dynamic>>> Function(int semester);

/// Section C essays: the server bank when it is reachable, otherwise the last
/// copy saved on this device, otherwise the essays bundled with the app.
///
/// A saved copy opens at once and is refreshed in the background, so a learner
/// is never kept waiting on the network and new essays appear on the next
/// visit. A server reply that fails validation is never saved or shown.
class EssayBankRepository {
  EssayBankRepository({
    required this.fetchRows,
    Future<SharedPreferences> Function()? preferences,
    this.bundled = essaysForSemester,
    this.timeout = const Duration(seconds: 8),
  }) : _preferences = preferences ?? SharedPreferences.getInstance;

  final EssayRowsFetcher fetchRows;
  final Future<SharedPreferences> Function() _preferences;
  final List<EssayPilot> Function(int semester) bundled;
  final Duration timeout;

  static String cacheKey(int semester) => 'essay_bank_v1/semester-$semester';

  Future<List<EssayPilot>> load(int semester) async {
    SharedPreferences? prefs;
    try {
      prefs = await _preferences();
      final saved = prefs.getString(cacheKey(semester));
      if (saved != null) {
        final essays = parseRows(
          semester,
          (jsonDecode(saved) as List).cast<Map<String, dynamic>>(),
        );
        unawaited(_refresh(semester, prefs));
        return essays;
      }
    } catch (error, stackTrace) {
      // A damaged saved copy is replaced by the next valid server reply.
      reportError(error, stackTrace);
    }
    return await _refresh(semester, prefs) ?? bundled(semester);
  }

  Future<List<EssayPilot>?> _refresh(
    int semester,
    SharedPreferences? prefs,
  ) async {
    try {
      final rows = await fetchRows(semester).timeout(timeout);
      final essays = parseRows(semester, rows);
      await prefs?.setString(
        cacheKey(semester),
        jsonEncode([
          for (final row in rows)
            {
              'id': row['id'],
              'sort_order': row['sort_order'],
              'content': row['content'],
            },
        ]),
      );
      return essays;
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      return null;
    }
  }

  /// Essays are shown in `sort_order`, whatever order the rows arrive in.
  /// Every row must be a gradable essay of this semester's idea count; one bad
  /// row rejects the whole reply.
  static List<EssayPilot> parseRows(
    int semester,
    List<Map<String, dynamic>> rows,
  ) {
    final ideaCount = semester == 3 ? 4 : 5;
    final ids = <String>{};
    final ordered = [...rows]
      ..sort(
        (a, b) => ((a['sort_order'] as num?) ?? 0).compareTo(
          (b['sort_order'] as num?) ?? 0,
        ),
      );
    final essays = [
      for (final row in ordered)
        EssayPilot.fromJson(
          row['id'] as String,
          Map<String, dynamic>.from(row['content'] as Map),
        ),
    ];
    if (essays.isEmpty ||
        essays.any((e) => e.ideaCount != ideaCount || !ids.add(e.id))) {
      throw FormatException('Bank esei semester $semester tidak sah.');
    }
    return List.unmodifiable(essays);
  }
}

final essayBankRepositoryProvider = Provider<EssayBankRepository>(
  (ref) => EssayBankRepository(
    fetchRows: (semester) async {
      final rows = await ref
          .read(supabaseClientProvider)
          .from('essays')
          .select('id, sort_order, content')
          .eq('semester', semester)
          // postgrest orders descending unless told otherwise.
          .order('sort_order', ascending: true);
      return List<Map<String, dynamic>>.from(rows);
    },
  ),
);

final essayBankProvider = FutureProvider.family<List<EssayPilot>, int>(
  (ref, semester) => ref.read(essayBankRepositoryProvider).load(semester),
);
