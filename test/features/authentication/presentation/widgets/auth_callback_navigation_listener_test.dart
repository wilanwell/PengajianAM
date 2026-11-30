import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pengajian_am_stpm_objektif/app/router/app_router.dart';
import 'package:pengajian_am_stpm_objektif/app/router/route_names.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/services/auth_callback_service.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_registration_result.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/widgets/auth_callback_navigation_listener.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AuthRepository implements AuthSessionRepository {
  bool signedIn = true;
  @override
  AuthSession? get currentSession => signedIn
      ? AuthSession(
          isAuthenticated: true,
          userId: 'callback-user',
          signedInAt: DateTime(2026),
        )
      : null;
  @override
  Stream<AuthSession?> get authStateChanges => const Stream.empty();
  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async => currentSession!;
  @override
  Future<AuthRegistrationResult> signUp({
    required String displayName,
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> signOut() async {}
  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}
  @override
  Future<void> updatePassword({required String newPassword}) async {}
}

class _Service implements AuthCallbackService {
  int calls = 0;
  AuthCallbackResult result = const AuthCallbackResult(
    AuthCallbackDestination.home,
  );
  @override
  Future<AuthCallbackResult> resolve(Uri uri) async {
    calls++;
    return result;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final link = Uri.parse(
    'com.welljoel.pengajianam://email-confirmed/?code=test-only',
  );
  late StreamController<Uri> links;
  late _Service service;
  late _AuthRepository repository;
  late GoRouter router;
  Future<void> mount(
    WidgetTester tester, {
    Uri? initial,
    Uri? webOrigin,
  }) async {
    links = StreamController<Uri>.broadcast();
    service = _Service();
    repository = _AuthRepository();
    router = GoRouter(
      initialLocation: '/before',
      routes: [
        GoRoute(
          path: '/before',
          builder: (_, _) => const Scaffold(body: Text('Before callback')),
        ),
        GoRoute(
          path: '/auth/callback',
          name: RouteNames.authCallback,
          builder: (_, _) => const Scaffold(body: Text('Checking callback')),
        ),
        GoRoute(
          path: '/home',
          name: RouteNames.home,
          builder: (_, _) => const Scaffold(body: Text('Dashboard')),
        ),
        GoRoute(
          path: '/login',
          name: RouteNames.login,
          builder: (_, state) =>
              Scaffold(body: Text('Log Masuk ${state.extra ?? ''}')),
        ),
        GoRoute(
          path: '/reset-password',
          name: RouteNames.resetPassword,
          builder: (_, _) => const Scaffold(body: Text('Reset password')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appRouterProvider.overrideWithValue(router),
          authSessionRepositoryProvider.overrideWithValue(repository),
          authCallbackServiceProvider.overrideWithValue(service),
          authCallbackOriginProvider.overrideWithValue(webOrigin),
          authCallbackInitialLinkProvider.overrideWithValue(
            () async => initial,
          ),
          authCallbackLinkStreamProvider.overrideWithValue(links.stream),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => AuthCallbackNavigationListener(child: child!),
        ),
      ),
    );
  }

  tearDown(() async {
    await links.close();
    router.dispose();
  });

  testWidgets(
    'cold link with session opens dashboard and does not leak URI to route',
    (tester) async {
      await mount(tester, initial: link);
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
      expect(router.routeInformationProvider.value.uri.toString(), '/home');
      expect(service.calls, 1);
    },
  );
  testWidgets('warm link without session opens login with notice', (
    tester,
  ) async {
    await mount(tester);
    await tester.pumpAndSettle();
    repository.signedIn = false;
    service.result = const AuthCallbackResult(
      AuthCallbackDestination.login,
      message: 'Sila log masuk.',
    );
    links.add(link);
    await tester.pumpAndSettle();
    expect(find.text('Log Masuk Sila log masuk.'), findsOneWidget);
  });
  testWidgets('captured browser callback is exchanged once before navigation', (
    tester,
  ) async {
    final uri = Uri.parse(
      'http://localhost:8787/auth/callback?flow=confirmation&code=test-only',
    );
    await mount(
      tester,
      initial: uri,
      webOrigin: Uri.parse('http://localhost:8787'),
    );
    links.add(uri);
    await tester.pumpAndSettle();
    expect(service.calls, 1);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.toString(), '/home');
  });
  testWidgets('initial/stream duplicate exchanges only once', (tester) async {
    await mount(tester, initial: link);
    links.add(link);
    await tester.pumpAndSettle();
    expect(service.calls, 1);
  });
  testWidgets('recovery keeps reset-password destination', (tester) async {
    await mount(tester);
    await tester.pumpAndSettle();
    service.result = const AuthCallbackResult(
      AuthCallbackDestination.resetPassword,
    );
    links.add(
      Uri.parse(
        'com.welljoel.pengajianam://reset-password/?code=recovery-only',
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reset password'), findsOneWidget);
  });
  testWidgets('unrelated links are ignored', (tester) async {
    await mount(tester);
    await tester.pumpAndSettle();
    links.add(Uri.parse('https://evil.example/email-confirmed?code=test'));
    await tester.pumpAndSettle();
    expect(find.text('Before callback'), findsOneWidget);
    expect(service.calls, 0);
  });
  testWidgets('dashboard requires actual authenticated app state', (
    tester,
  ) async {
    await mount(tester);
    await tester.pumpAndSettle();
    repository.signedIn = false;
    links.add(link);
    await tester.pumpAndSettle();
    expect(find.textContaining('Log Masuk'), findsOneWidget);
    expect(find.text('Dashboard'), findsNothing);
  });
}
