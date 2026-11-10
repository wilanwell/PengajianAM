import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_reporter.dart';
import '../../../leaderboard/domain/entities/leaderboard_period.dart';
import '../../../leaderboard/presentation/controllers/leaderboard_controller.dart';
import '../../../leaderboard/presentation/controllers/leaderboard_state.dart';
import '../../../progress/presentation/controllers/user_progress_controller.dart';
import '../../../topics/presentation/controllers/topics_controller.dart';
import '../../../topics/presentation/controllers/topics_state.dart';
import '../../domain/entities/home_summary.dart';
import '../coordinators/home_semester_coordinator.dart';
import 'home_state.dart';

final homeControllerProvider = NotifierProvider<HomeController, HomeState>(
  HomeController.new,
);

/// Pause before the dashboard's single automatic retry.
///
/// The first load right after sign-in or app start is the most fragile (token
/// refresh, network just resumed, several requests at once). One quiet retry
/// recovers what the learner otherwise had to fix with "Cuba semula".
final homeDashboardRetryDelayProvider = Provider<Duration>(
  (ref) => const Duration(seconds: 1),
);

class HomeController extends Notifier<HomeState> {
  static const _semesterCoordinator = HomeSemesterCoordinator();
  int _generation = 0;
  Future<void>? _inFlight;
  int _weeklyRankingRevision = 0;
  LeaderboardState? _latestWeeklyRanking;

  @override
  HomeState build() {
    ref.listen(leaderboardControllerProvider, (previous, next) {
      if (next.period != LeaderboardPeriod.weekly ||
          (next.status != LeaderboardStatus.success &&
              next.status != LeaderboardStatus.failure)) {
        return;
      }
      _latestWeeklyRanking = next;
      _weeklyRankingRevision++;
      // A retry on the Ranking page must also recover the Home summary.
      // Monthly results never replace the weekly rank shown on Home.
      if (state.hasData) _applyWeeklyRanking(next);
    });
    ref.onDispose(() {
      _generation++;
      _inFlight = null;
      _latestWeeklyRanking = null;
      _weeklyRankingRevision++;
    });
    return const HomeState();
  }

  Future<void> loadDashboard({bool forceRefresh = false}) {
    // Coalesce initial-load calls from initState and the post-frame listener.
    final active = _inFlight;
    if (state.isLoading && active != null) return active;
    if (!forceRefresh && state.status == HomeStatus.success) {
      return Future<void>.value();
    }
    final generation = ++_generation;
    state = state.copyWith(
      status: HomeStatus.loading,
      rankingStatus: HomeRankingStatus.loading,
      clearErrorMessage: true,
    );
    late final Future<void> request;
    request = _load(generation, forceRefresh).whenComplete(() {
      if (identical(_inFlight, request)) _inFlight = null;
    });
    _inFlight = request;
    return request;
  }

  Future<LeaderboardState> _fetchRanking(bool forceRefresh) async {
    try {
      return await ref
          .read(leaderboardControllerProvider.notifier)
          .loadLeaderboardState(
            period: LeaderboardPeriod.weekly,
            forceRefresh: forceRefresh,
          );
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      return const LeaderboardState(status: LeaderboardStatus.failure);
    }
  }

  Future<void> _load(int generation, bool forceRefresh) async {
    // Publish learning data as soon as it is ready, independently of ranking.
    // Catch ranking errors immediately, even while core requests are pending.
    final rankingRevision = _weeklyRankingRevision;
    final rankingFuture = _fetchRanking(forceRefresh);
    try {
      if (!await _loadLearningData(forceRefresh)) {
        if (generation != _generation) return;
        final delay = ref.read(homeDashboardRetryDelayProvider);
        if (delay > Duration.zero) await Future<void>.delayed(delay);
        if (generation != _generation) return;
        // The retry's own failure (if any) falls through to the handling
        // below, exactly as a single attempt did before.
        await _loadLearningData(true, rethrowFailure: true);
      }
      if (generation != _generation) return;
      final progress = ref.read(userProgressControllerProvider);
      if (progress.userId.isEmpty) throw StateError('Missing profile');
      final topicsState = ref.read(topicsControllerProvider);
      if (topicsState.status != TopicsStatus.success) {
        state = state.copyWith(
          status: HomeStatus.failure,
          errorMessage:
              topicsState.errorMessage ??
              'Progress topik tidak dapat dimuatkan.',
        );
      } else {
        // Profile semester is descriptive metadata, never a content filter.
        final topics = topicsState.topics;
        final currentTopic = _semesterCoordinator.resolveCurrentTopic(topics);
        state = state.copyWith(
          status: HomeStatus.success,
          clearErrorMessage: true,
          summary: HomeSummary(
            displayName: progress.displayName,
            avatarId: progress.avatarId,
            photoPath: progress.photoPath,
            semesterLabel: progress.semesterLabel,
            completedQuizzes: progress.completedQuizzes,
            averageScore: progress.averageScore,
            totalXp: progress.totalXp,
            weeklyRank: state.summary?.weeklyRank,
            currentTopic:
                currentTopic?.title ?? 'Topik pembelajaran belum tersedia',
            currentTopicProgress: currentTopic?.progress ?? 0,
            completedTopics: topics.where((topic) => topic.isCompleted).length,
            totalTopics: topics.length,
          ),
        );
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (generation != _generation) return;
      state = state.copyWith(
        status: HomeStatus.failure,
        errorMessage:
            'Dashboard tidak dapat dikemas kini. Semak sambungan dan cuba semula.',
      );
    }

    final ranking = await rankingFuture;
    if (generation != _generation) return;
    // Another weekly request may have completed while this dashboard request
    // was pending. Do not overwrite its newer result with this older one.
    _applyWeeklyRanking(
      _weeklyRankingRevision != rankingRevision && _latestWeeklyRanking != null
          ? _latestWeeklyRanking!
          : ranking,
    );
  }

  /// Loads profile/progress and topics. Returns whether both are usable.
  Future<bool> _loadLearningData(
    bool forceRefresh, {
    bool rethrowFailure = false,
  }) async {
    try {
      await Future.wait<void>([
        ref
            .read(userProgressControllerProvider.notifier)
            .initialize(forceRefresh: forceRefresh),
        ref
            .read(topicsControllerProvider.notifier)
            .loadTopics(forceRefresh: forceRefresh),
      ]);
    } catch (error, stackTrace) {
      if (rethrowFailure) rethrow;
      reportError(error, stackTrace);
      return false;
    }
    return ref.read(userProgressControllerProvider).userId.isNotEmpty &&
        ref.read(topicsControllerProvider).status == TopicsStatus.success;
  }

  void _applyWeeklyRanking(LeaderboardState ranking) {
    final entry = ranking.currentUserEntry;
    final valid =
        ranking.status == LeaderboardStatus.success &&
        ranking.period == LeaderboardPeriod.weekly &&
        (ranking.isParticipating ? entry != null : entry == null);
    state = state.copyWith(
      rankingStatus: valid
          ? HomeRankingStatus.success
          : HomeRankingStatus.failure,
      summary: valid ? state.summary?.withWeeklyRank(entry?.rank) : null,
    );
  }

  Future<void> refreshDashboard() => loadDashboard(forceRefresh: true);

  void reset() {
    _generation++;
    _inFlight = null;
    _latestWeeklyRanking = null;
    _weeklyRankingRevision++;
    state = const HomeState();
  }
}
