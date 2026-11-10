import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/presentation/controllers/topic_analytics_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/controllers/home_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/controllers/home_state.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/pages/home_page.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/entities/leaderboard_entry.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/entities/leaderboard_period.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/entities/leaderboard_snapshot.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/domain/repositories/leaderboard_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/leaderboard/presentation/controllers/leaderboard_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/controllers/profile_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/controllers/profile_state.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_profile_details.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/repositories/user_progress_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/presentation/controllers/user_progress_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/entities/study_topic.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/exceptions/topics_failure.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/repositories/topics_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_state.dart';

class _ProgressRepository implements UserProgressRepository {
  Completer<void>? pending;
  int loads = 0;
  UserProgress progress = UserProgress(
    userId: 'user-1',
    displayName: 'Aina Najwa',
    email: 'aina@example.com',
    semesterLabel: 'Semester 1',
    joinedAt: DateTime(2026),
    avatarId: 'graduation',
    photoPath: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.png',
    school: 'SMK Contoh',
    stpmYear: 2027,
    totalXp: 1820,
    weeklyXp: 100,
    monthlyXp: 500,
    completedQuizzes: 8,
    totalCorrectAnswers: 122,
    totalQuizQuestions: 160,
    highestScore: 90,
    completedTopics: 2,
    totalTopics: 3,
    currentStreakDays: 4,
    bestStreakDays: 9,
    weeklyAnsweredQuestions: const [1, 2, 3, 4, 5, 6, 7],
  );
  int failuresLeft = 0;
  @override
  Future<UserProgress?> loadProgress() async {
    loads++;
    await pending?.future;
    if (failuresLeft > 0) {
      failuresLeft--;
      throw StateError('Sambungan belum sedia');
    }
    return progress;
  }

  @override
  Future<void> updateProfile({
    required String userId,
    required UserProfileDetails details,
  }) async {
    expect(userId, progress.userId);
    progress = progress.withProfileDetails(details);
  }

  @override
  Future<void> saveProgress(UserProgress progress) async =>
      throw StateError('Unexpected learning write');
  @override
  Future<void> clearProgress() async =>
      throw StateError('Learning must never reset');
}

class _Topics implements TopicsRepository {
  _Topics(this.topics, {this.fail = false});
  final List<StudyTopic> topics;
  bool fail;
  Completer<void>? pending;
  @override
  Future<List<StudyTopic>> fetchTopics() async {
    await pending?.future;
    if (fail) throw const TopicsFailure('Sambungan topik gagal.');
    return topics;
  }
}

class _Leaderboard implements LeaderboardRepository {
  Completer<LeaderboardSnapshot>? pending;
  bool fail = false;
  int loads = 0;
  LeaderboardSnapshot? response;
  @override
  Future<LeaderboardSnapshot> fetchLeaderboard({
    required LeaderboardPeriod period,
    int limit = 100,
  }) async {
    loads++;
    if (pending != null) return pending!.future;
    if (fail) throw StateError('Ranking offline');
    return response ?? _ranking();
  }
}

LeaderboardSnapshot _ranking({int rank = 1}) => LeaderboardSnapshot(
  period: LeaderboardPeriod.weekly,
  generatedAt: DateTime(2026),
  participantCount: 1,
  currentUserXp: 100,
  entries: [
    LeaderboardEntry(
      userId: 'period-own',
      nickname: 'Aina Najwa',
      rank: rank,
      xp: 100,
      isCurrentUser: true,
    ),
  ],
);

const _semesterOne = [
  StudyTopic(
    id: 's1-done',
    code: 'S1-01',
    semester: 1,
    title: 'Topik selesai',
    description: '',
    questionCount: 20,
    completedQuestionCount: 20,
  ),
  StudyTopic(
    id: 's1-active',
    code: 'S1-02',
    semester: 1,
    title: 'Topik sedang dipelajari',
    description: '',
    questionCount: 20,
    completedQuestionCount: 5,
  ),
];
const _semesterThree = StudyTopic(
  id: 's3-done',
  code: 'S3-01',
  semester: 3,
  title: 'Ekonomi Malaysia',
  description: '',
  questionCount: 10,
  completedQuestionCount: 10,
);

ProviderContainer _container(
  _ProgressRepository repository,
  List<StudyTopic> topics, {
  bool failTopics = false,
  _Leaderboard? leaderboard,
  _Topics? topicsRepository,
}) => ProviderContainer(
  overrides: [
    userProgressRepositoryProvider.overrideWithValue(repository),
    topicsRepositoryProvider.overrideWithValue(
      topicsRepository ?? _Topics(topics, fail: failTopics),
    ),
    leaderboardRepositoryProvider.overrideWithValue(
      leaderboard ?? _Leaderboard(),
    ),
    homeDashboardRetryDelayProvider.overrideWithValue(Duration.zero),
  ],
);

Future<void> _reload(ProviderContainer container) async {
  await container.read(homeControllerProvider.notifier).refreshDashboard();
  await container.read(profileControllerProvider.notifier).refreshProfile();
}

void main() {
  test(
    'a transient first-load failure is retried once without showing an error',
    () async {
      final repository = _ProgressRepository()..failuresLeft = 1;
      final container = _container(repository, _semesterOne);
      addTearDown(container.dispose);
      final states = <HomeStatus>[];
      container.listen(
        homeControllerProvider,
        (_, next) => states.add(next.status),
      );
      await container.read(homeControllerProvider.notifier).loadDashboard();
      final home = container.read(homeControllerProvider);
      expect(repository.loads, 2);
      expect(home.status, HomeStatus.success);
      expect(home.errorMessage, isNull);
      expect(home.summary!.totalXp, 1820);
      expect(states, isNot(contains(HomeStatus.failure)));
    },
  );

  test('a failure that persists after the retry is still shown', () async {
    final repository = _ProgressRepository()..failuresLeft = 2;
    final container = _container(repository, _semesterOne);
    addTearDown(container.dispose);
    await container.read(homeControllerProvider.notifier).loadDashboard();
    final home = container.read(homeControllerProvider);
    expect(repository.loads, 2);
    expect(home.status, HomeStatus.failure);
    expect(
      home.errorMessage,
      'Dashboard tidak dapat dikemas kini. Semak sambungan dan cuba semula.',
    );
    // The manual retry then succeeds, as it did for the learner.
    await container.read(homeControllerProvider.notifier).refreshDashboard();
    expect(container.read(homeControllerProvider).status, HomeStatus.success);
  });

  test(
    'leaving weekly leaderboard clears the old rank without hiding progress',
    () async {
      final ranking = _Leaderboard();
      final container = _container(
        _ProgressRepository(),
        _semesterOne,
        leaderboard: ranking,
      );
      addTearDown(container.dispose);
      await container.read(homeControllerProvider.notifier).loadDashboard();
      expect(container.read(homeControllerProvider).summary!.weeklyRank, 1);
      ranking.response = LeaderboardSnapshot(
        period: LeaderboardPeriod.weekly,
        generatedAt: DateTime(2026),
        participantCount: 0,
        entries: const [],
        isParticipating: false,
      );
      await container
          .read(leaderboardControllerProvider.notifier)
          .refreshLeaderboard();
      expect(
        container.read(homeControllerProvider).summary!.weeklyRank,
        isNull,
      );
      expect(
        container.read(homeControllerProvider).rankingStatus,
        HomeRankingStatus.success,
      );
      ranking.fail = true;
      await container
          .read(leaderboardControllerProvider.notifier)
          .refreshLeaderboard();
      expect(
        container.read(homeControllerProvider).rankingStatus,
        HomeRankingStatus.failure,
      );
      expect(container.read(homeControllerProvider).summary!.totalXp, 1820);
    },
  );

  test(
    'weekly page recovery clears stale Home failure for an opted-out account',
    () async {
      final ranking = _Leaderboard()..fail = true;
      final container = _container(
        _ProgressRepository(),
        _semesterOne,
        leaderboard: ranking,
      );
      addTearDown(container.dispose);
      await container.read(homeControllerProvider.notifier).loadDashboard();
      expect(
        container.read(homeControllerProvider).rankingStatus,
        HomeRankingStatus.failure,
      );
      ranking.fail = false;
      ranking.response = LeaderboardSnapshot(
        period: LeaderboardPeriod.weekly,
        generatedAt: DateTime(2026),
        participantCount: 0,
        entries: const [],
        isParticipating: false,
      );
      await container
          .read(leaderboardControllerProvider.notifier)
          .refreshLeaderboard();
      final home = container.read(homeControllerProvider);
      expect(home.rankingStatus, HomeRankingStatus.success);
      expect(home.summary!.weeklyRank, isNull);
      expect(home.summary!.totalXp, 1820);
      expect(
        ranking.loads,
        2,
      ); // No extra dashboard or ranking fetch on recovery.
    },
  );

  test('monthly page refresh cannot replace Home weekly rank', () async {
    final ranking = _Leaderboard();
    final container = _container(
      _ProgressRepository(),
      _semesterOne,
      leaderboard: ranking,
    );
    addTearDown(container.dispose);
    await container.read(homeControllerProvider.notifier).loadDashboard();
    ranking.response = LeaderboardSnapshot(
      period: LeaderboardPeriod.monthly,
      generatedAt: DateTime(2026),
      participantCount: 0,
      entries: const [],
      isParticipating: false,
    );
    await container
        .read(leaderboardControllerProvider.notifier)
        .changePeriod(LeaderboardPeriod.monthly);
    expect(container.read(homeControllerProvider).summary!.weeklyRank, 1);
    expect(
      container.read(homeControllerProvider).rankingStatus,
      HomeRankingStatus.success,
    );
  });

  test('newer weekly result wins over an older pending Home request', () async {
    final ranking = _Leaderboard()..pending = Completer<LeaderboardSnapshot>();
    final oldRequest = ranking.pending!;
    final container = _container(
      _ProgressRepository(),
      _semesterOne,
      leaderboard: ranking,
    );
    addTearDown(container.dispose);
    final load = container
        .read(homeControllerProvider.notifier)
        .loadDashboard();
    await pumpEventQueue();
    ranking.pending = null;
    ranking.response = _ranking(rank: 5);
    await container
        .read(leaderboardControllerProvider.notifier)
        .refreshLeaderboard();
    oldRequest.complete(_ranking(rank: 9));
    await load;
    expect(container.read(homeControllerProvider).summary!.weeklyRank, 5);
  });

  test('learning becomes available while ranking is still pending', () async {
    final ranking = _Leaderboard()..pending = Completer<LeaderboardSnapshot>();
    final repository = _ProgressRepository();
    final container = _container(
      repository,
      _semesterOne,
      leaderboard: ranking,
    );
    addTearDown(container.dispose);
    var finished = false;
    final load = container
        .read(homeControllerProvider.notifier)
        .loadDashboard()
        .then((_) => finished = true);
    await pumpEventQueue();
    final state = container.read(homeControllerProvider);
    expect(state.status, HomeStatus.success);
    expect(state.summary!.totalXp, 1820);
    expect(state.rankingStatus, HomeRankingStatus.loading);
    expect(finished, isFalse);
    ranking.pending!.complete(_ranking(rank: 8));
    await load;
    expect(container.read(homeControllerProvider).summary!.weeklyRank, 8);
    expect(
      container.read(homeControllerProvider).rankingStatus,
      HomeRankingStatus.success,
    );
  });

  test('ranking failure and retry do not hide learning data', () async {
    final ranking = _Leaderboard()..fail = true;
    final container = _container(
      _ProgressRepository(),
      _semesterOne,
      leaderboard: ranking,
    );
    addTearDown(container.dispose);
    final controller = container.read(homeControllerProvider.notifier);
    await controller.loadDashboard();
    expect(container.read(homeControllerProvider).status, HomeStatus.success);
    expect(
      container.read(homeControllerProvider).rankingStatus,
      HomeRankingStatus.failure,
    );
    expect(container.read(homeControllerProvider).errorMessage, isNull);
    ranking.fail = false;
    await controller.refreshDashboard();
    expect(
      container.read(homeControllerProvider).rankingStatus,
      HomeRankingStatus.success,
    );
    expect(container.read(homeControllerProvider).summary!.weeklyRank, 1);
  });

  test(
    'refresh retains data through delay and failure, then recovers',
    () async {
      final repository = _ProgressRepository();
      final topics = _Topics(_semesterOne);
      final container = _container(
        repository,
        _semesterOne,
        topicsRepository: topics,
      );
      addTearDown(container.dispose);
      final controller = container.read(homeControllerProvider.notifier);
      await controller.loadDashboard();
      final original = container.read(homeControllerProvider).summary;
      topics.pending = Completer<void>();
      topics.fail = true;
      final refresh = controller.refreshDashboard();
      expect(container.read(homeControllerProvider).isLoading, isTrue);
      expect(container.read(homeControllerProvider).summary, same(original));
      topics.pending!.complete();
      await refresh;
      final failed = container.read(homeControllerProvider);
      expect(failed.status, HomeStatus.failure);
      expect(failed.hasData, isTrue);
      expect(failed.summary!.totalXp, 1820);
      expect(failed.errorMessage, isNotNull);
      topics.fail = false;
      topics.pending = null;
      repository.progress = repository.progress.copyWith(totalXp: 2000);
      await controller.refreshDashboard();
      expect(container.read(homeControllerProvider).summary!.totalXp, 2000);
      expect(container.read(homeControllerProvider).errorMessage, isNull);
    },
  );

  test('concurrent initial loads share one request', () async {
    final repository = _ProgressRepository()..pending = Completer<void>();
    final ranking = _Leaderboard();
    final container = _container(
      repository,
      _semesterOne,
      leaderboard: ranking,
    );
    addTearDown(container.dispose);
    final controller = container.read(homeControllerProvider.notifier);
    final first = controller.loadDashboard();
    final second = controller.loadDashboard(forceRefresh: true);
    expect(identical(first, second), isTrue);
    expect(repository.loads, 1);
    expect(ranking.loads, 1);
    repository.pending!.complete();
    await Future.wait([first, second]);
  });

  test(
    'late ranking cannot restore a previous account after invalidation',
    () async {
      final repository = _ProgressRepository();
      final oldRanking = Completer<LeaderboardSnapshot>();
      final ranking = _Leaderboard()..pending = oldRanking;
      final container = _container(
        repository,
        _semesterOne,
        leaderboard: ranking,
      );
      addTearDown(container.dispose);
      final previous = container
          .read(homeControllerProvider.notifier)
          .loadDashboard();
      await pumpEventQueue();
      expect(
        container.read(homeControllerProvider).summary!.displayName,
        'Aina Najwa',
      );
      // Session preparation invalidates all account-scoped providers on sign-in.
      container.invalidate(homeControllerProvider);
      container.invalidate(userProgressControllerProvider);
      container.invalidate(topicsControllerProvider);
      container.invalidate(leaderboardControllerProvider);
      repository.progress = repository.progress.copyWith(
        userId: 'user-2',
        displayName: 'Siti',
      );
      ranking.pending = null;
      final next = container.read(homeControllerProvider.notifier);
      expect(container.read(homeControllerProvider).summary, isNull);
      await next.loadDashboard();
      oldRanking.complete(_ranking(rank: 99));
      await previous;
      expect(
        container.read(homeControllerProvider).summary!.displayName,
        'Siti',
      );
      expect(container.read(homeControllerProvider).summary!.weeklyRank, 1);
    },
  );

  testWidgets(
    'Home replaces skeleton early and retains scroll content on failed refresh',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(430, 1350));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final repository = _ProgressRepository();
      repository.progress = repository.progress.withProfileDetails(
        const UserProfileDetails(
          displayName: 'Aina Najwa',
          semesterLabel: 'Semester 2',
          avatarId: 'graduation',
        ),
      );
      final topics = _Topics(_semesterOne)..pending = Completer<void>();
      final ranking = _Leaderboard()
        ..pending = Completer<LeaderboardSnapshot>();
      final container = _container(
        repository,
        _semesterOne,
        topicsRepository: topics,
        leaderboard: ranking,
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(theme: AppTheme.light, home: const HomePage()),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('home-loading-view')), findsOneWidget);
      topics.pending!.complete();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('home-loading-view')), findsNothing);
      expect(find.text('Hai, Aina Najwa!'), findsOneWidget);
      expect(
        container.read(homeControllerProvider).rankingStatus,
        HomeRankingStatus.loading,
      );
      ranking.pending!.complete(_ranking());
      await tester.pumpAndSettle();
      final scrollState = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      topics.pending = Completer<void>();
      topics.fail = true;
      final refresh = container
          .read(homeControllerProvider.notifier)
          .refreshDashboard();
      await tester.pump();
      expect(find.byKey(const Key('home-loading-view')), findsNothing);
      expect(
        tester.state<ScrollableState>(find.byType(Scrollable).first),
        same(scrollState),
      );
      topics.pending!.complete();
      await refresh;
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home-refresh-error')), findsOneWidget);
      expect(find.byKey(const Key('home-error-view')), findsNothing);
      expect(find.text('Hai, Aina Najwa!'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'saving all profile semesters preserves learning summaries, identity and manual content views',
    () async {
      final repository = _ProgressRepository();
      final original = repository.progress;
      final container = _container(repository, [
        ..._semesterOne,
        _semesterThree,
      ]);
      addTearDown(container.dispose);
      await _reload(container);
      final topics = container.read(topicsControllerProvider.notifier);
      topics.semesterChanged(3);
      topics.searchChanged('Ekonomi');
      topics.filterChanged(TopicProgressFilter.completed);
      container
          .read(topicAnalyticsControllerProvider.notifier)
          .semesterChanged(2);

      for (final semester in [1, 2, 3, 1]) {
        final error = await container
            .read(userProgressControllerProvider.notifier)
            .updateProfile(
              UserProfileDetails(
                displayName: original.displayName,
                semesterLabel: 'Semester $semester',
                avatarId: original.avatarId,
                photoPath: original.photoPath,
                school: original.school,
                stpmYear: original.stpmYear,
              ),
              expectedUserId: original.userId,
            );
        expect(error, isNull);
        await _reload(container);
        final home = container.read(homeControllerProvider);
        final profileState = container.read(profileControllerProvider);
        expect(home.status, HomeStatus.success);
        expect(profileState.status, ProfileStatus.success);
        final summary = home.summary!;
        final profile = profileState.profile!;
        expect(summary.semesterLabel, 'Semester $semester');
        expect(profile.semesterLabel, 'Semester $semester');
        expect(summary.totalTopics, 3);
        expect(summary.completedTopics, 2);
        expect(summary.currentTopic, 'Topik sedang dipelajari');
        expect(summary.currentTopicProgress, .25);
        expect(summary.weeklyRank, 1);
        expect(summary.totalXp, original.totalXp);
        expect(profile.totalTopics, 3);
        expect(profile.completedTopics, 2);
        expect(
          profile.achievements
              .singleWhere((a) => a.id == 'achievement-topic-master')
              .target,
          3,
        );
        expect(profile.photoPath, original.photoPath);
        expect(container.read(userProgressControllerProvider).toJson(), {
          ...original.toJson(),
          'semesterLabel': 'Semester $semester',
        });
        expect(repository.progress.toJson(), {
          ...original.toJson(),
          'semesterLabel': 'Semester $semester',
        });
        final view = container.read(topicsControllerProvider);
        expect(view.selectedSemester, 3);
        expect(view.searchQuery, 'Ekonomi');
        expect(view.filter, TopicProgressFilter.completed);
        expect(view.visibleTopics.single.id, 's3-done');
        expect(
          container.read(topicAnalyticsControllerProvider).selectedSemester,
          2,
        );
      }
    },
  );

  test(
    'fresh Semester 2 profile loads Home and Profile with only Semester 1 content',
    () async {
      final repository = _ProgressRepository();
      repository.progress = repository.progress.copyWith(
        semesterLabel: 'Semester 2',
      );
      final container = _container(repository, _semesterOne);
      addTearDown(container.dispose);
      await _reload(container);
      final home = container.read(homeControllerProvider);
      final profile = container.read(profileControllerProvider);
      expect(home.status, HomeStatus.success);
      expect(home.errorMessage, isNull);
      expect(profile.status, ProfileStatus.success);
      expect(profile.errorMessage, isNull);
      expect(home.summary!.totalTopics, 2);
      expect(home.summary!.completedTopics, 1);
      expect(profile.profile!.totalTopics, 2);
      expect(profile.profile!.completedTopics, 1);
      expect(profile.profile!.semesterLabel, 'Semester 2');
      expect(container.read(topicsControllerProvider).selectedSemester, 1);
    },
  );

  test(
    'empty catalogue keeps metadata and stats available without zero-target achievement',
    () async {
      final repository = _ProgressRepository();
      repository.progress = repository.progress.copyWith(
        semesterLabel: 'Semester 2',
      );
      final container = _container(repository, []);
      addTearDown(container.dispose);
      await _reload(container);
      final home = container.read(homeControllerProvider);
      final profile = container.read(profileControllerProvider);
      expect(home.status, HomeStatus.success);
      expect(profile.status, ProfileStatus.success);
      expect(home.summary!.totalTopics, 0);
      expect(home.summary!.currentTopicProgress, 0);
      expect(home.summary!.totalXp, 1820);
      expect(profile.profile!.totalTopics, 0);
      expect(profile.profile!.topicProgress, 0);
      expect(profile.profile!.achievements.any((a) => a.target == 0), isFalse);
      expect(profile.profile!.totalXp, 1820);
    },
  );

  test(
    'real topic fetch failures still surface instead of being treated as an empty catalogue',
    () async {
      final container = _container(_ProgressRepository(), [], failTopics: true);
      addTearDown(container.dispose);
      await _reload(container);
      expect(container.read(homeControllerProvider).status, HomeStatus.failure);
      expect(
        container.read(profileControllerProvider).status,
        ProfileStatus.failure,
      );
      expect(
        container.read(profileControllerProvider).errorMessage,
        'Sambungan topik gagal.',
      );
    },
  );
}
