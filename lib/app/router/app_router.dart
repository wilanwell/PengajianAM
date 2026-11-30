import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/errors/error_reporter.dart';
import '../../features/analytics/presentation/pages/topic_analytics_page.dart';
import '../../features/authentication/presentation/controllers/auth_session_controller.dart';
import '../../features/authentication/presentation/pages/auth_callback_page.dart';
import '../../features/authentication/presentation/pages/delete_account_page.dart';
import '../../features/authentication/presentation/pages/forgot_password_page.dart';
import '../../features/authentication/presentation/pages/login_page.dart';
import '../../features/authentication/presentation/pages/register_page.dart';
import '../../features/authentication/presentation/pages/reset_password_page.dart';
import '../../features/authentication/presentation/pages/splash_page.dart';
import '../../features/essay_preview/essay_bank_repository.dart';
import '../../features/essay_preview/essay_preview_page.dart';
import '../../features/guest/presentation/guest_account_page.dart';
import '../../features/guest/presentation/guest_providers.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/leaderboard/presentation/pages/leaderboard_page.dart';
import '../../features/legal/presentation/pages/privacy_policy_page.dart';
import '../../features/legal/presentation/pages/terms_of_use_page.dart';
import '../../features/mistake_book/presentation/pages/mistake_book_page.dart';
import '../../features/mistake_book/presentation/pages/mistake_book_topic_page.dart';
import '../../features/mistake_book/presentation/pages/mistake_review_launch_page.dart';
import '../../features/navigation/presentation/pages/main_navigation_page.dart';
import '../../features/personal_practice/presentation/personal_practice_page.dart';
import '../../features/personal_practice/presentation/personal_practice_providers.dart';
import '../../features/personal_practice/presentation/personal_practice_session_page.dart';
import '../../features/profile/presentation/pages/edit_profile_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../features/quiz/domain/entities/quiz_mode.dart';
import '../../features/quiz/domain/entities/quiz_result.dart';
import '../../features/quiz/domain/entities/quiz_session_source.dart';
import '../../features/quiz/presentation/pages/quiz_history_page.dart';
import '../../features/quiz/presentation/pages/quiz_hub_page.dart';
import '../../features/quiz/presentation/pages/quiz_instruction_page.dart';
import '../../features/quiz/presentation/pages/quiz_question_page.dart';
import '../../features/quiz/presentation/pages/quiz_result_page.dart';
import '../../features/quiz/presentation/pages/quiz_review_page.dart';
import '../../features/settings/presentation/pages/settings_page.dart';
import '../../features/topics/presentation/pages/topics_page.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'auth_redirect.dart';
import 'route_names.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    initialLocation: RoutePaths.splash,
    debugLogDiagnostics: kDebugMode,
    redirect: (context, state) {
      bool hasSession;
      try {
        hasSession =
            ref
                .read(authSessionRepositoryProvider)
                .currentSession
                ?.hasValidUser ??
            false;
      } catch (error, stackTrace) {
        // Auth not initialised yet: let the splash page resolve the session.
        reportError(error, stackTrace);
        hasSession = false;
      }
      return authRedirect(
        location: state.matchedLocation,
        hasSession: hasSession,
        isGuest: ref.read(guestModeProvider),
      );
    },
    routes: [
      for (final semester in [1, 2, 3])
        GoRoute(
          path: RoutePaths.essayPractice(semester),
          name: RouteNames.essayPractice(semester),
          builder: (_, _) => Consumer(
            builder: (context, ref, _) => ref
                .watch(personalPracticeOwnerProvider)
                .when(
                  data: (owner) => ref
                      .watch(essayBankProvider(semester))
                      .when(
                        data: (essays) => EssayPracticePage(
                          key: ValueKey((owner, semester)),
                          owner: owner,
                          semester: semester,
                          essays: essays,
                        ),
                        loading: () => const Scaffold(
                          body: Center(child: CircularProgressIndicator()),
                        ),
                        // load() always falls back to the bundled essays.
                        error: (_, _) => EssayPracticePage(
                          key: ValueKey((owner, semester)),
                          owner: owner,
                          semester: semester,
                        ),
                      ),
                  loading: () => const Scaffold(
                    body: Center(child: CircularProgressIndicator()),
                  ),
                  error: (_, _) => Scaffold(
                    appBar: AppBar(title: const Text('Bahagian C')),
                    body: Center(
                      child: TextButton(
                        onPressed: () =>
                            ref.invalidate(personalPracticeOwnerProvider),
                        child: const Text(
                          'Sesi latihan gagal dimuatkan. Cuba lagi',
                        ),
                      ),
                    ),
                  ),
                ),
          ),
        ),
      GoRoute(
        path: RoutePaths.authCallback,
        name: RouteNames.authCallback,
        builder: (context, state) => const AuthCallbackPage(),
      ),
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        builder: (context, state) {
          return const SplashPage();
        },
      ),
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        builder: (context, state) {
          return LoginPage(
            notice: state.extra is String ? state.extra as String : null,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.forgotPassword,
        name: RouteNames.forgotPassword,
        builder: (context, state) {
          return ForgotPasswordPage(
            initialEmail: state.uri.queryParameters['email'] ?? '',
          );
        },
      ),
      GoRoute(
        path: RoutePaths.resetPassword,
        name: RouteNames.resetPassword,
        builder: (context, state) {
          return const ResetPasswordPage();
        },
      ),
      GoRoute(
        path: RoutePaths.deleteAccount,
        name: RouteNames.deleteAccount,
        builder: (context, state) {
          return const DeleteAccountPage();
        },
      ),
      GoRoute(
        path: RoutePaths.register,
        name: RouteNames.register,
        builder: (context, state) {
          return const RegisterPage();
        },
      ),
      GoRoute(
        path: RoutePaths.termsOfUse,
        name: RouteNames.termsOfUse,
        builder: (context, state) {
          return const TermsOfUsePage();
        },
      ),
      GoRoute(
        path: RoutePaths.privacyPolicy,
        name: RouteNames.privacyPolicy,
        builder: (context, state) {
          return const PrivacyPolicyPage();
        },
      ),
      GoRoute(
        path: RoutePaths.quizInstruction,
        name: RouteNames.quizInstruction,
        builder: (context, state) {
          final parameters = state.uri.queryParameters;

          final topicId = parameters['topicId'] ?? '';

          final mode = quizModeFromRouteValue(parameters['mode']);

          final questionCount =
              int.tryParse(parameters['questionCount'] ?? '') ?? 10;

          return QuizInstructionPage(
            topicId: topicId,
            mode: mode,
            questionCount: questionCount,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.quizQuestion,
        name: RouteNames.quizQuestion,
        builder: (context, state) {
          final parameters = state.uri.queryParameters;

          final topicId = parameters['topicId'] ?? '';

          final mode = quizModeFromRouteValue(parameters['mode']);

          final source =
              parameters['source'] ==
                  QuizSessionSource.mistakeReview.serverValue
              ? QuizSessionSource.mistakeReview
              : QuizSessionSource.standard;

          final questionCount =
              int.tryParse(parameters['questionCount'] ?? '') ?? 10;

          final resumeDraft = parameters['resumeDraft'] == 'true';

          return QuizQuestionPage(
            topicId: topicId,
            mode: mode,
            source: source,
            questionCount: questionCount,
            resumeDraft: resumeDraft,
          );
        },
      ),
      GoRoute(
        path: RoutePaths.quizResult,
        name: RouteNames.quizResult,
        builder: (context, state) {
          final result = state.extra;

          if (result is! QuizResult) {
            return const _RouteErrorPage(
              message: 'Keputusan kuiz tidak tersedia.',
            );
          }

          return QuizResultPage(result: result);
        },
      ),
      GoRoute(
        path: RoutePaths.quizReview,
        name: RouteNames.quizReview,
        builder: (context, state) {
          final result = state.extra;

          if (result is! QuizResult) {
            return const _RouteErrorPage(
              message: 'Data semakan jawapan tidak tersedia.',
            );
          }

          return QuizReviewPage(result: result);
        },
      ),
      GoRoute(
        path: RoutePaths.quizHistory,
        name: RouteNames.quizHistory,
        builder: (context, state) {
          return const QuizHistoryPage();
        },
      ),
      GoRoute(
        path: RoutePaths.topicAnalytics,
        name: RouteNames.topicAnalytics,
        builder: (context, state) {
          return const TopicAnalyticsPage();
        },
      ),
      GoRoute(
        path: RoutePaths.settings,
        name: RouteNames.settings,
        builder: (context, state) {
          return const SettingsPage();
        },
      ),
      GoRoute(
        path: RoutePaths.editProfile,
        name: RouteNames.editProfile,
        builder: (context, state) => Consumer(
          builder: (context, ref, _) => ref.watch(guestModeProvider)
              ? const GuestAccountPage()
              : const EditProfilePage(),
        ),
      ),
      GoRoute(
        path: RoutePaths.mistakeBook,
        name: RouteNames.mistakeBook,
        builder: (context, state) {
          return const MistakeBookPage();
        },
      ),
      GoRoute(
        path: RoutePaths.personalPractice,
        name: RouteNames.personalPractice,
        builder: (context, state) => const PersonalPracticePage(),
      ),
      GoRoute(
        path: RoutePaths.personalPracticeSession,
        name: RouteNames.personalPracticeSession,
        builder: (context, state) => PersonalPracticeSessionPage(
          sessionId: state.pathParameters['sessionId'] ?? '',
        ),
      ),
      GoRoute(
        path: RoutePaths.mistakeBookTopic,
        name: RouteNames.mistakeBookTopic,
        builder: (context, state) {
          return MistakeBookTopicPage(
            topicId: state.pathParameters['topicId'] ?? '',
          );
        },
      ),
      GoRoute(
        path: RoutePaths.mistakeReviewSession,
        name: RouteNames.mistakeReviewSession,
        builder: (context, state) {
          final requestedQuestionCount =
              int.tryParse(state.uri.queryParameters['questionCount'] ?? '') ??
              1;

          return MistakeReviewLaunchPage(
            topicId: state.pathParameters['topicId'] ?? '',
            requestedQuestionCount: requestedQuestionCount,
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainNavigationPage(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.home,
                name: RouteNames.home,
                builder: (context, state) {
                  return const HomePage();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.topics,
                name: RouteNames.topics,
                builder: (context, state) {
                  return const TopicsPage();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.quiz,
                name: RouteNames.quiz,
                builder: (context, state) {
                  return QuizHubPage(
                    selectedTopicId: state.uri.queryParameters['topicId'],
                  );
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.leaderboard,
                name: RouteNames.leaderboard,
                builder: (context, state) {
                  return const LeaderboardPage();
                },
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.profile,
                name: RouteNames.profile,
                builder: (context, state) {
                  return const ProfilePage();
                },
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) {
      return _RouteErrorPage(message: state.error?.toString());
    },
  );

  ref.onDispose(router.dispose);

  return router;
});

class _RouteErrorPage extends StatelessWidget {
  const _RouteErrorPage({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Halaman Tidak Ditemui')),
      body: Center(
        child: Padding(
          padding: AppSpacing.screenPadding,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 64,
                color: AppColors.error,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Halaman tidak dapat dibuka.',
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall,
              ),
              if (kDebugMode && message != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.secondaryText,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                onPressed: () {
                  context.goNamed(RouteNames.login);
                },
                child: const Text('Kembali ke Log Masuk'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
