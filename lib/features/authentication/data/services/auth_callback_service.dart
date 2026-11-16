import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/auth_callback_links.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../../core/platform/browser_bridge.dart';

enum AuthCallbackDestination { home, login, resetPassword }

class AuthCallbackResult {
  const AuthCallbackResult(this.destination, {this.message});
  final AuthCallbackDestination destination;
  final String? message;
}

abstract interface class AuthCallbackService {
  Future<AuthCallbackResult> resolve(Uri uri);
}

class SupabaseAuthCallbackService implements AuthCallbackService {
  const SupabaseAuthCallbackService(this.client, {this.webOrigin});
  final SupabaseClient client;
  final Uri? webOrigin;
  Uri? get _origin => webOrigin ?? browserOrigin;

  static const loginResult = AuthCallbackResult(
    AuthCallbackDestination.login,
    message: 'Jika e-mel sudah disahkan, sila log masuk untuk meneruskan.',
  );

  static const _recoveryFailure = AuthCallbackResult(
    AuthCallbackDestination.login,
    message:
        'Pautan reset belum dapat disahkan. Buka Lupa kata laluan '
        'untuk meminta pautan reset baharu.',
  );

  @override
  Future<AuthCallbackResult> resolve(Uri uri) async {
    if (!AuthCallbackLinks.accepts(uri, webOrigin: _origin)) return loginResult;
    final webRecovery =
        _origin != null &&
        AuthCallbackLinks.isRecovery(uri, webOrigin: _origin);
    try {
      final parameters = {
        ...uri.queryParameters,
        ...Uri.splitQueryString(uri.fragment),
      };
      if (parameters['error_code'] == 'callback_lost') {
        return const AuthCallbackResult(
          AuthCallbackDestination.login,
          message:
              'Buka semula pautan dalam e-mel anda, atau minta pautan '
              'pengesahan/reset baharu pada halaman log masuk.',
        );
      }
      if ([
        'error',
        'error_code',
        'error_description',
      ].any(parameters.containsKey)) {
        if (webRecovery) return _recoveryFailure;
        return const AuthCallbackResult(
          AuthCallbackDestination.login,
          message:
              'Pautan tamat tempoh atau tidak sah. Jika e-mel sudah '
              'disahkan, cuba log masuk. Jika belum, masukkan e-mel anda '
              'dan tekan "Tidak terima e-mel pengesahan?" untuk pautan '
              'baharu.',
        );
      }

      if (parameters.containsKey('token_hash')) {
        // The server verifies the one-use recovery proof from the email.
        // Unlike a PKCE code, this proof does not need browser-local storage.
        final tokenHash = parameters['token_hash'];
        if (!webRecovery ||
            parameters['type'] != 'recovery' ||
            tokenHash == null ||
            tokenHash.isEmpty ||
            const [
              'code',
              'access_token',
              'refresh_token',
            ].any(parameters.containsKey)) {
          return _recoveryFailure;
        }
        final response = await client.auth
            .verifyOTP(type: OtpType.recovery, tokenHash: tokenHash)
            .timeout(const Duration(seconds: 15));
        final session = response.session;
        if (session == null || session.isExpired) return _recoveryFailure;
        return const AuthCallbackResult(AuthCallbackDestination.resetPassword);
      }

      final hasCredentials =
          parameters.containsKey('code') ||
          parameters.containsKey('access_token');
      if (hasCredentials) {
        // This is the only owner of callback exchange. Automatic SDK URI
        // detection is disabled in main.dart to avoid consuming a code twice.
        final response = await client.auth
            .getSessionFromUrl(uri)
            .timeout(const Duration(seconds: 15));
        final recovery =
            response.redirectType == 'recovery' ||
            response.redirectType == 'passwordRecovery';
        if (recovery) {
          return const AuthCallbackResult(
            AuthCallbackDestination.resetPassword,
          );
        }
        if (AuthCallbackLinks.isRecovery(uri, webOrigin: _origin)) {
          // A successful PKCE exchange consumes the verifier; the dedicated
          // recovery callback supplies the flow when the SDK omits redirectType.
          if (_origin == null) return loginResult;
          return const AuthCallbackResult(
            AuthCallbackDestination.resetPassword,
          );
        }
        if (!response.session.isExpired &&
            response.session.user.emailConfirmedAt != null) {
          return const AuthCallbackResult(AuthCallbackDestination.home);
        }
        return loginResult;
      }

      // A plain "Open app" link must not create a session or permit password
      // recovery. Validate an existing session before opening the dashboard.
      if (AuthCallbackLinks.isRecovery(uri, webOrigin: _origin)) {
        return webRecovery ? _recoveryFailure : loginResult;
      }
      final session = client.auth.currentSession;
      if (session == null) return loginResult;
      if (session.isExpired) {
        await client.auth.refreshSession().timeout(const Duration(seconds: 10));
      }
      final user = await client.auth.getUser().timeout(
        const Duration(seconds: 10),
      );
      if (user.user?.id == client.auth.currentSession?.user.id &&
          user.user?.emailConfirmedAt != null) {
        return const AuthCallbackResult(AuthCallbackDestination.home);
      }
    } catch (_, stackTrace) {
      // SDK errors can include the callback URL. Never report credentials.
      reportError(StateError('Authentication callback failed.'), stackTrace);
      // Includes a missing PKCE verifier when the link opens on another device,
      // expired codes and offline requests. Never log callback credentials.
    }
    return webRecovery ? _recoveryFailure : loginResult;
  }
}
