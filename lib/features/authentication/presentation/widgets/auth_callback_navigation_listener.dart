import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/router/app_router.dart';
import '../../../../app/router/route_names.dart';
import '../../../../app/session/app_authenticated_session_controller.dart';
import '../../../../core/config/auth_callback_links.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../../core/platform/browser_bridge.dart';
import '../../../../core/services/supabase_client_provider.dart';
import '../../data/services/auth_callback_service.dart';
import '../controllers/auth_session_controller.dart';

final authCallbackServiceProvider = Provider<AuthCallbackService>((ref) {
  return SupabaseAuthCallbackService(ref.read(supabaseClientProvider));
});

final authCallbackInitialLinkProvider = Provider<Future<Uri?> Function()>((
  ref,
) {
  return browserOrigin == null
      ? () => AppLinks().getInitialLink()
      : () async => initialAuthUri;
});

final authCallbackOriginProvider = Provider<Uri?>((ref) => browserOrigin);

final authCallbackLinkStreamProvider = Provider<Stream<Uri>>((ref) {
  return browserOrigin == null
      ? AppLinks().uriLinkStream
      : const Stream.empty();
});

/// Handles cold and warm links without putting tokens in router URLs or logs.
class AuthCallbackNavigationListener extends ConsumerStatefulWidget {
  const AuthCallbackNavigationListener({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<AuthCallbackNavigationListener> createState() =>
      _AuthCallbackNavigationListenerState();
}

class _AuthCallbackNavigationListenerState
    extends ConsumerState<AuthCallbackNavigationListener> {
  StreamSubscription<Uri>? _subscription;
  Uri? _lastUri;
  int _requestId = 0;
  Future<void> _work = Future<void>.value();

  @override
  void initState() {
    super.initState();
    try {
      _subscription = ref
          .read(authCallbackLinkStreamProvider)
          .listen(_enqueue, onError: (Object error, StackTrace stackTrace) {});
      unawaited(_readInitialLink());
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // Platforms/tests without the AppLinks plugin still start normally.
    }
  }

  Future<void> _readInitialLink() async {
    try {
      final uri = await ref.read(authCallbackInitialLinkProvider)();
      if (mounted && uri != null) _enqueue(uri);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
    }
  }

  void _enqueue(Uri uri) {
    if (!mounted ||
        !AuthCallbackLinks.accepts(
          uri,
          webOrigin: ref.read(authCallbackOriginProvider),
        ) ||
        uri == _lastUri) {
      return;
    }
    clearAuthUri();
    _lastUri = uri;
    final requestId = ++_requestId;
    // Serialize exchanges so an older request cannot overwrite a newer session.
    _work = _work.then((_) => _resolve(uri, requestId));
  }

  Future<void> _resolve(Uri uri, int requestId) async {
    final frame = Completer<void>();
    WidgetsBinding.instance.addPostFrameCallback((_) => frame.complete());
    WidgetsBinding.instance.scheduleFrame();
    await frame.future;
    if (!mounted || requestId != _requestId) return;
    final router = ref.read(appRouterProvider);
    router.goNamed(RouteNames.authCallback);
    var result = SupabaseAuthCallbackService.loginResult;
    try {
      result = await ref.read(authCallbackServiceProvider).resolve(uri);
      if (!mounted || requestId != _requestId) return;
      if (result.destination == AuthCallbackDestination.home) {
        await ref
            .read(authSessionControllerProvider.notifier)
            .loadSession(forceRefresh: true);
        final error = await ref
            .read(appAuthenticatedSessionControllerProvider.notifier)
            .prepareAuthenticatedSession();
        if (error != null) result = SupabaseAuthCallbackService.loginResult;
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      result = SupabaseAuthCallbackService.loginResult;
    }
    if (!mounted || requestId != _requestId) return;
    switch (result.destination) {
      case AuthCallbackDestination.home:
        router.goNamed(RouteNames.home);
      case AuthCallbackDestination.resetPassword:
        router.goNamed(RouteNames.resetPassword);
      case AuthCallbackDestination.login:
        router.goNamed(RouteNames.login, extra: result.message);
    }
  }

  @override
  void dispose() {
    _requestId++;
    unawaited(_subscription?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
