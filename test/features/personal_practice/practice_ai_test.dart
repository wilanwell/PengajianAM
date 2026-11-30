import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/practice_ai_service.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/presentation/practice_ai_panel.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_question.dart';
import 'personal_practice_test.dart' show loadCatalog, loadJson;

class _Auth extends Fake implements AuthSessionRepository {
  String? user = 'one';
  final events = StreamController<AuthSession?>.broadcast();
  @override
  AuthSession? get currentSession =>
      user == null ? null : AuthSession(isAuthenticated: true, userId: user);
  @override
  Stream<AuthSession?> get authStateChanges => events.stream;
  void switchTo(String? id) {
    user = id;
    events.add(currentSession);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final data = loadJson('assets/personal_practice/abk_ai_catalog.json');
  final server = loadJson('supabase/functions/practice-ai/catalog.json');
  final c = PracticeAiCatalog(
    data['version'] as String,
    data['entries'] as List,
  );
  final entry = (server['entries'] as List).first as Map;
  // Evaluated entries keep the exact question they were judged on, even after
  // the bank revises that question, so build it from the entry itself.
  final input = jsonDecode(entry['input'] as String) as Map<String, dynamic>;
  final entryOptions = List<String>.from(input['options'] as List);
  final q =
      loadCatalog().questions[entry['questionId']] ??
      QuizQuestion.fromJson({
        'id': entry['questionId'],
        'topicId': 'topic-s2-01',
        'questionText': entry['questionText'],
        'options': entryOptions,
        'shuffleOptions': true,
        'correctOptionIndex': entryOptions.indexOf(
          entry['correctAnswer'] as String,
        ),
        'explanation': 'Rujukan',
      });
  final selected = entry['selectedAnswer'] as String;
  final quotes = (entry['choices'] as List)
      .take(2)
      .map((e) => e['quote'] as String)
      .toList();
  final response = {
    'code': 'selected',
    'version': c.version,
    'questionId': q.id,
    'selectedAnswer': selected,
    'quotes': quotes,
  };

  test('only evaluated, unchanged wrong-answer pairs enable AI', () {
    expect(c.entries.length, 20);
    expect(c.supports(q, selected), isTrue);
    expect(c.supports(q, q.correctAnswerText), isFalse);
    expect(c.supports(q.copyWith(questionText: 'changed'), selected), isFalse);
  });
  test(
    'request contains no profile or question text; response validates exact quotes',
    () async {
      final service = PracticeAiService((body) async {
        expect(body, {
          'questionId': q.id,
          'selectedAnswer': selected,
          'version': c.version,
        });
        return response;
      });
      expect((await service.explain(q, selected, c.version)).quotes, quotes);
      for (final bad in [
        {...response, 'questionId': 'other'},
        {...response, 'version': 'old'},
        {
          ...response,
          'quotes': ['invented text which is not in the question', quotes[1]],
        },
        {
          ...response,
          'quotes': [quotes[0], quotes[0]],
        },
        {...response, 'quotes': []},
      ]) {
        expect(
          (await PracticeAiService(
            (_) async => bad,
          ).explain(q, selected, c.version)).code,
          'unavailable',
        );
      }
    },
  );
  test(
    'offline error makes one attempt and keeps reference-only fallback',
    () async {
      var count = 0;
      final r = await PracticeAiService((_) async {
        count++;
        throw StateError('offline');
      }).explain(q, selected, c.version);
      expect(r.code, 'unavailable');
      expect(count, 1);
    },
  );
  Future<ProviderContainer> mount(
    WidgetTester tester,
    _Auth auth,
    PracticeAiService service, {
    double textScale = 1,
  }) async {
    final container = ProviderContainer(
      overrides: [
        authSessionRepositoryProvider.overrideWithValue(auth),
        practiceAiCatalogProvider.overrideWith((ref) async => c),
        practiceAiServiceProvider.overrideWithValue(service),
        practiceAiPilotUsersProvider.overrideWithValue({'one'}),
      ],
    );
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      await auth.events.close();
    });
    await container.read(authSessionControllerProvider.notifier).loadSession();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: Scaffold(
            body: SingleChildScrollView(
              child: PracticeAiPanel(question: q, selectedAnswer: selected),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets(
    'no automatic request; cancel sends nothing; consent displays real returned quotes',
    (tester) async {
      var calls = 0;
      await mount(
        tester,
        _Auth(),
        PracticeAiService((_) async {
          calls++;
          return response;
        }),
      );
      expect(calls, 0);
      await tester.tap(find.text('Bantu kenal pasti petunjuk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.text('Bantu kenal pasti petunjuk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teruskan'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('“${quotes[0]}”'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('late response after account switch is discarded', (
    tester,
  ) async {
    final pending = Completer<Object?>();
    final auth = _Auth();
    await mount(tester, auth, PracticeAiService((_) => pending.future));
    await tester.tap(find.text('Bantu kenal pasti petunjuk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teruskan'));
    await tester.pump();
    auth.switchTo('two');
    await tester.pump();
    pending.complete(response);
    await tester.pumpAndSettle();
    expect(find.text('“${quotes[0]}”'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('signed-out user cannot trigger a model request', (tester) async {
    var count = 0;
    await mount(
      tester,
      _Auth()..user = null,
      PracticeAiService((_) async {
        count++;
        return response;
      }),
    );
    expect(find.text('Bantu kenal pasti petunjuk'), findsNothing);
    expect(count, 0);
  });
  testWidgets('non-pilot account sees no AI panel or request', (tester) async {
    var count = 0;
    await mount(
      tester,
      _Auth()..user = 'outside-pilot',
      PracticeAiService((_) async {
        count++;
        return response;
      }),
    );
    expect(find.text('Bantuan AI · Percubaan'), findsNothing);
    expect(find.text('Bantu kenal pasti petunjuk'), findsNothing);
    expect(count, 0);
  });
  testWidgets('account changes during consent cannot dispatch a request', (
    tester,
  ) async {
    var count = 0;
    final auth = _Auth();
    await mount(
      tester,
      auth,
      PracticeAiService((_) async {
        count++;
        return response;
      }),
    );
    await tester.tap(find.text('Bantu kenal pasti petunjuk'));
    await tester.pumpAndSettle();
    auth.switchTo('outside-pilot');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teruskan'));
    await tester.pumpAndSettle();
    expect(count, 0);
    expect(find.text('Bantuan AI · Percubaan'), findsNothing);
  });
  testWidgets(
    'quota fallback retains reference direction and offers no automatic retry',
    (tester) async {
      var count = 0;
      await mount(
        tester,
        _Auth(),
        PracticeAiService((_) async {
          count++;
          return {'code': 'daily_limit'};
        }),
      );
      await tester.tap(find.text('Bantu kenal pasti petunjuk'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teruskan'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Had bantuan AI hari ini'), findsOneWidget);
      expect(count, 1);
    },
  );
  testWidgets('pilot consent and quotes fit 320px at 200 percent text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await mount(
      tester,
      _Auth(),
      PracticeAiService((_) async => response),
      textScale: 2,
    );
    await tester.tap(find.text('Bantu kenal pasti petunjuk'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Teruskan'));
    await tester.tap(find.text('Teruskan'));
    await tester.pumpAndSettle();
    expect(find.text('“${quotes[0]}”'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
