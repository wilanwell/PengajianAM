import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/controllers/profile_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/controllers/profile_state.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_profile_details.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/repositories/user_progress_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/presentation/controllers/user_progress_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/entities/study_topic.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/repositories/topics_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_controller.dart';

class _FakeUserProgressRepository implements UserProgressRepository {
  UserProgress progress = UserProgress(
    userId: 'user-1',
    displayName: 'PelajarPA',
    email: 'student@example.com',
    semesterLabel: 'Semester 3',
    joinedAt: DateTime(2026, 1, 10),
    totalXp: 1820,
    weeklyXp: 1820,
    monthlyXp: 6540,
    completedQuizzes: 8,
    totalCorrectAnswers: 122,
    totalQuizQuestions: 160,
    highestScore: 82,
    completedTopics: 99,
    totalTopics: 99,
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

  @override
  Future<UserProgress?> loadProgress() async {
    return progress;
  }

  @override
  Future<void> saveProgress(UserProgress progress) async {
    this.progress = progress;
  }

  @override
  Future<void> updateProfile({
    required String userId,
    required UserProfileDetails details,
  }) async {
    progress = progress.withProfileDetails(details);
  }

  @override
  Future<void> clearProgress() async {}
}

class _FakeTopicsRepository implements TopicsRepository {
  const _FakeTopicsRepository();

  @override
  Future<List<StudyTopic>> fetchTopics() async {
    return const [
      StudyTopic(
        id: 's1-01',
        code: 'S1-01',
        semester: 1,
        title: 'Topik Semester 1',
        description: 'Topik daripada semester lain.',
        questionCount: 20,
        completedQuestionCount: 20,
      ),
      StudyTopic(
        id: 's3-01',
        code: 'S3-01',
        semester: 3,
        title: 'Ekonomi Malaysia',
        description: 'Topik Semester 3.',
        questionCount: 20,
        completedQuestionCount: 20,
      ),
      StudyTopic(
        id: 's3-02',
        code: 'S3-02',
        semester: 3,
        title: 'Hubungan Antarabangsa',
        description: 'Topik Semester 3.',
        questionCount: 20,
        completedQuestionCount: 5,
      ),
    ];
  }
}

void main() {
  test(
    'changing semester and switching back retains completed topics',
    () async {
      final repository = _FakeUserProgressRepository();
      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(repository),
          topicsRepositoryProvider.overrideWithValue(
            const _FakeTopicsRepository(),
          ),
        ],
      );
      addTearDown(container.dispose);
      final profile = container.read(profileControllerProvider.notifier);
      final progress = container.read(userProgressControllerProvider.notifier);
      await profile.loadProfile();
      final before = container.read(profileControllerProvider).profile!;
      expect(before.totalTopics, 3);
      expect(before.completedTopics, 2);
      expect(
        await progress.updateProfile(
          const UserProfileDetails(
            displayName: 'Aina',
            semesterLabel: 'Semester 1',
            avatarId: 'book',
            school: 'SMK Contoh',
            stpmYear: 2027,
          ),
          expectedUserId: 'user-1',
        ),
        isNull,
      );
      await profile.refreshProfile();
      final first = container.read(profileControllerProvider).profile!;
      expect(first.totalTopics, 3);
      expect(first.completedTopics, 2);
      expect(first.avatarId, 'book');
      expect(first.school, 'SMK Contoh');
      expect(first.stpmYear, 2027);
      expect(
        await progress.updateProfile(
          const UserProfileDetails(
            displayName: 'Aina',
            semesterLabel: 'Semester 3',
          ),
          expectedUserId: 'user-1',
        ),
        isNull,
      );
      await profile.refreshProfile();
      final after = container.read(profileControllerProvider).profile!;
      expect(after.completedTopics, before.completedTopics);
      expect(after.totalTopics, before.totalTopics);
      expect(after.totalXp, before.totalXp);
      expect(after.completedQuizzes, before.completedQuizzes);
      expect(after.currentStreakDays, before.currentStreakDays);
      expect(after.weeklyAnsweredQuestions, before.weeklyAnsweredQuestions);
    },
  );

  test(
    'profil menggunakan semua topik tanpa mengikut semester profil',
    () async {
      final progressRepository = _FakeUserProgressRepository();

      final container = ProviderContainer(
        overrides: [
          userProgressRepositoryProvider.overrideWithValue(progressRepository),
          topicsRepositoryProvider.overrideWithValue(
            const _FakeTopicsRepository(),
          ),
        ],
      );

      addTearDown(container.dispose);

      final controller = container.read(profileControllerProvider.notifier);

      await controller.loadProfile();

      var state = container.read(profileControllerProvider);

      expect(state.status, ProfileStatus.success);

      expect(state.profile, isNotNull);

      expect(state.profile!.semesterLabel, 'Semester 3');

      expect(state.profile!.completedTopics, 2);

      expect(state.profile!.totalTopics, 3);

      expect(state.profile!.topicProgressPercentage, 67);

      final topicMaster = state.profile!.achievements.firstWhere(
        (achievement) => achievement.id == 'achievement-topic-master',
      );

      expect(
        topicMaster.description,
        'Selesaikan semua topik pembelajaran yang tersedia.',
      );

      expect(topicMaster.progress, 2);

      expect(topicMaster.target, 3);

      final invalidNameError = await controller.updateDisplayName('A');

      expect(invalidNameError, isNotNull);

      final validNameError = await controller.updateDisplayName(
        'Welljoel Walter',
      );

      expect(validNameError, isNull);

      state = container.read(profileControllerProvider);

      expect(state.profile!.displayName, 'Welljoel Walter');

      expect(state.profile!.initials, 'WW');

      expect(progressRepository.progress.displayName, 'Welljoel Walter');

      expect(state.profile!.completedTopics, 2);

      expect(state.profile!.totalTopics, 3);
    },
  );
}
