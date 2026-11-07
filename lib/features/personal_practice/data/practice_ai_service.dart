import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/services/supabase_client_provider.dart';
import '../../../core/errors/error_reporter.dart';
import '../../quiz/domain/entities/quiz_question.dart';

// Presentation gate only. The server independently authenticates and authorizes
// every request. Ordinary builds omit this value and expose no pilot controls.
final practiceAiPilotUsersProvider = Provider<Set<String>>((ref) {
  const users = String.fromEnvironment('PRACTICE_AI_PILOT_USER_IDS');
  return Set.unmodifiable(
    users.split(',').map((id) => id.trim()).where((id) => id.isNotEmpty),
  );
});

class PracticeAiCatalog {
  PracticeAiCatalog(this.version, this.entries);
  final String version;
  final List<dynamic> entries;
  bool supports(QuizQuestion q, String selected) => entries.any(
    (e) =>
        e is Map &&
        e['questionId'] == q.id &&
        e['selectedAnswer'] == selected &&
        e['questionText'] == q.questionText &&
        e['correctAnswer'] == q.correctAnswerText,
  );
}

final practiceAiCatalogProvider = FutureProvider((ref) async {
  final data =
      jsonDecode(
            await rootBundle.loadString(
              'assets/personal_practice/abk_ai_catalog.json',
            ),
          )
          as Map<String, dynamic>;
  return PracticeAiCatalog(data['version'] as String, data['entries'] as List);
});

class PracticeAiResult {
  const PracticeAiResult(this.code, [this.quotes = const []]);
  final String code;
  final List<String> quotes;
}

typedef PracticeAiInvoke = Future<Object?> Function(Map<String, Object> body);

class PracticeAiService {
  PracticeAiService(this.invoke);
  final PracticeAiInvoke invoke;
  Future<PracticeAiResult> explain(
    QuizQuestion q,
    String selected,
    String version,
  ) async {
    try {
      final raw = await invoke({
        'questionId': q.id,
        'selectedAnswer': selected,
        'version': version,
      }).timeout(const Duration(seconds: 20));
      if (raw is! Map) return const PracticeAiResult('unavailable');
      if (raw['code'] != 'selected') {
        return PracticeAiResult(
          raw['code'] is String ? raw['code'] as String : 'unavailable',
        );
      }
      final quotes = raw['quotes'];
      if (raw['version'] != version ||
          raw['questionId'] != q.id ||
          raw['selectedAnswer'] != selected ||
          quotes is! List ||
          quotes.length != 2 ||
          quotes.toSet().length != 2 ||
          quotes.any(
            (s) =>
                s is! String ||
                s.length < 18 ||
                s.length > 150 ||
                !q.questionText.contains(s),
          )) {
        return const PracticeAiResult('unavailable');
      }
      return PracticeAiResult('selected', List<String>.unmodifiable(quotes));
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      return const PracticeAiResult('unavailable');
    }
  }
}

final practiceAiServiceProvider = Provider(
  (ref) => PracticeAiService((body) async {
    // Read only when explicitly requested, so offline review never initializes a network client.
    final client = ref.read(supabaseClientProvider);
    try {
      return (await client.functions.invoke('practice-ai', body: body)).data;
    } on FunctionException catch (error) {
      return error.details;
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      return {'code': 'unavailable'};
    }
  }),
);
