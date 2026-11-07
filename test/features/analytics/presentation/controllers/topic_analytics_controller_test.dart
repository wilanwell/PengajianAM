import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/domain/entities/topic_analytics_snapshot.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/domain/entities/topic_performance.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/domain/exceptions/topic_analytics_failure.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/domain/repositories/topic_analytics_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/presentation/controllers/topic_analytics_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/presentation/controllers/topic_analytics_state.dart';

class _FakeTopicAnalyticsRepository implements TopicAnalyticsRepository {
  _FakeTopicAnalyticsRepository({required this.snapshot, this.failure});

  final TopicAnalyticsSnapshot snapshot;

  final TopicAnalyticsFailure? failure;

  int fetchCallCount = 0;

  @override
  Future<TopicAnalyticsSnapshot> fetchAnalytics() async {
    fetchCallCount++;

    final currentFailure = failure;

    if (currentFailure != null) {
      throw currentFailure;
    }

    return snapshot;
  }
}

class _CompleterTopicAnalyticsRepository implements TopicAnalyticsRepository {
  final Completer<TopicAnalyticsSnapshot> completer =
      Completer<TopicAnalyticsSnapshot>();

  int fetchCallCount = 0;

  @override
  Future<TopicAnalyticsSnapshot> fetchAnalytics() {
    fetchCallCount++;

    return completer.future;
  }
}

class _RefreshCompleterTopicAnalyticsRepository
    implements TopicAnalyticsRepository {
  _RefreshCompleterTopicAnalyticsRepository({required this.initialSnapshot});

  final TopicAnalyticsSnapshot initialSnapshot;

  final Completer<TopicAnalyticsSnapshot> refreshCompleter =
      Completer<TopicAnalyticsSnapshot>();

  int fetchCallCount = 0;

  @override
  Future<TopicAnalyticsSnapshot> fetchAnalytics() {
    fetchCallCount++;

    if (fetchCallCount == 1) {
      return Future<TopicAnalyticsSnapshot>.value(initialSnapshot);
    }

    if (fetchCallCount == 2) {
      return refreshCompleter.future;
    }

    throw StateError('Terlalu banyak repository call.');
  }
}

class _SequenceTopicAnalyticsRepository implements TopicAnalyticsRepository {
  _SequenceTopicAnalyticsRepository({required List<Object> responses})
    : _responses = List<Object>.from(responses);

  final List<Object> _responses;

  int fetchCallCount = 0;

  @override
  Future<TopicAnalyticsSnapshot> fetchAnalytics() async {
    fetchCallCount++;

    if (_responses.isEmpty) {
      throw StateError('Tiada response ujian tersedia.');
    }

    final response = _responses.removeAt(0);

    if (response is TopicAnalyticsSnapshot) {
      return response;
    }

    if (response is TopicAnalyticsFailure) {
      throw response;
    }

    throw StateError('Jenis response ujian tidak sah.');
  }
}

void main() {
  test('memuatkan menyimpan cache dan menyegarkan analitik', () async {
    final repository = _FakeTopicAnalyticsRepository(
      snapshot: _sampleSnapshot(),
    );

    final container = ProviderContainer(
      overrides: [
        topicAnalyticsRepositoryProvider.overrideWithValue(repository),
      ],
    );

    addTearDown(container.dispose);

    final controller = container.read(
      topicAnalyticsControllerProvider.notifier,
    );

    await controller.loadAnalytics();

    var state = container.read(topicAnalyticsControllerProvider);

    expect(state.status, TopicAnalyticsStatus.success);

    expect(state.performances, hasLength(2));

    expect(state.totalAttempts, 2);

    expect(state.totalQuestions, 3);

    expect(state.totalCorrectAnswers, 2);

    expect(state.overallAverageScore, closeTo(66.67, 0.01));

    expect(state.strongestTopic?.topicTitle, 'Topik Pertama');

    expect(state.weakestTopic?.topicTitle, 'Topik Kedua');

    expect(state.lastUpdated, DateTime(2026, 7, 16, 12));

    expect(repository.fetchCallCount, 1);

    await controller.loadAnalytics();

    expect(repository.fetchCallCount, 1);

    await controller.refreshAnalytics();

    state = container.read(topicAnalyticsControllerProvider);

    expect(state.status, TopicAnalyticsStatus.success);

    expect(repository.fetchCallCount, 2);
  });

  test(
    'menggabungkan permintaan serentak kepada satu repository call',
    () async {
      final repository = _CompleterTopicAnalyticsRepository();

      final container = ProviderContainer(
        overrides: [
          topicAnalyticsRepositoryProvider.overrideWithValue(repository),
        ],
      );

      addTearDown(container.dispose);

      final controller = container.read(
        topicAnalyticsControllerProvider.notifier,
      );

      final firstRequest = controller.loadAnalytics();

      final secondRequest = controller.loadAnalytics();

      expect(identical(firstRequest, secondRequest), isTrue);

      expect(repository.fetchCallCount, 1);

      repository.completer.complete(_sampleSnapshot());

      await Future.wait([firstRequest, secondRequest]);

      expect(
        container.read(topicAnalyticsControllerProvider).status,
        TopicAnalyticsStatus.success,
      );
    },
  );

  test('memetakan TopicAnalyticsFailure kepada failure state', () async {
    final repository = _FakeTopicAnalyticsRepository(
      snapshot: _sampleSnapshot(),
      failure: const TopicAnalyticsFailure('Analitik tidak dapat dicapai.'),
    );

    final container = ProviderContainer(
      overrides: [
        topicAnalyticsRepositoryProvider.overrideWithValue(repository),
      ],
    );

    addTearDown(container.dispose);

    await container
        .read(topicAnalyticsControllerProvider.notifier)
        .loadAnalytics();

    final state = container.read(topicAnalyticsControllerProvider);

    expect(state.status, TopicAnalyticsStatus.failure);

    expect(state.performances, isEmpty);

    expect(state.lastUpdated, isNull);

    expect(state.errorMessage, 'Analitik tidak dapat dicapai.');
  });

  test('mengekalkan analitik lama apabila refresh gagal', () async {
    final snapshot = _sampleSnapshot();

    final repository = _SequenceTopicAnalyticsRepository(
      responses: [
        snapshot,
        const TopicAnalyticsFailure('Sambungan Internet terputus.'),
      ],
    );

    final container = ProviderContainer(
      overrides: [
        topicAnalyticsRepositoryProvider.overrideWithValue(repository),
      ],
    );

    addTearDown(container.dispose);

    final controller = container.read(
      topicAnalyticsControllerProvider.notifier,
    );

    await controller.loadAnalytics();

    var state = container.read(topicAnalyticsControllerProvider);

    expect(state.status, TopicAnalyticsStatus.success);

    expect(state.performances, same(snapshot.performances));

    expect(state.lastUpdated, snapshot.generatedAt);

    await controller.refreshAnalytics();

    state = container.read(topicAnalyticsControllerProvider);

    expect(state.status, TopicAnalyticsStatus.failure);

    expect(state.performances, same(snapshot.performances));

    expect(state.lastUpdated, snapshot.generatedAt);

    expect(state.errorMessage, 'Sambungan Internet terputus.');

    expect(repository.fetchCallCount, 2);
  });

  test('menapis statistik mengikut semester tanpa fetch baharu', () async {
    final repository = _FakeTopicAnalyticsRepository(
      snapshot: _mixedSemesterSnapshot(),
    );

    final container = ProviderContainer(
      overrides: [
        topicAnalyticsRepositoryProvider.overrideWithValue(repository),
      ],
    );

    addTearDown(container.dispose);

    final controller = container.read(
      topicAnalyticsControllerProvider.notifier,
    );

    await controller.loadAnalytics();

    var state = container.read(topicAnalyticsControllerProvider);

    expect(state.performances, hasLength(4));

    expect(state.selectedSemester, 1);

    expect(state.semesterLabel, 'Semester 1');

    expect(state.semesterPerformances, hasLength(2));

    expect(state.totalTopics, 2);

    expect(state.totalAttempts, 3);

    expect(state.totalQuestions, 20);

    expect(state.totalCorrectAnswers, 13);

    expect(state.overallAverageScore, closeTo(65, 0.01));

    expect(state.strongestTopic?.topicCode, 'S1-01');

    expect(state.weakestTopic?.topicCode, 'S1-02');

    expect(repository.fetchCallCount, 1);

    controller.semesterChanged(3);

    state = container.read(topicAnalyticsControllerProvider);

    expect(state.selectedSemester, 3);

    expect(state.semesterLabel, 'Semester 3');

    expect(state.semesterPerformances, hasLength(2));

    expect(state.totalTopics, 2);

    expect(state.totalAttempts, 6);

    expect(state.totalQuestions, 30);

    expect(state.totalCorrectAnswers, 22);

    expect(state.overallAverageScore, closeTo(73.33, 0.01));

    expect(state.strongestTopic?.topicCode, 'S3-01');

    expect(state.weakestTopic?.topicCode, 'S3-02');

    expect(repository.fetchCallCount, 1);
  });

  test('semester tanpa data menghasilkan statistik kosong', () async {
    final repository = _FakeTopicAnalyticsRepository(
      snapshot: _mixedSemesterSnapshot(),
    );

    final container = ProviderContainer(
      overrides: [
        topicAnalyticsRepositoryProvider.overrideWithValue(repository),
      ],
    );

    addTearDown(container.dispose);

    final controller = container.read(
      topicAnalyticsControllerProvider.notifier,
    );

    await controller.loadAnalytics();

    controller.semesterChanged(2);

    final state = container.read(topicAnalyticsControllerProvider);

    expect(state.selectedSemester, 2);

    expect(state.semesterLabel, 'Semester 2');

    expect(state.semesterPerformances, isEmpty);

    expect(state.totalTopics, 0);

    expect(state.totalAttempts, 0);

    expect(state.totalQuestions, 0);

    expect(state.totalCorrectAnswers, 0);

    expect(state.overallAverageScore, 0);

    expect(state.strongestTopic, isNull);

    expect(state.weakestTopic, isNull);

    expect(repository.fetchCallCount, 1);
  });

  test('menolak semester di luar julat yang disokong', () {
    final container = ProviderContainer();

    addTearDown(container.dispose);

    final controller = container.read(
      topicAnalyticsControllerProvider.notifier,
    );

    expect(() => controller.semesterChanged(0), throwsArgumentError);

    expect(() => controller.semesterChanged(4), throwsArgumentError);

    expect(
      container.read(topicAnalyticsControllerProvider).selectedSemester,
      1,
    );
  });

  test(
    'mengekalkan semester pilihan apabila refresh sedang berjalan',
    () async {
      final repository = _RefreshCompleterTopicAnalyticsRepository(
        initialSnapshot: _mixedSemesterSnapshot(),
      );

      final container = ProviderContainer(
        overrides: [
          topicAnalyticsRepositoryProvider.overrideWithValue(repository),
        ],
      );

      addTearDown(container.dispose);

      final controller = container.read(
        topicAnalyticsControllerProvider.notifier,
      );

      await controller.loadAnalytics();

      expect(repository.fetchCallCount, 1);

      final refreshRequest = controller.refreshAnalytics();

      expect(repository.fetchCallCount, 2);

      controller.semesterChanged(3);

      var state = container.read(topicAnalyticsControllerProvider);

      expect(state.status, TopicAnalyticsStatus.loading);

      expect(state.selectedSemester, 3);

      repository.refreshCompleter.complete(_mixedSemesterSnapshot());

      await refreshRequest;

      state = container.read(topicAnalyticsControllerProvider);

      expect(state.status, TopicAnalyticsStatus.success);

      expect(state.selectedSemester, 3);

      expect(state.semesterLabel, 'Semester 3');

      expect(state.totalAttempts, 6);

      expect(state.strongestTopic?.topicCode, 'S3-01');
    },
  );

  test('reset membuang cache dan state analitik', () async {
    final repository = _FakeTopicAnalyticsRepository(
      snapshot: _sampleSnapshot(),
    );

    final container = ProviderContainer(
      overrides: [
        topicAnalyticsRepositoryProvider.overrideWithValue(repository),
      ],
    );

    addTearDown(container.dispose);

    final controller = container.read(
      topicAnalyticsControllerProvider.notifier,
    );

    await controller.loadAnalytics();

    controller.semesterChanged(3);

    controller.reset();

    final state = container.read(topicAnalyticsControllerProvider);

    expect(state.status, TopicAnalyticsStatus.initial);

    expect(state.performances, isEmpty);

    expect(state.selectedSemester, 1);

    expect(state.lastUpdated, isNull);

    expect(state.errorMessage, isNull);
  });
}

TopicAnalyticsSnapshot _sampleSnapshot() {
  return TopicAnalyticsSnapshot(
    generatedAt: DateTime(2026, 7, 16, 12),
    performances: const [
      TopicPerformance(
        topicId: 'topic-1',
        topicCode: 'S1-01',
        topicTitle: 'Topik Pertama',
        semester: 1,
        attemptCount: 1,
        totalQuestions: 1,
        totalCorrectAnswers: 1,
        bestScore: 100,
        totalEarnedXp: 80,
      ),
      TopicPerformance(
        topicId: 'topic-2',
        topicCode: 'S1-02',
        topicTitle: 'Topik Kedua',
        semester: 1,
        attemptCount: 1,
        totalQuestions: 2,
        totalCorrectAnswers: 1,
        bestScore: 50,
        totalEarnedXp: 30,
      ),
    ],
  );
}

TopicAnalyticsSnapshot _mixedSemesterSnapshot() {
  return TopicAnalyticsSnapshot(
    generatedAt: DateTime(2026, 8, 22, 7),
    performances: const [
      TopicPerformance(
        topicId: 'topic-s1-01',
        topicCode: 'S1-01',
        topicTitle: 'Semester 1 Topik Pertama',
        semester: 1,
        attemptCount: 2,
        totalQuestions: 10,
        totalCorrectAnswers: 8,
        bestScore: 90,
        totalEarnedXp: 150,
      ),
      TopicPerformance(
        topicId: 'topic-s1-02',
        topicCode: 'S1-02',
        topicTitle: 'Semester 1 Topik Kedua',
        semester: 1,
        attemptCount: 1,
        totalQuestions: 10,
        totalCorrectAnswers: 5,
        bestScore: 60,
        totalEarnedXp: 70,
      ),
      TopicPerformance(
        topicId: 'topic-s3-01',
        topicCode: 'S3-01',
        topicTitle: 'Semester 3 Topik Pertama',
        semester: 3,
        attemptCount: 4,
        totalQuestions: 20,
        totalCorrectAnswers: 18,
        bestScore: 100,
        totalEarnedXp: 300,
      ),
      TopicPerformance(
        topicId: 'topic-s3-02',
        topicCode: 'S3-02',
        topicTitle: 'Semester 3 Topik Kedua',
        semester: 3,
        attemptCount: 2,
        totalQuestions: 10,
        totalCorrectAnswers: 4,
        bestScore: 50,
        totalEarnedXp: 90,
      ),
    ],
  );
}
