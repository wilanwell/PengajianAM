import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_profile_details.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/repositories/user_progress_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/presentation/controllers/user_progress_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_mode.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_question.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_result.dart';

class _FakeUserProgressRepository implements UserProgressRepository {
  _FakeUserProgressRepository({required this.progress});

  UserProgress progress;
  int loadCallCount = 0;
  int saveCallCount = 0;
  int clearCallCount = 0;
  int profileSaveCount = 0;
  Object? updateError;
  Future<void>? waitBeforeUpdate;
  Future<UserProgress?>? pendingLoad;

  @override
  Future<UserProgress?> loadProgress() async {
    loadCallCount++;
    if (pendingLoad != null) return pendingLoad!;
    return progress;
  }

  @override
  Future<void> saveProgress(UserProgress progress) async {
    this.progress = progress;
    saveCallCount++;
  }

  @override
  Future<void> updateProfile({
    required String userId,
    required UserProfileDetails details,
  }) async {
    profileSaveCount++;
    await waitBeforeUpdate;
    if (updateError != null) throw updateError!;
    progress = progress.withProfileDetails(details);
  }

  @override
  Future<void> clearProgress() async {
    clearCallCount++;

    progress = progress.copyWith(
      displayName: 'Pelajar Ujian',
      totalXp: 0,
      weeklyXp: 0,
      monthlyXp: 0,
      completedQuizzes: 0,
      totalCorrectAnswers: 0,
      totalQuizQuestions: 0,
      highestScore: 0,
      completedTopics: 0,
      currentStreakDays: 0,
      bestStreakDays: 0,
      weeklyAnsweredQuestions: List<int>.unmodifiable([0, 0, 0, 0, 0, 0, 0]),
    );
  }
}

UserProgress _createProgress({int totalXp = 1820, int completedQuizzes = 8}) {
  return UserProgress(
    userId: 'user-1',
    displayName: 'PelajarPA',
    email: 'student@example.com',
    semesterLabel: 'Semester 1',
    joinedAt: DateTime(2026, 1, 10),
    totalXp: totalXp,
    weeklyXp: totalXp,
    monthlyXp: 6540,
    completedQuizzes: completedQuizzes,
    totalCorrectAnswers: 122,
    totalQuizQuestions: 160,
    highestScore: 82,
    completedTopics: 3,
    totalTopics: 7,
    currentStreakDays: 4,
    bestStreakDays: 9,
    weeklyAnsweredQuestions: List<int>.unmodifiable([
      12,
      18,
      8,
      24,
      20,
      30,
      16,
    ]),
  );
}

QuizResult _createResult() {
  final question = QuizQuestion(
    id: 'q1',
    topicId: 'topic-s1-02',
    questionText: 'Apakah maksud negara berdaulat?',
    options: const ['Bebas mentadbir', 'Dikawal kuasa luar'],
    correctOptionIndex: 0,
    explanation: 'Negara berdaulat bebas mentadbir.',
  );

  return QuizResult(
    topicId: 'topic-s1-02',
    topicCode: 'S1-02',
    topicTitle: 'Negara Berdaulat',
    mode: QuizMode.practice,
    questions: [question],
    selectedAnswers: const {'q1': 0},
    correctAnswers: 1,
    answeredQuestions: 1,
    earnedXp: 80,
    elapsedTime: const Duration(seconds: 30),
    autoSubmitted: false,
  );
}

void main() {
  test(
    'invalidation reloads the new account and ignores an old profile response',
    () async {
      final oldResponse = Completer<UserProgress?>();
      final previous = _createProgress();
      final repository = _FakeUserProgressRepository(progress: previous)
        ..pendingLoad = oldResponse.future;
      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final loading = container
          .read(userProgressControllerProvider.notifier)
          .initialize();
      container.invalidate(userProgressControllerProvider);
      repository.pendingLoad = null;
      repository.progress = previous.copyWith(
        userId: 'user-2',
        displayName: 'Siti',
      );
      await container
          .read(userProgressControllerProvider.notifier)
          .initialize();
      expect(repository.loadCallCount, 2);
      oldResponse.complete(previous);
      await loading;
      expect(container.read(userProgressControllerProvider).userId, 'user-2');
      expect(
        container.read(userProgressControllerProvider).displayName,
        'Siti',
      );
    },
  );

  test('a late refresh cannot overwrite a newer progress result', () async {
    final oldResponse = Completer<UserProgress?>();
    final repository = _FakeUserProgressRepository(progress: _createProgress())
      ..pendingLoad = oldResponse.future;
    final container = ProviderContainer(
      overrides: [userProgressRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(userProgressControllerProvider.notifier);
    final oldLoad = controller.initialize();
    repository.pendingLoad = null;
    repository.progress = _createProgress(totalXp: 2400);
    await controller.initialize(forceRefresh: true);
    oldResponse.complete(_createProgress());
    await oldLoad;
    expect(container.read(userProgressControllerProvider).totalXp, 2400);
  });

  test(
    'a superseded load waits for the newer one instead of leaving the profile empty',
    () async {
      final oldResponse = Completer<UserProgress?>();
      final newResponse = Completer<UserProgress?>();
      final repository = _FakeUserProgressRepository(
        progress: _createProgress(),
      )..pendingLoad = oldResponse.future;
      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(
        userProgressControllerProvider.notifier,
      );
      final oldLoad = controller.initialize();
      repository.pendingLoad = newResponse.future;
      final newLoad = controller.initialize(forceRefresh: true);

      // The old request answers first, while the newer one is still pending.
      var oldDone = false;
      unawaited(oldLoad.then((_) => oldDone = true));
      oldResponse.complete(_createProgress());
      await Future<void>.delayed(Duration.zero);
      expect(oldDone, isFalse);

      newResponse.complete(_createProgress(totalXp: 2400));
      await oldLoad;
      // Before the fix the old caller returned here with an empty profile
      // (userId ''), which Home reported as "Dashboard tidak dapat dikemas
      // kini".
      expect(container.read(userProgressControllerProvider).userId, 'user-1');
      expect(container.read(userProgressControllerProvider).totalXp, 2400);
      await newLoad;
    },
  );

  test('a superseded load reports the newer load failure', () async {
    final oldResponse = Completer<UserProgress?>();
    final newResponse = Completer<UserProgress?>();
    final repository = _FakeUserProgressRepository(progress: _createProgress())
      ..pendingLoad = oldResponse.future;
    final container = ProviderContainer(
      overrides: [userProgressRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(userProgressControllerProvider.notifier);
    final oldLoad = controller.initialize();
    repository.pendingLoad = newResponse.future;
    final newLoad = controller.initialize(forceRefresh: true);
    oldResponse.complete(_createProgress());
    newResponse.completeError(StateError('offline'));
    await expectLater(oldLoad, throwsStateError);
    await expectLater(newLoad, throwsStateError);
    expect(container.read(userProgressControllerProvider).userId, isEmpty);
  });

  test(
    'profile save and semester round trip retain every learning statistic',
    () async {
      final original = _createProgress();
      final repository = _FakeUserProgressRepository(progress: original);
      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(
        userProgressControllerProvider.notifier,
      );
      const details = UserProfileDetails(
        displayName: '  Aina   Najwa  ',
        semesterLabel: 'Semester 2',
        avatarId: 'book',
        photoPath: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.jpg',
        school: '  SMK Contoh  ',
        stpmYear: 2027,
      );
      expect(
        await controller.updateProfile(
          details,
          expectedUserId: original.userId,
        ),
        isNull,
      );
      await controller.refresh();
      final saved = container.read(userProgressControllerProvider);
      expect(saved.displayName, 'Aina Najwa');
      expect(saved.avatarId, 'book');
      expect(saved.photoPath, 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.jpg');
      expect(saved.school, 'SMK Contoh');
      expect(saved.stpmYear, 2027);
      expect(saved.semesterLabel, 'Semester 2');
      expect(
        saved
            .copyWith(
              displayName: original.displayName,
              semesterLabel: original.semesterLabel,
              avatarId: original.avatarId,
              clearPhotoPath: true,
              clearSchool: true,
              clearStpmYear: true,
            )
            .toJson(),
        original.toJson(),
      );

      expect(
        await controller.updateProfile(
          original.profileDetails,
          expectedUserId: original.userId,
        ),
        isNull,
      );
      await controller.refresh();
      expect(
        container.read(userProgressControllerProvider).toJson(),
        original.toJson(),
      );
      expect(repository.clearCallCount, 0);
      expect(repository.saveCallCount, 0);
    },
  );

  test('failed profile save leaves previous values and allows retry', () async {
    final original = _createProgress();
    final repository = _FakeUserProgressRepository(progress: original)
      ..updateError = StateError('Offline');
    final container = ProviderContainer(
      overrides: [userProgressRepositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);
    final controller = container.read(userProgressControllerProvider.notifier);
    const details = UserProfileDetails(
      displayName: 'Aina',
      semesterLabel: 'Semester 3',
    );
    expect(
      await controller.updateProfile(details, expectedUserId: original.userId),
      contains('Offline'),
    );
    expect(
      container.read(userProgressControllerProvider).toJson(),
      original.toJson(),
    );
    repository.updateError = null;
    expect(
      await controller.updateProfile(details, expectedUserId: original.userId),
      isNull,
    );
    expect(repository.progress.semesterLabel, 'Semester 3');
  });

  test(
    'profile save preserves quiz results refreshed during the request',
    () async {
      final completion = Completer<void>();
      final original = _createProgress();
      final repository = _FakeUserProgressRepository(progress: original)
        ..waitBeforeUpdate = completion.future;
      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(
        userProgressControllerProvider.notifier,
      );
      await controller.initialize();
      final pending = controller.updateProfile(
        const UserProfileDetails(
          displayName: 'Aina',
          semesterLabel: 'Semester 2',
        ),
        expectedUserId: original.userId,
      );
      await Future<void>.delayed(Duration.zero);
      repository.progress = repository.progress.copyWith(
        totalXp: 3000,
        completedQuizzes: 12,
      );
      await controller.refresh();
      completion.complete();
      expect(await pending, isNull);
      final saved = container.read(userProgressControllerProvider);
      expect(saved.totalXp, 3000);
      expect(saved.completedQuizzes, 12);
      expect(saved.semesterLabel, 'Semester 2');
    },
  );

  test(
    'session reset during profile save cannot restore the old account',
    () async {
      final completion = Completer<void>();
      final repository = _FakeUserProgressRepository(
        progress: _createProgress(),
      )..waitBeforeUpdate = completion.future;
      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(
        userProgressControllerProvider.notifier,
      );
      await controller.initialize();
      final pending = controller.updateProfile(
        const UserProfileDetails(
          displayName: 'Aina',
          semesterLabel: 'Semester 2',
        ),
        expectedUserId: 'user-1',
      );
      await Future<void>.delayed(Duration.zero);
      controller.resetState();
      completion.complete();
      expect(await pending, contains('Sesi pengguna telah berubah'));
      expect(container.read(userProgressControllerProvider).userId, isEmpty);
    },
  );

  test(
    'invalid profile and mismatched account never reach the repository',
    () async {
      final repository = _FakeUserProgressRepository(
        progress: _createProgress(),
      );
      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(
        userProgressControllerProvider.notifier,
      );
      for (final details in const [
        UserProfileDetails(displayName: ' ', semesterLabel: 'Semester 1'),
        UserProfileDetails(displayName: 'Aina', semesterLabel: 'Semester 4'),
        UserProfileDetails(
          displayName: 'Aina',
          semesterLabel: 'Semester 1',
          avatarId: 'unknown',
        ),
        UserProfileDetails(
          displayName: 'Aina',
          semesterLabel: 'Semester 1',
          stpmYear: 1999,
        ),
      ]) {
        expect(
          await controller.updateProfile(details, expectedUserId: 'user-1'),
          isNotNull,
        );
      }
      expect(
        await controller.updateProfile(
          repository.progress.profileDetails,
          expectedUserId: 'another-user',
        ),
        isNotNull,
      );
      expect(repository.profileSaveCount, 0);
    },
  );

  test('old cached progress loads with default profile fields', () {
    final json = _createProgress().toJson()
      ..remove('avatarId')
      ..remove('school')
      ..remove('stpmYear');
    final restored = UserProgress.fromJson(json);
    expect(restored.avatarId, 'initials');
    expect(restored.school, isNull);
    expect(restored.stpmYear, isNull);
    final edited = restored.withProfileDetails(
      const UserProfileDetails(
        displayName: 'Aina',
        semesterLabel: 'Semester 2',
        avatarId: 'graduation',
        school: 'SMK Contoh',
        stpmYear: 2027,
      ),
    );
    expect(UserProgress.fromJson(edited.toJson()).toJson(), edited.toJson());
  });

  test('memuatkan progress daripada repository', () async {
    final repository = _FakeUserProgressRepository(progress: _createProgress());

    final container = ProviderContainer(
      overrides: [userProgressRepositoryProvider.overrideWithValue(repository)],
    );

    addTearDown(container.dispose);

    final controller = container.read(userProgressControllerProvider.notifier);

    await controller.initialize();

    final state = container.read(userProgressControllerProvider);

    expect(state.userId, 'user-1');

    expect(state.totalXp, 1820);

    expect(state.completedQuizzes, 8);

    expect(repository.loadCallCount, 1);
  });

  test('mengemas kini nama paparan', () async {
    final repository = _FakeUserProgressRepository(progress: _createProgress());

    final container = ProviderContainer(
      overrides: [userProgressRepositoryProvider.overrideWithValue(repository)],
    );

    addTearDown(container.dispose);

    final controller = container.read(userProgressControllerProvider.notifier);

    await controller.initialize();

    final errorMessage = await controller.updateDisplayName('Welljoel Walter');

    expect(errorMessage, isNull);

    expect(
      container.read(userProgressControllerProvider).displayName,
      'Welljoel Walter',
    );

    expect(repository.progress.displayName, 'Welljoel Walter');

    expect(repository.saveCallCount, 1);
  });

  test('server result mengambil semula nilai server tanpa double XP', () async {
    final repository = _FakeUserProgressRepository(progress: _createProgress());

    final container = ProviderContainer(
      overrides: [userProgressRepositoryProvider.overrideWithValue(repository)],
    );

    addTearDown(container.dispose);

    final controller = container.read(userProgressControllerProvider.notifier);

    await controller.initialize();

    repository.progress = repository.progress.copyWith(
      totalXp: 1900,
      weeklyXp: 1900,
      completedQuizzes: 9,
    );

    await controller.recordServerQuizResult(
      result: _createResult(),
      earnedXp: 80,
    );

    final state = container.read(userProgressControllerProvider);

    expect(state.totalXp, 1900);

    expect(state.completedQuizzes, 9);

    expect(repository.loadCallCount, 2);
  });

  test('reset progress melalui repository server', () async {
    final repository = _FakeUserProgressRepository(progress: _createProgress());

    final container = ProviderContainer(
      overrides: [userProgressRepositoryProvider.overrideWithValue(repository)],
    );

    addTearDown(container.dispose);

    final controller = container.read(userProgressControllerProvider.notifier);

    await controller.initialize();

    await controller.clearLocalProgress();

    final state = container.read(userProgressControllerProvider);

    expect(repository.clearCallCount, 1);

    expect(state.totalXp, 0);

    expect(state.completedQuizzes, 0);
  });
}
