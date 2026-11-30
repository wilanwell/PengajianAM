import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/network/domain/services/network_request_executor.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/repositories/supabase_auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/services/email_confirmation_resender.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/exceptions/authentication_failure.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late SupabaseAuthSessionRepository repository;
  late Uri requestUri;
  late Map<String, dynamic> requestBody;
  // Extra fields merged into the fake /signup response.
  late Map<String, dynamic> signupExtra;

  setUp(() async {
    signupExtra = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      requestUri = request.uri;
      requestBody =
          jsonDecode(await utf8.decoder.bind(request).join())
              as Map<String, dynamic>;
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode(
          request.uri.path.endsWith('/signup')
              ? {
                  'id': 'new-user',
                  'email': 'aina@example.com',
                  'aud': 'authenticated',
                  'created_at': '2026-10-20T00:00:00Z',
                  'app_metadata': <String, dynamic>{},
                  'user_metadata': {'display_name': 'Aina'},
                  ...signupExtra,
                }
              : <String, dynamic>{},
        ),
      );
      await request.response.close();
    });
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-publishable-key',
      authOptions: const AuthClientOptions(
        autoRefreshToken: false,
        authFlowType: AuthFlowType.implicit,
      ),
    );
    repository = SupabaseAuthSessionRepository(
      client,
      const NetworkRequestExecutor(),
    );
  });

  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test(
    'signup sends public confirmation redirect and awaits email verification',
    () async {
      final result = await repository.signUp(
        displayName: ' Aina ',
        email: ' AINA@EXAMPLE.COM ',
        password: 'test-password-only',
      );

      expect(requestUri.path, '/auth/v1/signup');
      expect(
        requestUri.queryParameters['redirect_to'],
        SupabaseAuthSessionRepository.emailConfirmationRedirectUrl,
      );
      expect(requestBody['email'], 'aina@example.com');
      expect(requestBody['data'], {'display_name': 'Aina'});
      expect(result.userId, 'new-user');
      expect(result.session, isNull);
    },
  );

  test('password reset retains its dedicated app deep link', () async {
    await repository.sendPasswordResetEmail(email: ' AINA@EXAMPLE.COM ');

    expect(requestUri.path, '/auth/v1/recover');
    expect(
      requestUri.queryParameters['redirect_to'],
      'com.welljoel.pengajianam://reset-password/',
    );
    expect(requestBody['email'], 'aina@example.com');
  });

  test('web signup and recovery stay on their browser origin', () async {
    repository = SupabaseAuthSessionRepository(
      client,
      const NetworkRequestExecutor(),
      webOrigin: Uri.parse('http://localhost:8787'),
    );
    await repository.signUp(
      displayName: 'Aina',
      email: 'aina@example.com',
      password: 'test-password-only',
    );
    expect(
      requestUri.queryParameters['redirect_to'],
      'http://localhost:8787/auth/callback?flow=confirmation',
    );
    await repository.sendPasswordResetEmail(email: 'aina@example.com');
    expect(
      requestUri.queryParameters['redirect_to'],
      'http://localhost:8787/auth/callback?flow=recovery',
    );
  });

  test('resending web confirmation keeps its browser callback', () async {
    final resender = SupabaseEmailConfirmationResender(
      client,
      const NetworkRequestExecutor(),
      webOrigin: Uri.parse('http://localhost:8787'),
    );
    await resender.resend(email: ' AINA@EXAMPLE.COM ');
    expect(requestUri.path, '/auth/v1/resend');
    expect(
      requestUri.queryParameters['redirect_to'],
      'http://localhost:8787/auth/callback?flow=confirmation',
    );
  });

  test('a new email creates an account with its email identity', () async {
    signupExtra = {
      'identities': [
        {
          'id': 'identity-1',
          'user_id': 'new-user',
          'identity_id': 'identity-1',
          'provider': 'email',
          'identity_data': {'email': 'aina@example.com'},
          'created_at': '2026-10-20T00:00:00Z',
          'last_sign_in_at': '2026-10-20T00:00:00Z',
          'updated_at': '2026-10-20T00:00:00Z',
        },
      ],
    };
    final result = await repository.signUp(
      displayName: 'Aina',
      email: 'aina@example.com',
      password: 'test-password-only',
    );
    expect(result.userId, 'new-user');
  });

  test(
    'an email that already has an account is rejected, not reported as new',
    () async {
      // Supabase's answer for an existing, confirmed email when email
      // confirmation is on: a stand-in user with no identities and no error.
      signupExtra = {'identities': <Object>[]};
      await expectLater(
        repository.signUp(
          displayName: 'Aina',
          email: ' AINA@EXAMPLE.COM ',
          password: 'test-password-only',
        ),
        throwsA(
          isA<AuthenticationFailure>().having(
            (failure) => failure.message,
            'message',
            SupabaseAuthSessionRepository.duplicateEmailMessage,
          ),
        ),
      );
    },
  );
}
