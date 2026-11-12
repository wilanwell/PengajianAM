enum LoginStatus { initial, loading, success, failure }

/// Progress of "Hantar semula e-mel pengesahan" on the login page.
enum ConfirmationResendStatus { idle, sending, sent, failure }

class LoginState {
  const LoginState({
    this.email = '',
    this.password = '',
    this.isPasswordVisible = false,
    this.status = LoginStatus.initial,
    this.errorMessage,
    this.needsEmailConfirmation = false,
    this.resendStatus = ConfirmationResendStatus.idle,
    this.resendMessage,
  });

  final String email;
  final String password;
  final bool isPasswordVisible;
  final LoginStatus status;
  final String? errorMessage;

  /// The last sign-in failed only because the email is not confirmed yet.
  final bool needsEmailConfirmation;
  final ConfirmationResendStatus resendStatus;
  final String? resendMessage;

  bool get isLoading {
    return status == LoginStatus.loading;
  }

  LoginState copyWith({
    String? email,
    String? password,
    bool? isPasswordVisible,
    LoginStatus? status,
    String? errorMessage,
    bool clearErrorMessage = false,
    bool? needsEmailConfirmation,
    ConfirmationResendStatus? resendStatus,
    String? resendMessage,
    bool clearResendMessage = false,
  }) {
    return LoginState(
      email: email ?? this.email,
      password: password ?? this.password,
      isPasswordVisible: isPasswordVisible ?? this.isPasswordVisible,
      status: status ?? this.status,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
      needsEmailConfirmation:
          needsEmailConfirmation ?? this.needsEmailConfirmation,
      resendStatus: resendStatus ?? this.resendStatus,
      resendMessage: clearResendMessage
          ? null
          : resendMessage ?? this.resendMessage,
    );
  }
}
