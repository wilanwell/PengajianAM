import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/core/network/domain/services/network_request_executor.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/data/repositories/supabase_user_progress_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_profile_details.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/exceptions/user_progress_failure.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Fixture {
  late final HttpServer server;
  late final SupabaseClient client;
  late final SupabaseUserProgressRepository repository;
  final writes = <({String path, String? owner, Map<String, dynamic> body})>[];
  final profile = <String, dynamic>{
    'id': 'user-1',
    'display_name': 'Aina',
    'semester_label': 'Semester 1',
    'created_at': '2026-01-01T00:00:00Z',
    'avatar_id': 'initials',
    'school': null,
    'stpm_year': null,
  };
  final progress = <String, dynamic>{
    'user_id': 'user-1',
    'total_xp': 1800,
    'completed_quizzes': 8,
    'total_correct_answers': 120,
    'total_quiz_questions': 160,
    'highest_score': 90,
    'completed_topics': 1,
    'current_streak_days': 4,
    'best_streak_days': 9,
    'weekly_answered_questions': [1, 2, 3, 4, 5, 6, 7],
  };
  bool rejectWrite = false;

  Future<void> initialize() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      Object response;
      if (request.method == 'PATCH') {
        final body = Map<String, dynamic>.from(
          jsonDecode(await utf8.decoder.bind(request).join()) as Map,
        );
        writes.add((
          path: request.uri.path,
          owner: request.uri.queryParameters['id'],
          body: body,
        ));
        if (rejectWrite) {
          request.response.statusCode = 400;
          response = {'message': 'Profile write rejected', 'code': '23514'};
        } else {
          profile.addAll(body);
          response = {'id': profile['id']};
        }
      } else if (request.uri.path.endsWith('/profiles')) {
        response = profile;
      } else if (request.uri.path.endsWith('/user_progress')) {
        response = progress;
      } else if (request.uri.path.endsWith('/topics')) {
        response = [
          {'id': 'topic-1'},
          {'id': 'topic-2'},
        ];
      } else if (request.uri.path.endsWith('/rpc/get_my_period_xp')) {
        response = {
          'weeklyXp': 100,
          'monthlyXp': 500,
          'timezone': 'Asia/Kuala_Lumpur',
          'weekStartsAt': '2026-10-12T00:00:00+08:00',
          'weekEndsAt': '2026-10-19T00:00:00+08:00',
          'monthStartsAt': '2026-10-01T00:00:00+08:00',
          'monthEndsAt': '2026-11-01T00:00:00+08:00',
          'serverTime': '2026-10-16T12:00:00+08:00',
        };
      } else {
        request.response.statusCode = 404;
        response = {'message': 'Unexpected request ${request.uri.path}'};
      }
      request.response.headers.contentType = ContentType.json;
      request.response.write(jsonEncode(response));
      await request.response.close();
    });
    client = SupabaseClient(
      'http://127.0.0.1:${server.port}',
      'test-publishable-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    await signIn('user-1');
    repository = SupabaseUserProgressRepository(
      client,
      const NetworkRequestExecutor(),
    );
  }

  Future<void> signIn(String id) => client.auth.setInitialSession(
    jsonEncode({
      'access_token':
          'e30.${base64Url.encode(utf8.encode(jsonEncode({'sub': id, 'role': 'authenticated', 'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000}))).replaceAll('=', '')}.test',
      'token_type': 'bearer',
      'refresh_token': 'test',
      'user': {
        'id': id,
        'aud': 'authenticated',
        'email': 'aina@example.com',
        'app_metadata': <String, dynamic>{},
        'user_metadata': <String, dynamic>{},
        'created_at': '2026-01-01T00:00:00Z',
      },
    }),
  );

  Future<void> dispose() async {
    await client.dispose();
    await server.close(force: true);
  }
}

void main() {
  late _Fixture fixture;
  setUp(() async {
    fixture = _Fixture();
    await fixture.initialize();
  });
  tearDown(() => fixture.dispose());

  test('one profile-only request saves all fields and reloads them', () async {
    final previousLearning = jsonEncode(fixture.progress);
    await fixture.repository.updateProfile(
      userId: 'user-1',
      details: const UserProfileDetails(
        displayName: '  Aina   Najwa ',
        semesterLabel: 'Semester 2',
        avatarId: 'book',
        school: ' SMK Contoh ',
        stpmYear: 2027,
      ),
    );
    expect(fixture.writes, hasLength(1));
    final write = fixture.writes.single;
    expect(write.path, '/rest/v1/profiles');
    expect(write.owner, 'eq.user-1');
    expect(write.body, {
      'display_name': 'Aina Najwa',
      'semester_label': 'Semester 2',
      'avatar_id': 'book',
      'photo_path': null,
      'school': 'SMK Contoh',
      'stpm_year': 2027,
    });
    final loaded = (await fixture.repository.loadProgress())!;
    expect(
      loaded.profileDetails.hasSameValues(
        const UserProfileDetails(
          displayName: 'Aina Najwa',
          semesterLabel: 'Semester 2',
          avatarId: 'book',
          school: 'SMK Contoh',
          stpmYear: 2027,
        ),
      ),
      isTrue,
    );
    expect(loaded.totalXp, 1800);
    expect(loaded.completedQuizzes, 8);
    expect(jsonEncode(fixture.progress), previousLearning);
  });

  test(
    'photo path persists, reloads and clears without changing learning data',
    () async {
      const path = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.jpg';
      final before = jsonEncode(fixture.progress);
      await fixture.repository.updateProfile(
        userId: 'user-1',
        details: const UserProfileDetails(
          displayName: 'Aina',
          semesterLabel: 'Semester 2',
          photoPath: path,
        ),
      );
      expect((await fixture.repository.loadProgress())!.photoPath, path);
      expect(fixture.writes.last.body['photo_path'], path);
      await fixture.repository.updateProfile(
        userId: 'user-1',
        details: const UserProfileDetails(
          displayName: 'Aina',
          semesterLabel: 'Semester 1',
          avatarId: 'book',
        ),
      );
      expect((await fixture.repository.loadProgress())!.photoPath, isNull);
      expect(fixture.writes.last.body['photo_path'], isNull);
      expect(jsonEncode(fixture.progress), before);
    },
  );

  test('clearing optional fields explicitly sends nulls', () async {
    fixture.profile.addAll({'school': 'SMK Lama', 'stpm_year': 2026});
    await fixture.repository.updateProfile(
      userId: 'user-1',
      details: const UserProfileDetails(
        displayName: 'Aina',
        semesterLabel: 'Semester 3',
        school: '  ',
      ),
    );
    expect(fixture.writes.single.body['school'], isNull);
    expect(fixture.writes.single.body['stpm_year'], isNull);
    final loaded = (await fixture.repository.loadProgress())!;
    expect(loaded.school, isNull);
    expect(loaded.stpmYear, isNull);
  });

  test(
    'server rejects save without reporting success or changing stored data',
    () async {
      fixture.rejectWrite = true;
      await expectLater(
        fixture.repository.updateProfile(
          userId: 'user-1',
          details: const UserProfileDetails(
            displayName: 'Baharu',
            semesterLabel: 'Semester 2',
          ),
        ),
        throwsA(isA<UserProgressFailure>()),
      );
      expect(fixture.profile['display_name'], 'Aina');
    },
  );

  test(
    'another authenticated account cannot save the previous profile',
    () async {
      await fixture.signIn('user-2');
      await expectLater(
        fixture.repository.updateProfile(
          userId: 'user-1',
          details: const UserProfileDetails(
            displayName: 'Baharu',
            semesterLabel: 'Semester 2',
          ),
        ),
        throwsA(isA<UserProgressFailure>()),
      );
      expect(fixture.writes, isEmpty);
    },
  );
}
