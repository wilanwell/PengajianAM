import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/config/auth_callback_links.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/data/services/auth_callback_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Storage extends GotrueAsyncStorage {
  final values = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => values[key];
  @override
  Future<void> setItem({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<void> removeItem({required String key}) async {
    values.remove(key);
  }
}

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late SupabaseAuthCallbackService service;
  late _Storage storage;
  late List<({Uri uri, Map<String, dynamic> body})> requests;
  var rejectUser = false;
  var emptyRecoverySession = false;
  late Set<String> usedRecoveryHashes;
  final confirmation = Uri.parse(AuthCallbackLinks.confirmationUrl);

  Map<String, dynamic> user({bool confirmed = true}) => {
    'id': 'callback-user',
    'aud': 'authenticated',
    'email': 'test@example.com',
    'created_at': '2026-10-20T00:00:00Z',
    if (confirmed) 'email_confirmed_at': '2026-10-20T00:00:00Z',
    'app_metadata': <String, dynamic>{},
    'user_metadata': <String, dynamic>{},
  };
  Map<String, dynamic> session() {
    final exp =
        DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/
        1000;
    final payload = base64Url
        .encode(utf8.encode(jsonEncode({'sub': 'callback-user', 'exp': exp})))
        .replaceAll('=', '');
    return {
      'access_token': 'e30.$payload.test',
      'refresh_token': 'test-refresh',
      'token_type': 'bearer',
      'expires_in': 3600,
      'user': user(),
    };
  }

  setUp(() async {
    requests = [];
    rejectUser = false;
    emptyRecoverySession = false;
    usedRecoveryHashes = {};
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final rawBody = await utf8.decoder.bind(request).join();
      requests.add((
        uri: request.uri,
        body: rawBody.isEmpty
            ? <String, dynamic>{}
            : jsonDecode(rawBody) as Map<String, dynamic>,
      ));
      Object response;
      if (request.uri.path.endsWith('/verify')) {
        final body = requests.last.body;
        final hash = body['token_hash'] as String?;
        if (body['type'] != 'recovery' ||
            hash == null ||
            !usedRecoveryHashes.add(hash)) {
          request.response.statusCode = 403;
          response = {
            'msg': 'Token has expired or is invalid',
            'error_code': 'otp_expired',
          };
        } else {
          response = emptyRecoverySession ? {'user': user()} : session();
        }
      } else if (request.uri.path.endsWith('/token')) {
        response = session();
      } else if (request.uri.path.endsWith('/user')) {
        if (rejectUser) {
          request.response.statusCode = 401;
          response = {'message': 'Invalid token', 'code': 'bad_jwt'};
        } else {
          response = user();
        }
      } else if (request.uri.path.endsWith('/signup')) {
        response = user(confirmed: false);
      } else {
        response = <String, dynamic>{};
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(response));
      await request.response.close();
    });
    storage = _Storage();
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-publishable-key',
      authOptions: AuthClientOptions(
        autoRefreshToken: false,
        pkceAsyncStorage: storage,
      ),
    );
    service = SupabaseAuthCallbackService(client);
  });
  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test('plain app link without a session goes to login', () async {
    expect(
      (await service.resolve(confirmation)).destination,
      AuthCallbackDestination.login,
    );
    expect(requests, isEmpty);
  });
  test('existing session is checked with Auth before dashboard', () async {
    await client.auth.setInitialSession(jsonEncode(session()));
    expect(
      (await service.resolve(confirmation)).destination,
      AuthCallbackDestination.home,
    );
    expect(requests.single.uri.path, '/auth/v1/user');
  });
  test('revoked session falls back to login', () async {
    await client.auth.setInitialSession(jsonEncode(session()));
    rejectUser = true;
    expect(
      (await service.resolve(confirmation)).destination,
      AuthCallbackDestination.login,
    );
  });
  test('PKCE confirmation exchanges once and opens dashboard', () async {
    await client.auth.signUp(
      email: 'test@example.com',
      password: 'test-password-only',
    );
    final result = await service.resolve(
      confirmation.replace(queryParameters: {'code': 'test-code'}),
    );
    expect(result.destination, AuthCallbackDestination.home);
    final exchange = requests
        .where((r) => r.uri.path.endsWith('/token'))
        .single;
    expect(exchange.uri.queryParameters['grant_type'], 'pkce');
    expect(exchange.body['auth_code'], 'test-code');
    expect(exchange.body['code_verifier'], isNotEmpty);
    expect(storage.values, isEmpty);
  });

  test('web PKCE recovery exchanges on its own origin', () async {
    service = SupabaseAuthCallbackService(
      client,
      webOrigin: Uri.parse('http://localhost:8787'),
    );
    await client.auth.resetPasswordForEmail('test@example.com');
    final result = await service.resolve(
      Uri.parse(
        'http://localhost:8787/auth/callback?flow=recovery&code=test-code',
      ),
    );
    expect(result.destination, AuthCallbackDestination.resetPassword);
    expect(requests.where((r) => r.uri.path.endsWith('/token')).length, 1);
  });

  test(
    'web email recovery hash works in a browser without the PKCE verifier',
    () async {
      service = SupabaseAuthCallbackService(
        client,
        webOrigin: Uri.parse('https://learn.example'),
      );
      expect(storage.values, isEmpty);
      final result = await service.resolve(
        Uri.parse(
          'https://learn.example/auth/callback?flow=recovery#token_hash=test-recovery-hash&type=recovery',
        ),
      );
      expect(result.destination, AuthCallbackDestination.resetPassword);
      expect(requests.single.uri.path, '/auth/v1/verify');
      expect(requests.single.body['token_hash'], 'test-recovery-hash');
      expect(requests.single.body['type'], 'recovery');
      expect(requests.single.body.containsKey('code_verifier'), isFalse);
      expect(requests.single.body.containsKey('email'), isFalse);
      expect(client.auth.currentUser?.id, 'callback-user');
    },
  );

  test('a consumed recovery hash never reuses an old session to reset', () async {
    service = SupabaseAuthCallbackService(
      client,
      webOrigin: Uri.parse('https://learn.example'),
    );
    final uri = Uri.parse(
      'https://learn.example/auth/callback?flow=recovery#token_hash=single-use-hash&type=recovery',
    );
    expect(
      (await service.resolve(uri)).destination,
      AuthCallbackDestination.resetPassword,
    );
    final reused = await service.resolve(uri);
    expect(reused.destination, AuthCallbackDestination.login);
    expect(reused.message, contains('Lupa kata laluan'));
  });

  test(
    'recovery verification without a returned session cannot open reset',
    () async {
      service = SupabaseAuthCallbackService(
        client,
        webOrigin: Uri.parse('https://learn.example'),
      );
      await client.auth.setInitialSession(jsonEncode(session()));
      emptyRecoverySession = true;
      final result = await service.resolve(
        Uri.parse(
          'https://learn.example/auth/callback?flow=recovery#token_hash=test-hash&type=recovery',
        ),
      );
      expect(result.destination, AuthCallbackDestination.login);
      expect(result.message, contains('Lupa kata laluan'));
    },
  );

  test(
    'web hash recovery rejects mixed credentials or wrong intent before network',
    () async {
      service = SupabaseAuthCallbackService(
        client,
        webOrigin: Uri.parse('https://learn.example'),
      );
      for (final suffix in [
        '?flow=confirmation#token_hash=hash&type=recovery',
        '?flow=recovery#token_hash=hash&type=email',
        '?flow=recovery#token_hash=&type=recovery',
        '?flow=recovery&code=code#token_hash=hash&type=recovery',
        '?flow=recovery#token_hash=hash&type=recovery&access_token=token',
      ]) {
        expect(
          (await service.resolve(
            Uri.parse('https://learn.example/auth/callback$suffix'),
          )).destination,
          AuthCallbackDestination.login,
          reason: suffix,
        );
      }
      expect(requests, isEmpty);
    },
  );

  test(
    'old web recovery code missing verifier gives reset-specific guidance',
    () async {
      service = SupabaseAuthCallbackService(
        client,
        webOrigin: Uri.parse('https://learn.example'),
      );
      final result = await service.resolve(
        Uri.parse(
          'https://learn.example/auth/callback?flow=recovery&code=old-email-code',
        ),
      );
      expect(result.destination, AuthCallbackDestination.login);
      expect(result.message, contains('Lupa kata laluan'));
      expect(requests, isEmpty);
    },
  );

  test(
    'web callback rejects foreign origins before any network request',
    () async {
      service = SupabaseAuthCallbackService(
        client,
        webOrigin: Uri.parse('http://localhost:8787'),
      );
      final result = await service.resolve(
        Uri.parse(
          'https://evil.example/auth/callback?flow=recovery&code=test-code',
        ),
      );
      expect(result.destination, AuthCallbackDestination.login);
      expect(requests, isEmpty);
    },
  );
  test(
    'missing verifier on another device goes to login, even with old session',
    () async {
      await client.auth.setInitialSession(jsonEncode(session()));
      final result = await service.resolve(
        confirmation.replace(queryParameters: {'code': 'test-code'}),
      );
      expect(result.destination, AuthCallbackDestination.login);
      expect(requests, isEmpty);
    },
  );
  test(
    'refreshing a scrubbed web callback gives actionable login guidance',
    () async {
      service = SupabaseAuthCallbackService(
        client,
        webOrigin: Uri.parse('http://localhost:8787'),
      );
      final result = await service.resolve(
        Uri.parse(
          'http://localhost:8787/auth/callback?error_code=callback_lost',
        ),
      );
      expect(result.destination, AuthCallbackDestination.login);
      expect(result.message, contains('Buka semula pautan'));
      expect(requests, isEmpty);
    },
  );

  test(
    'native reset URL cannot turn a signup exchange into recovery',
    () async {
      await client.auth.signUp(
        email: 'test@example.com',
        password: 'test-password-only',
      );
      final result = await service.resolve(
        Uri.parse(
          'com.welljoel.pengajianam://reset-password/?code=signup-code',
        ),
      );
      expect(result.destination, AuthCallbackDestination.login);
    },
  );

  test('recovery PKCE opens reset password instead of dashboard', () async {
    await client.auth.resetPasswordForEmail('test@example.com');
    final result = await service.resolve(
      Uri.parse(
        'com.welljoel.pengajianam://reset-password/?code=recovery-code',
      ),
    );
    expect(result.destination, AuthCallbackDestination.resetPassword);
  });
  test(
    'plain recovery link cannot use an ordinary session to reset password',
    () async {
      await client.auth.setInitialSession(jsonEncode(session()));
      expect(
        (await service.resolve(
          Uri.parse('com.welljoel.pengajianam://reset-password/'),
        )).destination,
        AuthCallbackDestination.login,
      );
      expect(requests, isEmpty);
    },
  );
  test(
    'link error takes precedence over code and never exposes its description',
    () async {
      final result = await service.resolve(
        confirmation.replace(
          fragment:
              'error=denied&error_code=otp_expired&error_description=secret-text&code=test-code',
        ),
      );
      expect(result.destination, AuthCallbackDestination.login);
      expect(result.message, isNot(contains('secret-text')));
      expect(requests, isEmpty);
    },
  );
  test('only exact owned callback links are accepted', () async {
    for (final text in [
      'https://evil.example/email-confirmed?code=test',
      'https://${AuthCallbackLinks.host}.evil.example/email-confirmed',
      'http://${AuthCallbackLinks.host}/email-confirmed',
      'https://${AuthCallbackLinks.host}:444/email-confirmed',
      'https://user@${AuthCallbackLinks.host}/email-confirmed',
      'https://${AuthCallbackLinks.host}/email-confirmed/extra',
      'com.welljoel.pengajianam://email-confirmed/extra',
    ]) {
      expect(AuthCallbackLinks.accepts(Uri.parse(text)), isFalse, reason: text);
    }
    expect(
      AuthCallbackLinks.accepts(
        Uri.parse('com.welljoel.pengajianam://email-confirmed/?code=test'),
      ),
      isTrue,
    );
    expect(AuthCallbackLinks.accepts(confirmation), isTrue);
    expect(requests, isEmpty);
  });
}
