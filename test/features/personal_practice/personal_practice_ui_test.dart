import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/router/app_router.dart';
import 'package:pengajian_am_stpm_objektif/app/router/route_names.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/presentation/controllers/mistake_book_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/domain/personal_practice_models.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/presentation/personal_practice_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'personal_practice_test.dart'
    show loadCatalog, PracticeMistakes, mistake;

class _SignedOut extends Fake implements AuthSessionRepository {
  @override
  AuthSession? get currentSession => null;
  @override
  Stream<AuthSession?> get authStateChanges => const Stream.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const capture = bool.fromEnvironment('PRACTICE_CAPTURE');
  setUpAll(() async {
    if (!capture) return;
    for (final family in ['Roboto', 'Ahem']) {
      final font = FontLoader(family)
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File(
                'C:/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
              ).readAsBytesSync(),
            ),
          ),
        );
      await font.load();
    }
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File(
              'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytesSync(),
          ),
        ),
      );
    await icons.load();
  });
  late ProviderContainer container;
  late ProviderContainer Function() createContainer;
  late String owner;
  late GuestLearningStore store;
  final boundary = GlobalKey();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final catalog = loadCatalog();
    store = GuestLearningStore();
    final book = PracticeMistakes();
    book.items = catalog.questions.keys
        .where(
          (id) =>
              catalog.questions[id]!.correctAnswerText ==
                  'Graf garis komponen' &&
              catalog.questions[id]!.options.contains('Graf garis kompaun'),
        )
        .take(3)
        .map(
          (id) => mistake(
            catalog,
            id,
            reversed: true,
            selectedAnswer: 'Graf garis kompaun',
          ),
        )
        .toList();
    createContainer = () => ProviderContainer(
      overrides: [
        authSessionRepositoryProvider.overrideWithValue(_SignedOut()),
        guestLearningStoreProvider.overrideWithValue(store),
        mistakeBookRepositoryProvider.overrideWithValue(book),
        abkPracticeCatalogProvider.overrideWith((ref) async => catalog),
      ],
    );
  });
  tearDown(() => container.dispose());
  Future<void> mount(
    WidgetTester tester, {
    bool entry = false,
    double scale = 1,
  }) async {
    container = createContainer();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
    // Start serialized preference work inside the widget test's async zone.
    await store.setActive(true);
    owner = 'guest:${await store.access((d) => d['id'])}';
    await container.read(guestModeProvider.notifier).restore();
    tester.view.physicalSize = Size(
      scale == 1 ? 432 : 320,
      scale == 1 ? 960 : 640,
    );
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = container.read(appRouterProvider);
    if (entry) {
      router.goNamed(
        RouteNames.mistakeBookTopic,
        pathParameters: {'topicId': 'topic-s2-01'},
      );
    } else {
      router.goNamed(RouteNames.personalPractice);
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(
          key: boundary,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: capture
                ? AppTheme.light.copyWith(
                    textTheme: AppTheme.light.textTheme.apply(
                      fontFamily: 'Roboto',
                    ),
                    primaryTextTheme: AppTheme.light.primaryTextTheme.apply(
                      fontFamily: 'Roboto',
                    ),
                    appBarTheme: AppTheme.light.appBarTheme.copyWith(
                      titleTextStyle: AppTheme.light.appBarTheme.titleTextStyle
                          ?.copyWith(fontFamily: 'Roboto'),
                    ),
                    filledButtonTheme: FilledButtonThemeData(
                      style: AppTheme.light.filledButtonTheme.style?.copyWith(
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    outlinedButtonTheme: OutlinedButtonThemeData(
                      style: AppTheme.light.outlinedButtonTheme.style?.copyWith(
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    textButtonTheme: TextButtonThemeData(
                      style: AppTheme.light.textButtonTheme.style?.copyWith(
                        textStyle: const WidgetStatePropertyAll(
                          TextStyle(
                            fontFamily: 'Roboto',
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  )
                : AppTheme.light,
            routerConfig: router,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (!entry) {
      expect(
        find.byKey(const Key('personal-practice-dashboard')),
        findsOneWidget,
        reason: container.read(personalPracticeDashboardProvider).toString(),
      );
    }
  }

  Future<void> show(WidgetTester tester, Finder finder) async {
    final scrollable = find
        .descendant(
          of: find.byType(ListView).first,
          matching: find.byType(Scrollable),
        )
        .first;
    tester.state<ScrollableState>(scrollable).position.jumpTo(0);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      finder,
      280,
      scrollable: find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await show(tester, finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> screenshot(WidgetTester tester, String name) async {
    if (!capture) return;
    await tester.runAsync(() async {
      final image =
          await (boundary.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary)
              .toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('build/release-checks/$name.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  Future<PersonalPracticeSession> start(WidgetTester tester) async {
    await tap(tester, find.byKey(const Key('personal-practice-start')));
    return (await container.read(personalPracticeStoreProvider).sessions(owner))
        .single;
  }

  testWidgets(
    'Buku Kesilapan opens a real focused session and stores its scored review',
    (tester) async {
      await mount(tester, entry: true);
      await tap(tester, find.text('Latihan Peribadi'));
      expect(find.text('Jumlah dan pecahan'), findsWidgets);
      expect(find.textContaining('Dalam 3 soalan'), findsOneWidget);
      await screenshot(tester, 'personal-practice-dashboard');
      final draft = await start(tester);
      expect(find.text('Penerangan'), findsNothing);
      final catalog = loadCatalog();
      for (var i = 0; i < 5; i++) {
        final q = catalog.questions[draft.questionIds[i]]!;
        expect(catalog.conceptByQuestion[q.id], 'parts');
        final correct = draft.optionOrders[q.id]!.indexOf(q.correctOptionIndex);
        final selected = i == 0 ? (correct + 1) % 4 : correct;
        await tap(tester, find.byKey(Key('personal-answer-$selected')));
        if (i == 0) await screenshot(tester, 'personal-practice-question');
        await tap(
          tester,
          find.byKey(Key(i == 4 ? 'personal-submit' : 'personal-next')),
        );
      }
      expect(find.text('4 daripada 5 betul'), findsOneWidget);
      expect(find.byKey(const Key('personal-practice-result')), findsOneWidget);
      expect(
        find.textContaining('tidak memberikan XP Ranking'),
        findsOneWidget,
      );
      await screenshot(tester, 'personal-practice-result');
      await tap(tester, find.text('Kembali ke Latihan Peribadi'));
      await show(tester, find.textContaining('4/5 betul'));
      expect(find.textContaining('4/5 betul'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'leaving and reopening resumes the saved choice and question position',
    (tester) async {
      await mount(tester);
      final draft = await start(tester);
      await tap(tester, find.byKey(const Key('personal-answer-2')));
      await tap(tester, find.byKey(const Key('personal-next')));
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      await show(tester, find.text('Sambung latihan · 1/5 dijawab'));
      expect(find.text('Sambung latihan · 1/5 dijawab'), findsOneWidget);
      await tap(tester, find.text('Sambung latihan · 1/5 dijawab'));
      expect(find.text('Soalan 2 daripada 5'), findsOneWidget);
      await tap(tester, find.byKey(const Key('personal-previous')));
      final current =
          (await container.read(personalPracticeStoreProvider).sessions(owner))
              .single;
      expect(current.id, draft.id);
      expect(current.answers[draft.questionIds.first], 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('320px and 200% text keep skill selection and answering usable', (
    tester,
  ) async {
    await mount(tester, entry: true, scale: 2);
    await tap(tester, find.text('Latihan Peribadi'));
    await tap(tester, find.byKey(const Key('personal-concept-units')));
    // Multiline labels must stay within their touch surfaces at large text sizes.
    for (final id in ['units', 'age']) {
      final choice = find.byKey(Key('personal-concept-$id'));
      await show(tester, choice);
      final buttonRect = tester.getRect(
        find.descendant(of: choice, matching: find.byType(OutlinedButton)),
      );
      final labelRect = tester.getRect(
        find.descendant(of: choice, matching: find.byType(Text)),
      );
      expect(labelRect.top, greaterThanOrEqualTo(buttonRect.top));
      expect(labelRect.bottom, lessThanOrEqualTo(buttonRect.bottom));
      expect(labelRect.left, greaterThanOrEqualTo(buttonRect.left));
      expect(labelRect.right, lessThanOrEqualTo(buttonRect.right));
    }
    await show(tester, find.byKey(const Key('personal-concept-units')));
    await screenshot(tester, 'personal-practice-large-text');
    await start(tester);
    await tap(tester, find.byKey(const Key('personal-answer-0')));
    await tap(tester, find.byKey(const Key('personal-next')));
    expect(find.text('Soalan 2 daripada 5'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
    'discard confirmation keeps the draft on cancel and removes only after confirmation',
    (tester) async {
      await mount(tester);
      final draft = await start(tester);
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      await tap(tester, find.byKey(Key('personal-draft-discard-${draft.id}')));
      await tester.tap(find.text('Simpan draf'));
      await tester.pumpAndSettle();
      expect(
        await container.read(personalPracticeStoreProvider).sessions(owner),
        hasLength(1),
      );
      await tap(tester, find.byKey(Key('personal-draft-discard-${draft.id}')));
      await tester.tap(find.text('Buang draf'));
      await tester.pumpAndSettle();
      expect(
        await container.read(personalPracticeStoreProvider).sessions(owner),
        isEmpty,
      );
      await show(tester, find.byKey(const Key('personal-practice-start')));
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('personal-practice-start')),
            )
            .onPressed,
        isNotNull,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'outdated draft explains itself, old records open, and start unlocks after discard',
    (tester) async {
      await mount(tester);
      final catalog = loadCatalog();
      final current = catalog.questions.keys
          .where((id) => !id.endsWith('-r2'))
          .take(4)
          .toList();
      // s2-01-q001 was retired by the 2026 review (replaced by -r2).
      final ids = ['s2-01-q001', ...current];
      PersonalPracticeSession old(String id, {required bool completed}) =>
          PersonalPracticeSession(
            id: id,
            contentVersion: 'abk-2026-10-26-v1',
            createdAt: DateTime.utc(2026, 10, 30),
            conceptId: null,
            questionIds: ids,
            optionOrders: {
              for (final q in ids) q: const [0, 1, 2, 3],
            },
            answers: {for (final q in ids) q: 0},
            completedAt: completed ? DateTime.utc(2026, 10, 31) : null,
            correctCount: completed ? 0 : null,
            responses: completed
                ? [
                    for (final q in ids)
                      {
                        'questionId': q,
                        'conceptId': catalog.conceptByQuestion[q] ?? 'pairs',
                        'correct': false,
                        'selectedAnswer': 'Graf bar mudah (tunggal)',
                        'correctAnswer':
                            catalog.questions[q]?.correctAnswerText ??
                            'Graf bar piramid kompaun',
                      },
                  ]
                : const [],
          );
      final practiceStore = container.read(personalPracticeStoreProvider);
      for (final session in [
        old('old-done', completed: true),
        old('stale', completed: false),
      ]) {
        await practiceStore.update(
          owner,
          session.id,
          (_) => session,
          isCurrentOwner: () async => true,
        );
      }
      container.invalidate(personalPracticeDashboardProvider);
      await tester.pumpAndSettle();

      await show(
        tester,
        find.byKey(const Key('personal-outdated-draft-stale')),
      );
      expect(
        find.text('Soalan dalam draf ini telah dikemas kini'),
        findsOneWidget,
      );
      expect(find.textContaining('Sambung latihan'), findsNothing);
      expect(
        find.text(
          'Selesaikan atau buang draf di atas sebelum memulakan latihan baharu.',
        ),
        findsOneWidget,
      );

      // A record completed before the revision still opens for review.
      await tap(tester, find.textContaining('0/5 betul'));
      expect(find.byKey(const Key('personal-practice-result')), findsOneWidget);
      await show(
        tester,
        find.text('Soalan ini telah disemak semula selepas latihan ini.'),
      );
      expect(
        find.text('Jawapan betul: Graf bar piramid kompaun'),
        findsOneWidget,
      );
      await tap(tester, find.text('Kembali ke Latihan Peribadi'));

      await tap(
        tester,
        find.byKey(const Key('personal-outdated-draft-discard')),
      );
      await tester.tap(find.text('Buang draf'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('personal-outdated-draft-stale')),
        findsNothing,
      );
      await show(tester, find.byKey(const Key('personal-practice-start')));
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('personal-practice-start')),
            )
            .onPressed,
        isNotNull,
      );
      expect(find.textContaining('Selesaikan atau buang draf'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  Future<void> finishOpenSession(WidgetTester tester, int length) async {
    for (var i = 0; i < length; i++) {
      await tap(tester, find.byKey(const Key('personal-answer-0')));
      await tap(
        tester,
        find.byKey(Key(i == length - 1 ? 'personal-submit' : 'personal-next')),
      );
    }
  }

  testWidgets(
    'learner picks 10 questions, then repeats the concept from the result',
    (tester) async {
      await mount(tester);
      final catalog = loadCatalog();
      await tap(tester, find.byKey(const Key('personal-concept-units')));
      await tap(tester, find.text('10'));
      expect(find.text('Mulakan 10 soalan latihan'), findsOneWidget);
      final first = await start(tester);
      expect(first.questionIds, hasLength(10));
      expect(
        first.questionIds.map((id) => catalog.conceptByQuestion[id]).toSet(),
        {'units'},
      );
      expect(find.text('Soalan 1 daripada 10'), findsOneWidget);
      await finishOpenSession(tester, 10);
      expect(find.byKey(const Key('personal-practice-result')), findsOneWidget);

      final again = find.byKey(const Key('personal-practice-again'));
      await tester.scrollUntilVisible(
        again,
        400,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('personal-practice-result')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Latih konsep ini lagi'), findsOneWidget);
      await tester.tap(again);
      await tester.pumpAndSettle();
      final sessions = await container
          .read(personalPracticeStoreProvider)
          .sessions(owner);
      final next = sessions.singleWhere((s) => !s.isCompleted);
      expect(next.conceptId, 'units');
      expect(next.questionIds, hasLength(10));
      expect(find.text('Soalan 1 daripada 10'), findsOneWidget);

      // The dashboard shows per-concept progress after returning.
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      await show(tester, find.byKey(const Key('personal-concept-units')));
      expect(find.textContaining('soalan', findRichText: true), findsWidgets);
      expect(
        find.textContaining('% betul · 10 soalan', findRichText: true),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a concept with only five questions offers no larger sets', (
    tester,
  ) async {
    await mount(tester);
    await tap(tester, find.byKey(const Key('personal-concept-age')));
    await show(tester, find.text('Mulakan 5 soalan latihan'));
    expect(find.byKey(const Key('personal-practice-count')), findsNothing);
    await tap(tester, find.byKey(const Key('personal-concept-units')));
    await show(tester, find.byKey(const Key('personal-practice-count')));
    expect(find.byKey(const Key('personal-practice-count')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('history shows three sessions until the learner expands it', (
    tester,
  ) async {
    await mount(tester);
    for (var round = 0; round < 4; round++) {
      await tap(tester, find.byKey(const Key('personal-practice-start')));
      await finishOpenSession(tester, 5);
      final back = find.text('Kembali ke Latihan Peribadi');
      await tester.scrollUntilVisible(
        back,
        400,
        scrollable: find
            .descendant(
              of: find.byKey(const Key('personal-practice-result')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();
    }
    final toggle = find.byKey(const Key('personal-history-toggle'));
    await show(tester, toggle);
    expect(find.text('Lihat semua (4)'), findsOneWidget);
    expect(find.textContaining('/5 betul'), findsNWidgets(3));
    await tap(tester, toggle);
    await show(tester, toggle);
    expect(find.text('Tunjuk kurang'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
