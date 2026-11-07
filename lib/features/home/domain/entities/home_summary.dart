import '../../../progress/domain/entities/user_profile_details.dart';

/// Represents the summarized learning
/// information displayed on the student's
/// home dashboard.
class HomeSummary {
  const HomeSummary({
    required this.displayName,
    required this.semesterLabel,
    required this.completedQuizzes,
    required this.averageScore,
    required this.totalXp,
    required this.weeklyRank,
    required this.currentTopic,
    required this.currentTopicProgress,
    required this.completedTopics,
    required this.totalTopics,
    this.avatarId = 'initials',
    this.photoPath,
  }) : assert(
         currentTopicProgress >= 0 && currentTopicProgress <= 1,
         'Progress must be between 0 and 1.',
       );

  final String displayName;
  final String avatarId;
  final String? photoPath;

  final String semesterLabel;

  final int completedQuizzes;

  final double averageScore;

  final int totalXp;

  /// Null bermaksud pengguna tidak
  /// menyertai leaderboard.
  final int? weeklyRank;

  final String currentTopic;

  final double currentTopicProgress;

  final int completedTopics;

  final int totalTopics;

  HomeSummary withProfile(UserProfileDetails profile) => HomeSummary(
    displayName: profile.displayName,
    avatarId: profile.avatarId,
    photoPath: profile.photoPath,
    semesterLabel: profile.semesterLabel,
    completedQuizzes: completedQuizzes,
    averageScore: averageScore,
    totalXp: totalXp,
    weeklyRank: weeklyRank,
    currentTopic: currentTopic,
    currentTopicProgress: currentTopicProgress,
    completedTopics: completedTopics,
    totalTopics: totalTopics,
  );

  HomeSummary withWeeklyRank(int? rank) => HomeSummary(
    displayName: displayName,
    avatarId: avatarId,
    photoPath: photoPath,
    semesterLabel: semesterLabel,
    completedQuizzes: completedQuizzes,
    averageScore: averageScore,
    totalXp: totalXp,
    weeklyRank: rank,
    currentTopic: currentTopic,
    currentTopicProgress: currentTopicProgress,
    completedTopics: completedTopics,
    totalTopics: totalTopics,
  );
}
