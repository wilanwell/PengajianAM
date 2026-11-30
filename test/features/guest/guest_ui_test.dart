import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/app.dart';
import 'package:pengajian_am_stpm_objektif/app/router/app_router.dart';
import 'package:pengajian_am_stpm_objektif/app/router/route_names.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_typography.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/services/auth_callback_service.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/pages/login_page.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/pages/register_page.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/widgets/auth_callback_navigation_listener.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/controllers/home_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/controllers/home_state.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/presentation/controllers/quiz_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SignedOutAuth extends Fake implements AuthSessionRepository {
  @override
  AuthSession? get currentSession => null;
  @override
  Stream<AuthSession?> get authStateChanges => const Stream.empty();
}

class SignedOutCallback implements AuthCallbackService {
  @override
  Future<AuthCallbackResult> resolve(Uri uri) async =>
      SupabaseAuthCallbackService.loginResult;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    if (const bool.fromEnvironment('GUEST_CAPTURE')) {
      for (final family in ['Roboto', 'Ahem']) {
        final loader = FontLoader(family);
        loader.addFont(
          Future.value(
            ByteData.sublistView(
              File(
                'C:/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
              ).readAsBytesSync(),
            ),
          ),
        );
        await loader.load();
      }
      final icons = FontLoader('MaterialIcons');
      icons.addFont(
        Future.value(
          ByteData.sublistView(
            File(
              'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytesSync(),
          ),
        ),
      );
      await icons.load();
    }
  });
  late GuestLearningStore store;
  late ProviderContainer container;
  Uri? initialLink;
  final boundary = GlobalKey();
  setUp(() {
    initialLink = null;
    SharedPreferences.setMockInitialValues({});
    store = GuestLearningStore();
    final catalog =
        jsonDecode(File('assets/guest/catalog.json').readAsStringSync())
            as Map<String, dynamic>;
    container = ProviderContainer(
      overrides: [
        authSessionRepositoryProvider.overrideWithValue(SignedOutAuth()),
        guestLearningStoreProvider.overrideWithValue(store),
        guestLearningRepositoryProvider.overrideWith(
          (ref) =>
              GuestLearningRepository(store, catalog: Future.value(catalog)),
        ),
        authCallbackInitialLinkProvider.overrideWithValue(
          () async => initialLink,
        ),
        authCallbackServiceProvider.overrideWithValue(SignedOutCallback()),
        authCallbackLinkStreamProvider.overrideWithValue(
          const Stream<Uri>.empty(),
        ),
      ],
    );
  });
  tearDown(() => container.dispose());
  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(432, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Widget app = const App();
    if (const bool.fromEnvironment('GUEST_CAPTURE')) {
      // Test-only explicit Android fonts. Widget tests otherwise substitute
      // Ahem for styles such as AppBar/Button text that omit a font family.
      final theme = AppTheme.light;
      final label = AppTypography.labelLarge.copyWith(fontFamily: 'Roboto');
      app = MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: theme.copyWith(
          textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          appBarTheme: theme.appBarTheme.copyWith(
            titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(
              fontFamily: 'Roboto',
            ),
          ),
          filledButtonTheme: FilledButtonThemeData(
            style: theme.filledButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(label),
            ),
          ),
          textButtonTheme: TextButtonThemeData(
            style: theme.textButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(label),
            ),
          ),
          outlinedButtonTheme: OutlinedButtonThemeData(
            style: theme.outlinedButtonTheme.style?.copyWith(
              textStyle: WidgetStatePropertyAll(label),
            ),
          ),
        ),
        routerConfig: container.read(appRouterProvider),
        builder: (_, child) => AuthCallbackNavigationListener(child: child!),
      );
    }
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: RepaintBoundary(key: boundary, child: app),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (!const bool.fromEnvironment('GUEST_CAPTURE')) return;
    await tester.runAsync(() async {
      final box =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await box.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'build/release-checks/$name.png',
      ).writeAsBytes(bytes!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'cold confirmation without session overrides restored guest home',
    (tester) async {
      await tester.runAsync(() => store.setActive(true));
      initialLink = Uri.parse(
        'https://pengajianam-stpm.pages.dev/email-confirmed',
      );
      await mount(tester);
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(
        container
            .read(appRouterProvider)
            .routeInformationProvider
            .value
            .uri
            .path,
        RoutePaths.login,
      );
      expect(find.text('Cuba tanpa akaun'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'login to guest dashboard needs no credentials or backend identity',
    (tester) async {
      await mount(tester);
      final button = find.text('Cuba tanpa akaun');
      expect(button, findsOneWidget);
      await capture(tester, 'guest-login-ui');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(container.read(guestModeProvider), true);
      expect(
        container.read(authSessionControllerProvider).isAuthenticated,
        false,
      );
      expect(container.read(homeControllerProvider).status, HomeStatus.success);
      expect(find.textContaining('Mod Tetamu'), findsNothing);
      expect(find.text('Daftar akaun'), findsNothing);
      expect(tester.takeException(), isNull);
      await capture(tester, 'guest-home-ui');
      final router = container.read(appRouterProvider);
      for (final destination in [RouteNames.topics, RouteNames.quiz]) {
        router.goNamed(destination);
        await tester.pumpAndSettle();
        expect(find.textContaining('Mod Tetamu'), findsNothing);
        expect(find.text('Daftar akaun'), findsNothing);
      }
      router.goNamed(RouteNames.leaderboard);
      await tester.pumpAndSettle();
      expect(find.text('Sertai ranking pembelajaran'), findsOneWidget);
      expect(find.text('Daftar akaun'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await capture(tester, 'guest-ranking-gate-ui');
      router.goNamed(RouteNames.profile);
      await tester.pumpAndSettle();
      expect(find.text('Simpan kemajuan anda'), findsOneWidget);
      expect(find.text('Edit Profil'), findsNothing);
      expect(find.textContaining('Mod Tetamu'), findsNothing);
      await capture(tester, 'guest-profile-contextual-ui');
      await tester.ensureVisible(find.text('Daftar akaun'));
      await tester.tap(find.text('Daftar akaun'));
      await tester.pumpAndSettle();
      expect(find.byType(RegisterPage), findsOneWidget);
      router.pop();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Sudah ada akaun? Log masuk'));
      await tester.tap(find.text('Sudah ada akaun? Log masuk'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginPage), findsOneWidget);
      expect(await store.active, true);
      router.goNamed(RouteNames.profile);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      unawaited(router.pushNamed(RouteNames.mistakeBook));
      await tester.pumpAndSettle();
      expect(find.textContaining('Buku Kesilapan'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('guest mode restores on application restart', (tester) async {
    await store.setActive(true);
    await mount(tester);
    expect(container.read(guestModeProvider), true);
    expect(container.read(homeControllerProvider).status, HomeStatus.success);
    expect(find.textContaining('Mod Tetamu'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('guest opens Semester 1 essay from the default semester', (
    tester,
  ) async {
    await store.setActive(true);
    await mount(tester);
    container.read(appRouterProvider).goNamed(RouteNames.topics);
    await tester.pumpAndSettle();
    final card = find.byKey(const Key('semester-1-bahagian-c'));
    await tester.ensureVisible(card);
    await tester.tap(card);
    await tester.pumpAndSettle();
    expect(find.text('BAHAGIAN C · SEMESTER 1'), findsOneWidget);
    final start = find.text('Mula latihan');
    await tester.ensureVisible(start);
    await tester.tap(start);
    await tester.pumpAndSettle();
    expect(find.text('Integriti penjawat awam'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  for (final semester in [2, 3]) {
    testWidgets(
      'guest can select Semester $semester and start a 20 question quiz',
      (tester) async {
        await store.setActive(true);
        await mount(tester);
        container.read(appRouterProvider).goNamed(RouteNames.topics);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(Key('topics-semester-option-$semester')));
        await tester.pumpAndSettle();
        final topics = container.read(topicsControllerProvider);
        expect(topics.selectedSemester, semester);
        expect(topics.semesterTopics, hasLength(semester == 2 ? 1 : 5));
        expect(topics.totalQuestions, semester == 2 ? 148 : 154);
        expect(find.textContaining('Mod Tetamu'), findsNothing);
        await capture(tester, 'guest-semester$semester-topics-ui');
        final essay = find.byKey(Key('semester-$semester-bahagian-c'));
        await tester.scrollUntilVisible(
          essay,
          180,
          scrollable: find
              .descendant(
                of: find.byKey(
                  const PageStorageKey<String>('topics-page-content'),
                ),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(essay);
        await tester.pumpAndSettle();
        expect(
          find.text('3 langkah · 2 percubaan setiap langkah'),
          findsOneWidget,
        );
        final start = find.text('Mula latihan');
        await tester.ensureVisible(start);
        await tester.tap(start);
        await tester.pumpAndSettle();
        expect(
          find.text(
            semester == 2
                ? 'Kedaulatan Undang-Undang'
                : 'Kerjasama bencana serantau',
          ),
          findsOneWidget,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();
        final firstTopic = find.byKey(Key('topics-topic-topic-s$semester-01'));
        await tester.scrollUntilVisible(
          firstTopic,
          300,
          scrollable: find
              .descendant(
                of: find.byKey(
                  const PageStorageKey<String>('topics-page-content'),
                ),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(firstTopic);
        await tester.pumpAndSettle();
        final count = find.byKey(const Key('quiz-hub-count-20'));
        final quizScroll = find
            .descendant(
              of: find.byKey(const PageStorageKey<String>('quiz-hub-content')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(count, 300, scrollable: quizScroll);
        await tester.tap(count);
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Lihat Arahan Kuiz'),
          300,
          scrollable: quizScroll,
        );
        await tester.tap(find.text('Lihat Arahan Kuiz'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Mula Kuiz'),
          300,
          scrollable: find
              .descendant(
                of: find.byType(ListView).first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.tap(find.text('Mula Kuiz'));
        await tester.pumpAndSettle();
        final quiz = container.read(quizSessionControllerProvider);
        expect(quiz.questions, hasLength(20));
        expect(
          quiz.questions.every((q) => q.topicId == 'topic-s$semester-01'),
          true,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }

  testWidgets('account prompts stay usable on small screens with large text', (
    tester,
  ) async {
    await mount(tester);
    await tester.ensureVisible(find.text('Cuba tanpa akaun'));
    await tester.tap(find.text('Cuba tanpa akaun'));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final router = container.read(appRouterProvider);
    for (final route in [
      RouteNames.profile,
      RouteNames.leaderboard,
      RouteNames.editProfile,
    ]) {
      router.goNamed(route);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Daftar akaun'));
      await tester.pumpAndSettle();
      expect(find.text('Daftar akaun').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
