abstract final class RouteNames {
  static const String splash = 'splash';
  static const String login = 'login';
  static const String authCallback = 'auth-callback';
  static const String forgotPassword = 'forgot-password';
  static const String resetPassword = 'reset-password';
  static const String deleteAccount = 'delete-account';
  static const String register = 'register';

  static const String termsOfUse = 'terms-of-use';
  static const String privacyPolicy = 'privacy-policy';

  static const String home = 'home';
  static const String topics = 'topics';
  static String essayPractice(int semester) => 'essay-practice-s$semester';
  static const String quiz = 'quiz';
  static const String quizInstruction = 'quiz-instruction';
  static const String quizQuestion = 'quiz-question';
  static const String quizResult = 'quiz-result';
  static const String quizReview = 'quiz-review';
  static const String quizHistory = 'quiz-history';
  static const String topicAnalytics = 'topic-analytics';
  static const String mistakeBook = 'mistake-book';
  static const String personalPractice = 'personal-practice';
  static const String personalPracticeSession = 'personal-practice-session';
  static const String mistakeBookTopic = 'mistake-book-topic';
  static const String mistakeReviewSession = 'mistake-review-session';
  static const String settings = 'settings';
  static const String leaderboard = 'leaderboard';
  static const String profile = 'profile';
  static const String editProfile = 'edit-profile';

  const RouteNames._();
}

abstract final class RoutePaths {
  static const String splash = '/';
  static const String login = '/login';
  static const String authCallback = '/auth/callback';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String deleteAccount = '/delete-account';
  static const String register = '/register';

  static const String termsOfUse = '/terms-of-use';
  static const String privacyPolicy = '/privacy-policy';

  static const String home = '/home';
  static const String topics = '/topics';
  static String essayPractice(int semester) =>
      '/topics/semester-$semester/bahagian-c';
  static const String quiz = '/quiz';
  static const String quizInstruction = '/quiz/instruction';
  static const String quizQuestion = '/quiz/session';
  static const String quizResult = '/quiz/result';
  static const String quizReview = '/quiz/review';
  static const String quizHistory = '/quiz/history';
  static const String topicAnalytics = '/analytics/topics';
  static const String mistakeBook = '/mistake-book';
  static const String personalPractice = '/practice/personal';
  static const String personalPracticeSession = '/practice/personal/:sessionId';
  static const String mistakeBookTopic = '/mistake-book/:topicId';
  static const String mistakeReviewSession =
      '/mistake-book/:topicId/review-session';
  static const String settings = '/settings';
  static const String leaderboard = '/leaderboard';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';

  const RoutePaths._();
}
