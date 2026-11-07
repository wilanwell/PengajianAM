import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_reporter.dart';
import '../../../progress/domain/entities/user_progress.dart';
import '../../../progress/presentation/controllers/user_progress_controller.dart';
import '../../../topics/domain/entities/study_topic.dart';
import '../../../topics/presentation/controllers/topics_controller.dart';
import '../../../topics/presentation/controllers/topics_state.dart';
import '../../domain/entities/profile_achievement.dart';
import '../../domain/entities/student_profile.dart';
import 'profile_state.dart';

final profileControllerProvider =
    NotifierProvider<ProfileController, ProfileState>(ProfileController.new);

class ProfileController extends Notifier<ProfileState> {
  @override
  ProfileState build() {
    return const ProfileState();
  }

  Future<void> loadProfile({bool forceRefresh = false}) async {
    if (!forceRefresh &&
        (state.status == ProfileStatus.loading ||
            state.status == ProfileStatus.success)) {
      return;
    }

    state = state.copyWith(
      status: ProfileStatus.loading,
      clearErrorMessage: true,
    );

    try {
      final progressFuture = ref
          .read(userProgressControllerProvider.notifier)
          .initialize(forceRefresh: forceRefresh);

      final topicsFuture = ref
          .read(topicsControllerProvider.notifier)
          .loadTopics(forceRefresh: forceRefresh);

      await Future.wait<void>([progressFuture, topicsFuture]);

      final progress = ref.read(userProgressControllerProvider);

      final topicsState = ref.read(topicsControllerProvider);

      if (topicsState.status != TopicsStatus.success) {
        state = ProfileState(
          status: ProfileStatus.failure,
          errorMessage:
              topicsState.errorMessage ??
              'Progress topik tidak dapat '
                  'dimuatkan.',
        );

        return;
      }

      state = ProfileState(
        status: ProfileStatus.success,
        profile: _buildStudentProfile(progress, topicsState.topics),
      );
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      state = const ProfileState(
        status: ProfileStatus.failure,
        errorMessage:
            'Profil tidak dapat dimuatkan. '
            'Sila cuba semula.',
      );
    }
  }

  Future<String?> updateDisplayName(String value) async {
    final errorMessage = await ref
        .read(userProgressControllerProvider.notifier)
        .updateDisplayName(value);

    if (errorMessage != null) {
      return errorMessage;
    }

    final progress = ref.read(userProgressControllerProvider);

    final topicsState = ref.read(topicsControllerProvider);

    if (topicsState.status != TopicsStatus.success) {
      return 'Progress topik tidak tersedia.';
    }

    state = ProfileState(
      status: ProfileStatus.success,
      profile: _buildStudentProfile(progress, topicsState.topics),
    );

    return null;
  }

  Future<void> refreshProfile() {
    return loadProfile(forceRefresh: true);
  }

  void reset() {
    state = const ProfileState();
  }

  StudentProfile _buildStudentProfile(
    UserProgress progress,
    List<StudyTopic> topics,
  ) {
    final completedTopics = topics.where((topic) => topic.isCompleted).length;

    final totalTopics = topics.length;

    return StudentProfile(
      userId: progress.userId,
      displayName: progress.displayName,
      email: progress.email,
      semesterLabel: progress.semesterLabel,
      avatarId: progress.avatarId,
      photoPath: progress.photoPath,
      school: progress.school,
      stpmYear: progress.stpmYear,
      joinedAt: progress.joinedAt,
      totalXp: progress.totalXp,
      completedQuizzes: progress.completedQuizzes,
      averageScore: progress.averageScore,
      completedTopics: completedTopics,
      totalTopics: totalTopics,
      currentStreakDays: progress.currentStreakDays,
      bestStreakDays: progress.bestStreakDays,
      weeklyAnsweredQuestions: List<int>.unmodifiable(
        progress.weeklyAnsweredQuestions,
      ),
      achievements: _buildAchievements(
        progress: progress,
        completedTopics: completedTopics,
        totalTopics: totalTopics,
      ),
    );
  }

  List<ProfileAchievement> _buildAchievements({
    required UserProgress progress,
    required int completedTopics,
    required int totalTopics,
  }) {
    return List<ProfileAchievement>.unmodifiable([
      ProfileAchievement(
        id: 'achievement-first-quiz',
        type: AchievementType.firstQuiz,
        title: 'Langkah Pertama',
        description:
            'Selesaikan kuiz pertama '
            'dalam aplikasi.',
        progress: math.min(progress.completedQuizzes, 1),
        target: 1,
      ),
      ProfileAchievement(
        id: 'achievement-high-score',
        type: AchievementType.highScore,
        title: 'Skor Cemerlang',
        description:
            'Dapatkan sekurang-kurangnya '
            '90% dalam satu kuiz.',
        progress: math.min(progress.highestScore.round(), 90),
        target: 90,
      ),
      ProfileAchievement(
        id: 'achievement-streak',
        type: AchievementType.sevenDayStreak,
        title: 'Konsisten 7 Hari',
        description:
            'Belajar selama tujuh hari '
            'berturut-turut.',
        progress: math.min(progress.currentStreakDays, 7),
        target: 7,
      ),
      if (totalTopics > 0)
        ProfileAchievement(
          id: 'achievement-topic-master',
          type: AchievementType.topicMaster,
          title: 'Penguasa Topik',
          description: 'Selesaikan semua topik pembelajaran yang tersedia.',
          progress: completedTopics,
          target: totalTopics,
        ),
    ]);
  }
}
