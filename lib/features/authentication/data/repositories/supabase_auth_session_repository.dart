import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/auth_callback_links.dart';
import '../../../../core/platform/browser_bridge.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../../core/network/domain/exceptions/network_request_timeout_failure.dart';
import '../../../../core/network/domain/services/network_request_executor.dart';
import '../../domain/entities/auth_registration_result.dart';
import '../../domain/entities/auth_session.dart';
import '../../domain/exceptions/authentication_failure.dart';
import '../../domain/repositories/auth_session_repository.dart';
import '../../domain/validators/auth_validators.dart';

class SupabaseAuthSessionRepository implements AuthSessionRepository {
  const SupabaseAuthSessionRepository(
    this._client,
    this._requestExecutor, {
    Uri? webOrigin,
  }) : _webOrigin = webOrigin;

  final Uri? _webOrigin;
  Uri? get _origin => _webOrigin ?? browserOrigin;

  String get _confirmationRedirect => _origin == null
      ? emailConfirmationRedirectUrl
      : AuthCallbackLinks.webCallback(_origin!, recovery: false).toString();

  String get _recoveryRedirect => _origin == null
      ? _passwordRecoveryRedirectUrl
      : AuthCallbackLinks.webCallback(_origin!, recovery: true).toString();

  // Verified Android App Link, with an HTTPS fallback for older installations.
  static const String emailConfirmationRedirectUrl =
      AuthCallbackLinks.confirmationUrl;

  static const String _passwordRecoveryRedirectUrl =
      'com.welljoel.pengajianam://'
      'reset-password/';

  /// One email, one account: shown when sign-up meets an existing account.
  static const String duplicateEmailMessage =
      'E-mel ini telah didaftarkan. Sila log masuk, atau gunakan '
      '"Lupa kata laluan" jika anda terlupa kata laluan.';

  final SupabaseClient _client;
  final NetworkRequestExecutor _requestExecutor;

  @override
  AuthSession? get currentSession {
    return _mapSession(_client.auth.currentSession);
  }

  @override
  Stream<AuthSession?> get authStateChanges {
    return _client.auth.onAuthStateChange.map((authState) {
      return _mapSession(authState.session);
    });
  }

  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _requestExecutor.run<AuthResponse>(
        request: () {
          return _client.auth.signInWithPassword(
            email: email.trim(),
            password: password,
          );
        },
      );

      final session = _mapSession(response.session);

      if (session == null) {
        throw const AuthenticationFailure(
          'Sesi log masuk tidak dapat diwujudkan.',
        );
      }

      return session;
    } on AuthenticationFailure {
      rethrow;
    } on NetworkRequestTimeoutFailure catch (error) {
      throw AuthenticationFailure(error.message);
    } on AuthException catch (error) {
      if (error.message.toLowerCase().contains('email not confirmed')) {
        throw const EmailNotConfirmedFailure();
      }
      throw AuthenticationFailure(_mapAuthErrorMessage(error.message));
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      throw const AuthenticationFailure(
        'Tidak dapat berhubung dengan pelayan. '
        'Semak sambungan Internet anda.',
      );
    }
  }

  @override
  Future<AuthRegistrationResult> signUp({
    required String displayName,
    required String email,
    required String password,
  }) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();

      final response = await _requestExecutor.run<AuthResponse>(
        request: () {
          return _client.auth.signUp(
            email: normalizedEmail,
            password: password,
            data: {'display_name': displayName.trim()},
            emailRedirectTo: _confirmationRedirect,
          );
        },
      );

      final user = response.user;

      if (user == null) {
        throw const AuthenticationFailure('Akaun tidak dapat dicipta.');
      }

      // With email confirmation on, Supabase answers a sign-up for an email
      // that already has an account with a stand-in user that has no
      // identities, instead of an error. No account is created; treating it
      // as success told the learner to check their inbox and bound guest
      // progress to an id that belongs to no one.
      if (user.identities?.isEmpty ?? false) {
        throw const AuthenticationFailure(duplicateEmailMessage);
      }

      return AuthRegistrationResult(
        userId: user.id,
        email: user.email ?? normalizedEmail,
        session: _mapSession(response.session),
      );
    } on AuthenticationFailure {
      rethrow;
    } on NetworkRequestTimeoutFailure catch (error) {
      throw AuthenticationFailure(error.message);
    } on AuthException catch (error) {
      throw AuthenticationFailure(_mapAuthErrorMessage(error.message));
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      throw const AuthenticationFailure(
        'Pendaftaran tidak dapat diselesaikan. '
        'Semak sambungan Internet anda.',
      );
    }
  }

  @override
  Future<void> sendPasswordResetEmail({required String email}) async {
    final normalizedEmail = email.trim().toLowerCase();

    if (normalizedEmail.isEmpty) {
      throw const AuthenticationFailure('Masukkan alamat e-mel anda.');
    }

    try {
      await _requestExecutor.run<void>(
        request: () {
          return _client.auth.resetPasswordForEmail(
            normalizedEmail,
            redirectTo: _recoveryRedirect,
          );
        },
      );
    } on AuthenticationFailure {
      rethrow;
    } on NetworkRequestTimeoutFailure catch (error) {
      throw AuthenticationFailure(error.message);
    } on AuthException catch (error) {
      throw AuthenticationFailure(_mapPasswordResetRequestError(error.message));
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      throw const AuthenticationFailure(
        'Permintaan reset kata laluan '
        'tidak dapat dihantar. '
        'Semak sambungan Internet anda.',
      );
    }
  }

  @override
  Future<void> updatePassword({required String newPassword}) async {
    if (newPassword.length < 8) {
      throw const AuthenticationFailure(
        'Kata laluan baharu mestilah '
        'sekurang-kurangnya 8 aksara.',
      );
    }

    /*
     * Selepas pautan recovery dibuka,
     * Supabase sepatutnya menyediakan session
     * sementara untuk pengguna tersebut.
     */
    if (_client.auth.currentSession == null) {
      throw const AuthenticationFailure(
        'Sesi pemulihan kata laluan tidak '
        'tersedia. Pautan mungkin telah tamat '
        'atau tidak sah.',
      );
    }

    try {
      final response = await _requestExecutor.run<UserResponse>(
        request: () {
          return _client.auth.updateUser(UserAttributes(password: newPassword));
        },
      );

      if (response.user == null) {
        throw const AuthenticationFailure(
          'Kata laluan baharu tidak dapat '
          'disimpan.',
        );
      }
    } on AuthenticationFailure {
      rethrow;
    } on NetworkRequestTimeoutFailure catch (error) {
      throw AuthenticationFailure(error.message);
    } on AuthException catch (error) {
      throw AuthenticationFailure(_mapPasswordUpdateError(error.message));
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      throw const AuthenticationFailure(
        'Kata laluan tidak dapat dikemas kini. '
        'Semak sambungan Internet anda.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _requestExecutor.run<void>(
        request: () {
          return _client.auth.signOut();
        },
      );
    } on NetworkRequestTimeoutFailure catch (error) {
      throw AuthenticationFailure(error.message);
    } on AuthException catch (error) {
      throw AuthenticationFailure(_mapAuthErrorMessage(error.message));
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      throw const AuthenticationFailure('Log keluar tidak dapat diselesaikan.');
    }
  }

  AuthSession? _mapSession(Session? session) {
    if (session == null) {
      return null;
    }

    return AuthSession(
      isAuthenticated: true,
      userId: session.user.id,
      email: session.user.email,
      signedInAt: DateTime.now(),
    );
  }

  String _mapPasswordResetRequestError(String originalMessage) {
    final message = originalMessage.toLowerCase();

    if (message.contains('email address is invalid') ||
        message.contains('invalid email')) {
      return 'Alamat e-mel tidak sah.';
    }

    if (message.contains('email rate limit exceeded') ||
        message.contains('rate limit') ||
        message.contains('for security purposes')) {
      return 'Terlalu banyak permintaan reset. '
          'Sila tunggu sebentar sebelum '
          'mencuba semula.';
    }

    if (message.contains('network request failed') ||
        message.contains('failed host lookup') ||
        message.contains('connection refused')) {
      return 'Tidak dapat berhubung dengan '
          'pelayan. Semak sambungan '
          'Internet anda.';
    }

    return 'E-mel reset kata laluan tidak '
        'dapat dihantar. Sila cuba semula.';
  }

  String _mapPasswordUpdateError(String originalMessage) {
    final message = originalMessage.toLowerCase();

    if (message.contains('password should be at least') ||
        message.contains('password is too short') ||
        message.contains('weak password')) {
      return 'Kata laluan baharu terlalu lemah. '
          'Gunakan sekurang-kurangnya '
          '8 aksara.';
    }

    if (message.contains('same password') ||
        message.contains('different from the old password')) {
      return 'Kata laluan baharu mestilah '
          'berbeza daripada kata laluan lama.';
    }

    if (message.contains('not logged in') ||
        message.contains('invalid token') ||
        message.contains('token has expired') ||
        message.contains('session')) {
      return 'Sesi pemulihan kata laluan telah '
          'tamat atau tidak sah. Minta pautan '
          'reset yang baharu.';
    }

    if (message.contains('network request failed') ||
        message.contains('failed host lookup') ||
        message.contains('connection refused')) {
      return 'Tidak dapat berhubung dengan '
          'pelayan. Semak sambungan '
          'Internet anda.';
    }

    return 'Kata laluan tidak dapat '
        'dikemas kini. Sila cuba semula.';
  }

  String _mapAuthErrorMessage(String originalMessage) {
    final message = originalMessage.toLowerCase();

    if (message.contains('invalid login credentials')) {
      return 'E-mel atau kata laluan tidak betul.';
    }

    if (message.contains('email not confirmed')) {
      return const EmailNotConfirmedFailure().message;
    }

    if (message.contains('user already registered')) {
      return duplicateEmailMessage;
    }

    if (message.contains('password should be at least') ||
        message.contains('password is too short')) {
      return 'Kata laluan terlalu pendek. Gunakan sekurang-kurangnya '
          '${AuthValidators.newPasswordMinLength} aksara.';
    }

    if (message.contains('email rate limit exceeded')) {
      return 'Terlalu banyak permintaan e-mel. '
          'Sila cuba semula kemudian.';
    }

    if (message.contains('signup is disabled')) {
      return 'Pendaftaran akaun sedang '
          'dinyahaktifkan.';
    }

    if (message.contains('network request failed') ||
        message.contains('failed host lookup') ||
        message.contains('connection refused')) {
      return 'Tidak dapat berhubung dengan pelayan. '
          'Semak sambungan Internet anda.';
    }

    return 'Authentication gagal. '
        'Sila cuba semula.';
  }
}
