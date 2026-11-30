import 'dart:math' as math;

import '../../analytics/domain/entities/topic_analytics_snapshot.dart';
import '../../analytics/domain/repositories/topic_analytics_repository.dart';
import '../../guest/data/guest_learning_repository.dart';
import '../../mistake_book/domain/entities/mistake_book_snapshot.dart';
import '../../mistake_book/domain/entities/mistake_book_topic_detail.dart';
import '../../mistake_book/domain/entities/mistake_book_topic_summary.dart';
import '../../mistake_book/domain/repositories/mistake_book_repository.dart';
import '../../progress/domain/entities/user_profile_details.dart';
import '../../progress/domain/entities/user_progress.dart';
import '../../progress/domain/repositories/user_progress_repository.dart';
import '../../quiz/domain/entities/quiz_attempt.dart';
import '../../quiz/domain/entities/quiz_history_snapshot.dart';
import '../../quiz/domain/entities/quiz_mode.dart';
import '../../quiz/domain/entities/quiz_session.dart';
import '../../quiz/domain/entities/quiz_session_source.dart';
import '../../quiz/domain/entities/quiz_session_validation.dart';
import '../../quiz/domain/entities/quiz_submission.dart';
import '../../quiz/domain/repositories/quiz_history_repository.dart';
import '../../quiz/domain/repositories/quiz_repository.dart';
import '../../topics/domain/entities/study_topic.dart';
import '../../topics/domain/repositories/topics_repository.dart';
import 'account_learning_store.dart';
import 'account_snapshots.dart';

class AccountLearningBackend {
  const AccountLearningBackend({
    required this.quiz,
    required this.topics,
    required this.progress,
    required this.history,
    required this.mistakes,
    required this.analytics,
    required this.importAttempts,
  });
  final QuizRepository quiz;
  final TopicsRepository topics;
  final UserProgressRepository progress;
  final QuizHistoryRepository history;
  final MistakeBookRepository mistakes;
  final TopicAnalyticsRepository analytics;
  final Future<Object?> Function(List<dynamic>) importAttempts;
}

class AccountLearningRepository
    implements
        QuizRepository,
        TopicsRepository,
        UserProgressRepository,
        QuizHistoryRepository,
        MistakeBookRepository,
        TopicAnalyticsRepository {
  AccountLearningRepository(
    this.store, {
    required this.backend,
    required this.isOffline,
    Future<Map<String, dynamic>>? catalog,
  }) {
    local = GuestLearningRepository(
      store,
      catalog: catalog,
      awardLocalXp: false,
      reviewableQuestionIds: (topic) async => (await fetchMistakeBookTopic(
        topic,
      )).items.where((i) => i.isReviewable).map((i) => i.questionId).toSet(),
    );
  }
  final AccountLearningStore store;
  final AccountLearningBackend backend;
  final bool Function() isOffline;
  late final GuestLearningRepository local;
  Future<void>? _syncing;

  List<dynamic> _pending(Map<String, dynamic> d) => (d['attempts'] as List)
      .where((a) => !(d['synced'] as List).contains(a['id']))
      .toList();
  Future<int> pendingCount() => store.access((d) => _pending(d).length);
  Future<bool> _isLocal(String id) =>
      store.access((d) => (d['sessions'] as Map).containsKey(id));
  Future<T?> _cached<T>(String key, AccountSnapshotCodec<T> codec) =>
      store.access((d) {
        final raw = (d['cache'] as Map)[key];
        return raw == null ? null : codec.decode(raw);
      });
  Future<void> _save<T>(String key, T value, AccountSnapshotCodec<T> codec) =>
      store.access((d) {
        (d['cache'] as Map)[key] = codec.encode(value);
      }, save: true);

  Future<T> _read<T>(
    String key,
    AccountSnapshotCodec<T> codec,
    Future<T> Function() remote,
    Future<T> Function()? fallback,
  ) async {
    store.checkOwner();
    if (!isOffline()) {
      try {
        final value = await remote();
        store.checkOwner();
        await _save(key, value, codec);
        return value;
      } catch (_) {
        store.checkOwner();
        if (await _cached(key, codec) == null && fallback == null) rethrow;
      }
    }
    final saved = await _cached(key, codec);
    if (saved != null) return saved;
    if (fallback != null) return fallback();
    throw StateError(
      'Sambungkan Internet sekali untuk menyediakan data akaun offline.',
    );
  }

  @override
  Future<List<StudyTopic>> fetchTopics() => _read(
    'topics',
    topicsCodec,
    backend.topics.fetchTopics,
    local.fetchTopics,
  );
  @override
  Future<QuizSession> startQuiz({
    required String topicId,
    required QuizMode mode,
    required int questionCount,
  }) async {
    store.checkOwner();
    final session = await (isOffline() ? local : backend.quiz).startQuiz(
      topicId: topicId,
      mode: mode,
      questionCount: questionCount,
    );
    store.checkOwner();
    return session;
  }

  @override
  Future<QuizSession> startMistakeReview({
    required String topicId,
    required int questionCount,
  }) async {
    store.checkOwner();
    final session = await (isOffline() ? local : backend.quiz)
        .startMistakeReview(topicId: topicId, questionCount: questionCount);
    store.checkOwner();
    return session;
  }

  @override
  Future<QuizSessionValidation> validateQuizSession({
    required String sessionId,
  }) async {
    final result = await (await _isLocal(sessionId) ? local : backend.quiz)
        .validateQuizSession(sessionId: sessionId);
    store.checkOwner();
    return result;
  }

  @override
  Future<QuizSubmission> submitQuiz({
    required String sessionId,
    required QuizSessionSource sessionSource,
    required Map<String, int> selectedAnswers,
    required Duration elapsedTime,
    required bool autoSubmitted,
  }) async {
    // Session origin is durable, never inferred from today's connectivity.
    final result = await (await _isLocal(sessionId) ? local : backend.quiz)
        .submitQuiz(
          sessionId: sessionId,
          sessionSource: sessionSource,
          selectedAnswers: selectedAnswers,
          elapsedTime: elapsedTime,
          autoSubmitted: autoSubmitted,
        );
    store.checkOwner();
    return result;
  }

  @override
  Future<UserProgress?> loadProgress() async {
    // Never publish a newer server baseline while unacknowledged receipts may
    // already exist there. synchronize commits the baseline and receipt together.
    if (await pendingCount() > 0) {
      final cached = await _cached('progress', progressCodec);
      if (cached != null) return cached;
    }
    return _read<UserProgress>('progress', progressCodec, () async {
      final p = await backend.progress.loadProgress();
      if (p == null || p.userId != store.ownerId) {
        throw StateError('Data akaun tidak sepadan.');
      }
      return p;
    }, null);
  }

  Future<void> synchronize() {
    final active = _syncing;
    if (active != null) return active;
    late final Future<void> operation;
    operation = _synchronize().whenComplete(() {
      if (identical(_syncing, operation)) _syncing = null;
    });
    _syncing = operation;
    return operation;
  }

  Future<void> _synchronize() async {
    store.checkOwner();
    if (isOffline()) return;
    final attempts = await store.access(_pending);
    for (final attempt in attempts) {
      store.checkOwner();
      if (isOffline()) return;
      final receipt = await backend.importAttempts([attempt]);
      store.checkOwner();
      if (receipt is! Map || receipt['acceptedCount'] != 1) {
        throw StateError('Sync belum disahkan.');
      }
      final progress = await backend.progress.loadProgress();
      store.checkOwner();
      if (progress == null || progress.userId != store.ownerId) {
        throw StateError('Kemajuan akaun belum disahkan.');
      }
      final topicId = attempt['result']['topicId'] as String;
      final mistakes = await backend.mistakes.fetchMistakeBookTopic(topicId);
      final history = await backend.history.fetchHistory(limit: 100);
      final topics = await backend.topics.fetchTopics();
      final analytics = await backend.analytics.fetchAnalytics();
      store.checkOwner();
      // If the network or disk fails here, retry the original UUID. The server
      // receipt prevents a second credit even if its earlier reply was lost.
      await store.access((d) {
        final synced = d['synced'] as List;
        if (!synced.contains(attempt['id'])) synced.add(attempt['id']);
        (d['cache'] as Map)['progress'] = progressCodec.encode(progress);
        (d['cache'] as Map)['mistake/$topicId'] = mistakeTopicCodec.encode(
          mistakes,
        );
        (d['cache'] as Map)['history'] = historyCodec.encode(history);
        (d['cache'] as Map)['topics'] = topicsCodec.encode(topics);
        (d['cache'] as Map)['analytics'] = analyticsCodec.encode(analytics);
      }, save: true);
    }
  }

  @override
  Future<QuizHistorySnapshot> fetchHistory({int limit = 30}) async {
    final remote = await _read(
      'history',
      historyCodec,
      () => backend.history.fetchHistory(limit: math.max(limit, 100)),
      () => Future.value(
        QuizHistorySnapshot(
          generatedAt: DateTime.now(),
          totalCount: 0,
          attempts: const [],
        ),
      ),
    );
    final localHistory = await local.fetchHistory(limit: 10000);
    final all = {
      for (final a in localHistory.attempts) a.id: a,
      for (final a in remote.attempts) a.id: a,
    };
    final ordered = all.values.toList()
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    final extra = await store.access(
      (d) => _pending(d)
          .where(
            (a) =>
                a['hidden'] != true &&
                a['result']['sessionSource'] == 'standard' &&
                !remote.attempts.any((r) => r.id == a['id']),
          )
          .length,
    );
    return QuizHistorySnapshot(
      generatedAt: remote.generatedAt,
      totalCount: math.max(ordered.length, remote.totalCount + extra),
      attempts: ordered.take(limit).toList(),
    );
  }

  Future<void> _requireOnlineMutation() async {
    store.checkOwner();
    if (isOffline() || await pendingCount() > 0) {
      throw StateError(
        'Sambungkan Internet dan lengkapkan sync sebelum mengubah data akaun.',
      );
    }
  }

  @override
  Future<void> deleteAttempt(String id) async {
    await _requireOnlineMutation();
    await backend.history.deleteAttempt(id);
    await local.deleteAttempt(id);
    await store.access(
      (d) => (d['cache'] as Map).remove('history'),
      save: true,
    );
  }

  @override
  Future<int> clearHistory() async {
    await _requireOnlineMutation();
    final count = await backend.history.clearHistory();
    await local.clearHistory();
    await store.access(
      (d) => (d['cache'] as Map).remove('history'),
      save: true,
    );
    return count;
  }

  @override
  Future<void> clearProgress() async {
    await _requireOnlineMutation();
    await backend.progress.clearProgress();
    store.checkOwner();
    await AccountLearningStore.clearOwner(store.database, store.ownerId);
  }

  @override
  Future<void> saveProgress(UserProgress p) async {
    await _requireOnlineMutation();
    await backend.progress.saveProgress(p);
    store.checkOwner();
  }

  @override
  Future<void> updateProfile({
    required String userId,
    required UserProfileDetails details,
  }) async {
    await _requireOnlineMutation();
    if (userId != store.ownerId) throw StateError('Pemilik profil berubah.');
    await backend.progress.updateProfile(userId: userId, details: details);
    await store.access(
      (d) => (d['cache'] as Map).remove('progress'),
      save: true,
    );
  }

  @override
  Future<MistakeBookTopicDetail> fetchMistakeBookTopic(String topicId) async {
    final saved = await _cached('mistake/$topicId', mistakeTopicCodec);
    final hasPending = await pendingCount() > 0;
    // A local fallback already includes local answers. Applying them again
    // would double incorrect/review counts. Keep the last canonical baseline
    // frozen until import acknowledgement replaces it in one transaction.
    if (saved == null && (isOffline() || hasPending)) {
      return local.fetchMistakeBookTopic(topicId);
    }
    final base = hasPending
        ? saved!
        : await _read(
            'mistake/$topicId',
            mistakeTopicCodec,
            () => backend.mistakes.fetchMistakeBookTopic(topicId),
            () => local.fetchMistakeBookTopic(topicId),
          );
    final pending = await store.access(
      (d) => _pending(d)
          .map((a) => QuizAttempt.fromJson(mapOf(a)))
          .where((a) => a.result.topicId == topicId)
          .toList(),
    );
    final items = {for (final i in base.items) i.questionId: encodeMistake(i)};
    for (final attempt in pending) {
      for (final q in attempt.result.questions) {
        final selected = attempt.result.selectedAnswers[q.id];
        if (selected == null) continue;
        final old = items[q.id];
        final review =
            attempt.result.sessionSource == QuizSessionSource.mistakeReview;
        final time = attempt.completedAt.toIso8601String();
        if (q.isCorrect(selected)) {
          if (review && old != null) {
            items[q.id] = {
              ...old,
              'status': 'mastered',
              'isReviewable': false,
              'reviewCount': (old['reviewCount'] as int) + 1,
              'lastReviewedAt': time,
              'masteredAt': time,
            };
          }
        } else {
          items[q.id] = {
            'questionId': q.id,
            'questionText': q.questionText,
            'options': q.options,
            'selectedOptionIndex': selected,
            'correctOptionIndex': q.correctOptionIndex,
            'explanation': q.explanation,
            'status': 'needsReview',
            'isReviewable': true,
            'incorrectCount': (old?['incorrectCount'] as int? ?? 0) + 1,
            'reviewCount':
                (old?['reviewCount'] as int? ?? 0) + (review ? 1 : 0),
            'firstIncorrectAt': old?['firstIncorrectAt'] ?? time,
            'lastIncorrectAt': time,
            'lastReviewedAt': review ? time : old?['lastReviewedAt'],
            'masteredAt': null,
          };
        }
      }
    }
    final list = items.values.map(decodeMistake).toList();
    return MistakeBookTopicDetail(
      generatedAt: base.generatedAt,
      topicId: base.topicId,
      topicCode: base.topicCode,
      topicTitle: base.topicTitle,
      semester: base.semester,
      sortOrder: base.sortOrder,
      needsReviewCount: list.where((i) => i.needsReview).length,
      masteredCount: list.where((i) => i.isMastered).length,
      reviewableCount: list.where((i) => i.isReviewable).length,
      items: list,
    );
  }

  @override
  Future<MistakeBookSnapshot> fetchMistakeBook() async {
    final saved = await _cached('mistakes', mistakesCodec);
    final base = await pendingCount() > 0
        ? saved ?? await local.fetchMistakeBook()
        : await _read(
            'mistakes',
            mistakesCodec,
            backend.mistakes.fetchMistakeBook,
            local.fetchMistakeBook,
          );
    final topicIds = {
      ...base.topics.map((t) => t.topicId),
      ...await store.access(
        (d) => (d['cache'] as Map).keys
            .where((k) => (k as String).startsWith('mistake/'))
            .map((k) => (k as String).substring(8))
            .toList(),
      ),
      ...await store.access(
        (d) => _pending(d).map((a) => a['result']['topicId'] as String),
      ),
    };
    // Cache details while online so an already-saved book remains reviewable.
    final details = await Future.wait(topicIds.map(fetchMistakeBookTopic));
    final topics = <MistakeBookTopicSummary>[];
    for (final d in details) {
      if (d.isEmpty) continue;
      topics.add(
        MistakeBookTopicSummary(
          topicId: d.topicId,
          topicCode: d.topicCode,
          topicTitle: d.topicTitle,
          semester: d.semester,
          sortOrder: d.sortOrder,
          needsReviewCount: d.needsReviewCount,
          masteredCount: d.masteredCount,
          reviewableCount: d.reviewableCount,
          lastMistakeAt: d.items
              .map((i) => i.lastIncorrectAt)
              .reduce((a, b) => a.isAfter(b) ? a : b),
        ),
      );
    }
    return MistakeBookSnapshot(
      generatedAt: base.generatedAt,
      needsReviewCount: topics.fold(0, (n, t) => n + t.needsReviewCount),
      masteredCount: topics.fold(0, (n, t) => n + t.masteredCount),
      reviewableCount: topics.fold<int>(0, (n, t) => n + t.reviewableCount),
      topics: topics,
    );
  }

  @override
  Future<TopicAnalyticsSnapshot> fetchAnalytics() => _read(
    'analytics',
    analyticsCodec,
    backend.analytics.fetchAnalytics,
    local.fetchAnalytics,
  );
}
