import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/config/auth_callback_links.dart';
import '../../../../core/errors/error_reporter.dart';
import '../../../../core/network/domain/exceptions/network_request_timeout_failure.dart';
import '../../../../core/network/domain/services/network_request_executor.dart';
import '../../../../core/network/presentation/providers/network_request_executor_provider.dart';
import '../../../../core/platform/browser_bridge.dart';
import '../../../../core/services/supabase_client_provider.dart';
import '../../domain/exceptions/authentication_failure.dart';

final emailConfirmationResenderProvider = Provider<EmailConfirmationResender>((
  ref,
) {
  return SupabaseEmailConfirmationResender(
    ref.read(supabaseClientProvider),
    ref.read(networkRequestExecutorProvider),
  );
});

/// Sends a new sign-up confirmation email.
///
/// Learners whose first email went to Spam, expired, or was consumed by a
/// mail scanner had no way to get a new link and stayed locked out.
abstract interface class EmailConfirmationResender {
  Future<void> resend({required String email});
}

class SupabaseEmailConfirmationResender implements EmailConfirmationResender {
  const SupabaseEmailConfirmationResender(
    this._client,
    this._requestExecutor, {
    this.webOrigin,
  });

  final SupabaseClient _client;
  final NetworkRequestExecutor _requestExecutor;
  final Uri? webOrigin;

  @override
  Future<void> resend({required String email}) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      throw const AuthenticationFailure('Masukkan alamat e-mel anda.');
    }
    try {
      await _requestExecutor.run<ResendResponse>(
        request: () => _client.auth.resend(
          type: OtpType.signup,
          email: normalizedEmail,
          emailRedirectTo: AuthCallbackLinks.confirmationRedirect(
            webOrigin ?? browserOrigin,
          ),
        ),
      );
    } on NetworkRequestTimeoutFailure catch (error) {
      throw AuthenticationFailure(error.message);
    } on AuthException catch (error) {
      final message = error.message.toLowerCase();
      if (message.contains('rate limit') ||
          message.contains('for security purposes') ||
          message.contains('too many')) {
        throw const AuthenticationFailure(
          'E-mel pengesahan baru sahaja dihantar. '
          'Tunggu seminit sebelum meminta lagi.',
        );
      }
      throw const AuthenticationFailure(
        'E-mel pengesahan tidak dapat dihantar sekarang. Sila cuba semula.',
      );
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      throw const AuthenticationFailure(
        'Tidak dapat berhubung dengan pelayan. '
        'Semak sambungan Internet anda.',
      );
    }
  }
}
