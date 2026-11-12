class AuthenticationFailure implements Exception {
  const AuthenticationFailure(this.message);

  final String message;

  @override
  String toString() {
    return message;
  }
}

/// Sign-in refused because the account's email is not confirmed yet.
///
/// The login page offers to resend the confirmation email for this failure.
class EmailNotConfirmedFailure extends AuthenticationFailure {
  const EmailNotConfirmedFailure()
    : super(
        'E-mel belum disahkan. Semak peti masuk dan folder Spam atau Junk, '
        'atau hantar semula e-mel pengesahan.',
      );
}
