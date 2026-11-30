import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/services/email_confirmation_resender.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_registration_result.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/exceptions/authentication_failure.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/login_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/login_state.dart';

class _Auth implements AuthSessionRepository {
  _Auth(this.failure);
  final AuthenticationFailure failure;
  final emails = <String>[];

  @override
  AuthSession? get currentSession => null;
  @override
  Stream<AuthSession?> get authStateChanges => const Stream.empty();
  @override
  Future<AuthSession> signInWithPassword({
    required String email,
    required String password,
  }) async {
    emails.add(email);
    throw failure;
  }

  @override
  Future<AuthRegistrationResult> signUp({
    required String displayName,
    required String email,
    required String password,
  }) => throw UnimplementedError();
  @override
  Future<void> sendPasswordResetEmail({required String email}) async {}
  @override
  Future<void> updatePassword({required String newPassword}) async {}
  @override
  Future<void> signOut() async {}
}

class _Resender implements EmailConfirmationResender {
  _Resender([this.failure]);
  final AuthenticationFailure? failure;
  final sent = <String>[];
  @override
  Future<void> resend({required String email}) async {
    sent.add(email);
    if (failure != null) throw failure!;
  }
}

ProviderContainer _container(_Auth auth, _Resender resender) =>
    ProviderContainer(
      overrides: [
        authSessionRepositoryProvider.overrideWithValue(auth),
        emailConfirmationResenderProvider.overrideWithValue(resender),
      ],
    );

Future<LoginController> _login(ProviderContainer c, String email) async {
  final controller = c.read(loginControllerProvider.notifier)
    ..emailChanged(email)
    ..passwordChanged('rahsia123');
  await controller.login();
  return controller;
}

void main() {
  test('an unconfirmed email offers and sends a new confirmation', () async {
    final auth = _Auth(const EmailNotConfirmedFailure());
    final resender = _Resender();
    final c = _container(auth, resender);
    addTearDown(c.dispose);

    final controller = await _login(c, 'aina@example.com');
    var state = c.read(loginControllerProvider);
    expect(state.status, LoginStatus.failure);
    expect(state.needsEmailConfirmation, isTrue);
    expect(state.errorMessage, contains('Spam'));

    await controller.resendConfirmationEmail();
    state = c.read(loginControllerProvider);
    expect(resender.sent, ['aina@example.com']);
    expect(state.resendStatus, ConfirmationResendStatus.sent);
    expect(state.resendMessage, contains('aina@example.com'));
  });

  test('a resend that is rate limited shows why', () async {
    final c = _container(
      _Auth(const EmailNotConfirmedFailure()),
      _Resender(const AuthenticationFailure('Tunggu seminit.')),
    );
    addTearDown(c.dispose);
    final controller = await _login(c, 'aina@example.com');
    await controller.resendConfirmationEmail();
    final state = c.read(loginControllerProvider);
    expect(state.resendStatus, ConfirmationResendStatus.failure);
    expect(state.resendMessage, 'Tunggu seminit.');
  });

  test('other sign-in failures do not offer a resend', () async {
    final resender = _Resender();
    final c = _container(
      _Auth(const AuthenticationFailure('E-mel atau kata laluan tidak betul.')),
      resender,
    );
    addTearDown(c.dispose);
    final controller = await _login(c, 'aina@example.com');
    expect(c.read(loginControllerProvider).needsEmailConfirmation, isFalse);
    await controller.resendConfirmationEmail();
    expect(resender.sent, isEmpty);
  });

  test('editing the email hides the resend offer', () async {
    final c = _container(_Auth(const EmailNotConfirmedFailure()), _Resender());
    addTearDown(c.dispose);
    final controller = await _login(c, 'aina@example.com');
    controller.emailChanged('lain@example.com');
    expect(c.read(loginControllerProvider).needsEmailConfirmation, isFalse);
  });

  test('an expired link can get a new email without a password', () async {
    final resender = _Resender();
    final c = _container(
      _Auth(const AuthenticationFailure('E-mel atau kata laluan tidak betul.')),
      resender,
    );
    addTearDown(c.dispose);
    final controller = c.read(loginControllerProvider.notifier);

    await controller.resendConfirmationEmail(email: ' aina@example.com ');

    final state = c.read(loginControllerProvider);
    expect(resender.sent, ['aina@example.com']);
    expect(state.resendStatus, ConfirmationResendStatus.sent);
    expect(state.resendMessage, contains('Jika akaun aina@example.com'));
  });

  test('a mistyped password still allows asking for a new email', () async {
    final resender = _Resender();
    final c = _container(
      _Auth(const AuthenticationFailure('E-mel atau kata laluan tidak betul.')),
      resender,
    );
    addTearDown(c.dispose);
    final controller = await _login(c, 'aina@example.com');

    await controller.resendConfirmationEmail(email: 'aina@example.com');

    expect(resender.sent, ['aina@example.com']);
  });

  test('asking without a valid email explains what to do', () async {
    final resender = _Resender();
    final c = _container(_Auth(const AuthenticationFailure('x')), resender);
    addTearDown(c.dispose);
    final controller = c.read(loginControllerProvider.notifier);

    await controller.resendConfirmationEmail(email: 'aina');

    final state = c.read(loginControllerProvider);
    expect(resender.sent, isEmpty);
    expect(state.resendStatus, ConfirmationResendStatus.failure);
    expect(state.resendMessage, contains('Masukkan alamat e-mel'));
  });

  test('sign-in sends exactly the email given at submit', () async {
    final auth = _Auth(const AuthenticationFailure('x'));
    final c = _container(auth, _Resender());
    addTearDown(c.dispose);
    await _login(c, ' aina@example.com ');
    expect(auth.emails, ['aina@example.com']);
  });
}
