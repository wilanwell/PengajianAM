import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_reporter.dart';
import '../../data/services/email_confirmation_resender.dart';
import '../../domain/exceptions/authentication_failure.dart';
import 'auth_session_controller.dart';
import 'login_state.dart';

final loginControllerProvider = NotifierProvider<LoginController, LoginState>(
  LoginController.new,
);

class LoginController extends Notifier<LoginState> {
  @override
  LoginState build() {
    return const LoginState();
  }

  void emailChanged(String value) {
    if (value == state.email) return;
    state = state.copyWith(
      email: value,
      status: LoginStatus.initial,
      clearErrorMessage: true,
      needsEmailConfirmation: false,
      resendStatus: ConfirmationResendStatus.idle,
      clearResendMessage: true,
    );
  }

  void passwordChanged(String value) {
    if (value == state.password) return;
    state = state.copyWith(
      password: value,
      status: LoginStatus.initial,
      clearErrorMessage: true,
    );
  }

  void togglePasswordVisibility() {
    state = state.copyWith(isPasswordVisible: !state.isPasswordVisible);
  }

  Future<void> login() async {
    if (state.isLoading) {
      return;
    }

    state = state.copyWith(
      status: LoginStatus.loading,
      clearErrorMessage: true,
      needsEmailConfirmation: false,
      resendStatus: ConfirmationResendStatus.idle,
      clearResendMessage: true,
    );

    try {
      await ref
          .read(authSessionControllerProvider.notifier)
          .signInWithPassword(
            email: state.email.trim(),
            password: state.password,
          );

      state = state.copyWith(
        status: LoginStatus.success,
        clearErrorMessage: true,
      );
    } on AuthenticationFailure catch (error) {
      state = state.copyWith(
        status: LoginStatus.failure,
        errorMessage: error.message,
        needsEmailConfirmation: error is EmailNotConfirmedFailure,
      );
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      state = state.copyWith(
        status: LoginStatus.failure,
        errorMessage: 'Log masuk tidak dapat diselesaikan.',
      );
    }
  }

  /// Sends a new confirmation email.
  ///
  /// Without [email] it targets the address that just failed sign-in as
  /// unconfirmed. With [email] (the always-visible "Tidak terima e-mel
  /// pengesahan?" link) no password is needed, so learners whose link expired
  /// or who mistype their password can still get a new link.
  Future<void> resendConfirmationEmail({String? email}) async {
    if (state.resendStatus == ConfirmationResendStatus.sending) return;
    if (email == null && !state.needsEmailConfirmation) return;
    final target = (email ?? state.email).trim();
    if (!_looksLikeEmail(target)) {
      state = state.copyWith(
        resendStatus: ConfirmationResendStatus.failure,
        resendMessage:
            'Masukkan alamat e-mel yang anda daftarkan di atas, '
            'kemudian tekan semula.',
      );
      return;
    }
    state = state.copyWith(
      resendStatus: ConfirmationResendStatus.sending,
      clearResendMessage: true,
    );
    try {
      await ref.read(emailConfirmationResenderProvider).resend(email: target);
      state = state.copyWith(
        resendStatus: ConfirmationResendStatus.sent,
        resendMessage: email == null
            ? 'E-mel pengesahan baharu telah dihantar ke $target. '
                  'Semak peti masuk dan folder Spam atau Junk, kemudian buka '
                  'pautan terbaharu.'
            // The server answers the same way for unknown or already
            // confirmed addresses, so do not claim an email was sent.
            : 'Jika akaun $target belum disahkan, e-mel pengesahan baharu '
                  'telah dihantar. Semak peti masuk dan folder Spam atau '
                  'Junk, kemudian buka pautan terbaharu.',
      );
    } on AuthenticationFailure catch (error) {
      state = state.copyWith(
        resendStatus: ConfirmationResendStatus.failure,
        resendMessage: error.message,
      );
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      state = state.copyWith(
        resendStatus: ConfirmationResendStatus.failure,
        resendMessage: 'E-mel pengesahan tidak dapat dihantar sekarang.',
      );
    }
  }

  static bool _looksLikeEmail(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);

  void reset() {
    state = const LoginState();
  }
}
