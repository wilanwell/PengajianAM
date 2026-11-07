import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/network/domain/services/network_request_executor.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/repositories/supabase_auth_session_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late SupabaseAuthSessionRepository repository;
  late Uri requestUri;
  late Map<String, dynamic> requestBody;

  setUp(() async {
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
}
