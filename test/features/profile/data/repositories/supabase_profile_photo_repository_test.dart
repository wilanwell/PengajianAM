import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/network/domain/services/network_request_executor.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/data/repositories/supabase_profile_photo_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/domain/entities/profile_photo_file.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  late HttpServer server;
  late SupabaseClient client;
  late SupabaseProfilePhotoRepository repository;
  final requests =
      <({String method, String path, HttpHeaders headers, List<int> body})>[];
  var rejectUploads = false;
  var quotaFull = false;
  var rejectCleanup = false;
  var quotaRace = false;

  Future<void> signIn(String id) => client.auth.setInitialSession(
    jsonEncode({
      'access_token':
          'e30.${base64Url.encode(utf8.encode(jsonEncode({'sub': id, 'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000}))).replaceAll('=', '')}.test',
      'refresh_token': 'test',
      'token_type': 'bearer',
      'user': {
        'id': id,
        'aud': 'authenticated',
        'created_at': '2026-01-01T00:00:00Z',
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
      },
    }),
  );

  setUp(() async {
    requests.clear();
    rejectUploads = false;
    quotaFull = false;
    rejectCleanup = false;
    quotaRace = false;
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      final bytes = await request.fold<List<int>>(
        [],
        (all, part) => all..addAll(part),
      );
      requests.add((
        method: request.method,
        path: request.uri.path,
        headers: request.headers,
        body: bytes,
      ));
      Object? response;
      if (request.uri.path == '/rest/v1/rpc/accept_profile_content_policy') {
        response = null;
      } else if (request.uri.path == '/functions/v1/profile-photo-cleanup') {
        if (rejectCleanup) request.response.statusCode = 503;
        response = {
          'success': true,
          'remainingSlots': quotaFull ? 0 : 3,
          'deletingAccount': false,
        };
      } else if (request.uri.path.contains('/object/sign/')) {
        response = {
          'signedURL': '/object/sign/profile-photos-v2/photo.jpg?token=test',
        };
      } else if (rejectUploads || quotaFull || quotaRace) {
        if (quotaRace) quotaFull = true;
        request.response.statusCode = 403;
        response = {
          'statusCode': '403',
          'error': 'Forbidden',
          'message': quotaRace
              ? 'database error, code: P0001'
              : 'Upload rejected',
        };
      } else {
        response = {
          'success': true,
          'path': '${requests.length.toRadixString(16).padLeft(32, '0')}.jpg',
        };
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(response));
      await request.response.close();
    });
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    await signIn('user-1');
    repository = SupabaseProfilePhotoRepository(
      client,
      const NetworkRequestExecutor(),
    );
  });
  tearDown(() async {
    await client.dispose();
    await server.close(force: true);
  });

  test(
    'uploads actual bytes under a fresh random name and signs privately',
    () async {
      final photo = ProfilePhotoFile.fromBytes(
        Uint8List.fromList([255, 216, 255, 0, 1, 2, 3]),
      );
      final first = await repository.upload(userId: 'user-1', photo: photo);
      final second = await repository.upload(userId: 'user-1', photo: photo);
      expect(first, matches(RegExp(r'^[a-f0-9]{32}\.jpg$')));
      expect(first, isNot(second));
      expect(requests.first.path, '/rest/v1/rpc/accept_profile_content_policy');
      expect(jsonDecode(utf8.decode(requests.first.body)), {
        'p_version': '1.0',
      });
      expect(requests[1].path, '/functions/v1/profile-photo-cleanup');
      final upload = requests[2];
      expect(upload.path, '/functions/v1/profile-photo-upload');
      expect(upload.headers.contentType?.mimeType, 'image/jpeg');
      expect(latin1.decode(upload.body), contains(latin1.decode(photo.bytes)));
      final url = await repository.createSignedUrl(first);
      expect(url, contains('/storage/v1/object/sign/profile-photos-v2/'));
      expect(jsonDecode(utf8.decode(requests.last.body)), {'expiresIn': 300});
      await repository.removeUnused(first);
      expect(requests.last.path, '/functions/v1/profile-photo-cleanup');
      expect(jsonDecode(utf8.decode(requests.last.body)), {
        'unusedPhotoPath': first,
      });
    },
  );

  test(
    'rejects a different account, invalid data and arbitrary paths before network calls',
    () async {
      final photo = ProfilePhotoFile.fromBytes(
        Uint8List.fromList([255, 216, 255]),
      );
      await expectLater(
        repository.upload(userId: 'other-user', photo: photo),
        throwsStateError,
      );
      expect(
        () => ProfilePhotoFile.fromBytes(Uint8List.fromList([1, 2, 3])),
        throwsFormatException,
      );
      expect(
        () => ProfilePhotoFile.fromBytes(
          Uint8List(ProfilePhotoFile.maxBytes + 1),
        ),
        throwsFormatException,
      );
      expect(
        () => repository.createSignedUrl('../another-bucket/photo.jpg'),
        throwsFormatException,
      );
      expect(requests, isEmpty);
    },
  );

  test(
    'quota errors explain recovery and never replace an existing photo',
    () async {
      quotaFull = true;
      await expectLater(
        repository.upload(
          userId: 'user-1',
          photo: ProfilePhotoFile.fromBytes(
            Uint8List.fromList([255, 216, 255]),
          ),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Had foto sementara'),
          ),
        ),
      );
      expect(requests.where((r) => r.method == 'DELETE'), isEmpty);
    },
  );

  test('failed server cleanup prevents a new upload', () async {
    rejectCleanup = true;
    await expectLater(
      repository.upload(
        userId: 'user-1',
        photo: ProfilePhotoFile.fromBytes(Uint8List.fromList([255, 216, 255])),
      ),
      throwsA(isA<FunctionException>()),
    );
    expect(requests, hasLength(2));
  });

  test(
    'masked SQL errors are explained using the latest server capacity',
    () async {
      quotaRace = true;
      await expectLater(
        repository.upload(
          userId: 'user-1',
          photo: ProfilePhotoFile.fromBytes(
            Uint8List.fromList([255, 216, 255]),
          ),
        ),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('Had foto sementara'),
          ),
        ),
      );
      expect(
        requests.where((r) => r.path == '/functions/v1/profile-photo-cleanup'),
        hasLength(2),
      );
    },
  );

  test(
    'upload failure reaches caller so the existing photo can stay unchanged',
    () async {
      rejectUploads = true;
      await expectLater(
        repository.upload(
          userId: 'user-1',
          photo: ProfilePhotoFile.fromBytes(
            Uint8List.fromList([255, 216, 255]),
          ),
        ),
        throwsA(isA<FunctionException>()),
      );
      expect(requests, hasLength(4));
    },
  );
}
