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

  /// Sends a new confirmation email to the address that just failed sign-in.
  Future<void> resendConfirmationEmail() async {
    if (!state.needsEmailConfirmation ||
        state.resendStatus == ConfirmationResendStatus.sending) {
      return;
    }
    final email = state.email.trim();
    state = state.copyWith(
      resendStatus: ConfirmationResendStatus.sending,
      clearResendMessage: true,
    );
    try {
      await ref.read(emailConfirmationResenderProvider).resend(email: email);
      state = state.copyWith(
        resendStatus: ConfirmationResendStatus.sent,
        resendMessage:
            'E-mel pengesahan baharu telah dihantar ke $email. '
            'Semak peti masuk dan folder Spam atau Junk, kemudian buka '
            'pautan terbaharu.',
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

  void reset() {
    state = const LoginState();
  }
}
