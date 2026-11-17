import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';

import '../../analytics/domain/entities/topic_analytics_snapshot.dart';
import '../../analytics/domain/entities/topic_performance.dart';
import '../../analytics/domain/repositories/topic_analytics_repository.dart';
import '../../leaderboard/domain/entities/leaderboard_period.dart';
import '../../leaderboard/domain/entities/leaderboard_preference.dart';
import '../../leaderboard/domain/entities/leaderboard_snapshot.dart';
import '../../leaderboard/domain/repositories/leaderboard_preference_repository.dart';
import '../../leaderboard/domain/repositories/leaderboard_repository.dart';
import '../../mistake_book/domain/entities/mistake_book_question_item.dart';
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
import '../../quiz/domain/entities/quiz_question.dart';
import '../../quiz/domain/entities/quiz_result.dart';
import '../../quiz/domain/entities/quiz_session.dart';
import '../../quiz/domain/entities/quiz_session_question.dart';
import '../../quiz/domain/entities/quiz_session_source.dart';
import '../../quiz/domain/entities/quiz_session_validation.dart';
import '../../quiz/domain/entities/quiz_submission.dart';
import '../../quiz/domain/exceptions/quiz_failure.dart';
import '../../quiz/domain/repositories/quiz_history_repository.dart';
import '../../quiz/domain/repositories/quiz_repository.dart';
import '../../topics/domain/entities/study_topic.dart';
import '../../topics/domain/repositories/topics_repository.dart';
import 'guest_learning_store.dart';

/// Offline learning only. No guest identity is sent to Auth, ranking or Storage.
class GuestLearningRepository
    implements
        QuizRepository,
        QuizHistoryRepository,
        UserProgressRepository,
        TopicsRepository,
        MistakeBookRepository,
        TopicAnalyticsRepository,
        LeaderboardRepository,
        LeaderboardPreferenceRepository {
  GuestLearningRepository(
    this.store, {
    Future<Map<String, dynamic>>? catalog,
    this.awardLocalXp = true,
    this.reviewableQuestionIds,
  }) : _catalog =
           catalog ??
           rootBundle
               .loadString('assets/guest/catalog.json')
               .then((raw) => jsonDecode(raw) as Map<String, dynamic>);
  final GuestLearningStore store;
  final bool awardLocalXp;
  final Future<Set<String>> Function(String topicId)? reviewableQuestionIds;
  final Future<Map<String, dynamic>> _catalog;
  List<QuizAttempt> _attempts(
    Map<String, dynamic> data, {
    bool includeHidden = true,
  }) => (data['attempts'] as List)
      .where((a) => includeHidden || a['hidden'] != true)
      .map((a) => QuizAttempt.fromJson(Map<String, dynamic>.from(a as Map)))
      .toList();
  List<Map<String, dynamic>> _topics(Map<String, dynamic> catalog) =>
      (catalog['topics'] as List)
          .map((t) => Map<String, dynamic>.from(t as Map))
          .toList();
  List<QuizQuestion> _questions(Map<String, dynamic> catalog) =>
      (catalog['questions'] as List)
          .map(
            (q) => QuizQuestion.fromJson(Map<String, dynamic>.from(q as Map)),
          )
          .toList();

  @override
  Future<List<StudyTopic>> fetchTopics() async {
    final catalog = await _catalog;
    return store.access((data) {
      final attempts = _attempts(data, includeHidden: false);
      return _topics(catalog).map((topic) {
        final history = attempts
            .where((a) => a.result.topicId == topic['id'])
            .toList();
        final answered = history
            .expand((a) => a.result.selectedAnswers.keys)
            .toSet();
        final questions = _questions(
          catalog,
        ).where((q) => q.topicId == topic['id']).toList();
        return StudyTopic(
          id: topic['id'],
          code: topic['code'],
          semester: topic['semester'],
          title: topic['title'],
          description: topic['description'],
          questionCount: questions.length,
          completedQuestionCount: questions
              .where((q) => answered.contains(q.id))
              .length,
          lastAttemptAt: history.isEmpty ? null : history.last.completedAt,
        );
      }).toList();
    });
  }

  @override
  Future<QuizSession> startQuiz({
    required String topicId,
    required QuizMode mode,
    required int questionCount,
  }) => _start(topicId, mode, questionCount, QuizSessionSource.standard);
  @override
  Future<QuizSession> startMistakeReview({
    required String topicId,
    required int questionCount,
  }) => _start(
    topicId,
    QuizMode.practice,
    questionCount,
    QuizSessionSource.mistakeReview,
  );

  Future<QuizSession> _start(
    String topicId,
    QuizMode mode,
    int count,
    QuizSessionSource source,
  ) async {
    final catalog = await _catalog;
    final permittedReviewIds = source == QuizSessionSource.mistakeReview
        ? await reviewableQuestionIds?.call(topicId)
        : null;
    return store.writeLearning((data) {
      var questions = _questions(
        catalog,
      ).where((q) => q.topicId == topicId).toList();
      if (source == QuizSessionSource.mistakeReview) {
        final errors =
            permittedReviewIds ??
            _mistakes(
              _attempts(data),
              topicId,
              questions.map((q) => q.id).toSet(),
            ).where((q) => q.isReviewable).map((q) => q.questionId).toSet();
        questions = questions.where((q) => errors.contains(q.id)).toList();
      }
      if (count < 1 || count > questions.length) {
        throw const QuizFailure(
          'Jumlah soalan tidak tersedia untuk latihan ini.',
        );
      }
      questions.shuffle(Random.secure());
      // Retain canonical option order so a future import can validate against
      // the server bank without trusting client scores or answer keys.
      questions = questions.take(count).toList();
      final now = DateTime.now().toUtc();
      final expires = now.add(
        mode == QuizMode.exam
            ? Duration(seconds: count * 90)
            : const Duration(days: 7),
      );
      final id = guestUuid();
      (data['sessions'] as Map)[id] = {
        'id': id,
        'topicId': topicId,
        'mode': mode.name,
        'source': source.serverValue,
        'createdAt': now.toIso8601String(),
        'expiresAt': expires.toIso8601String(),
        'questions': questions.map((q) => q.toJson()).toList(),
      };
      return QuizSession(
        sessionId: id,
        topicId: topicId,
        mode: mode,
        source: source,
        questionCount: count,
        createdAt: now,
        serverTime: now,
        expiresAt: expires,
        hardExpiresAt: expires,
        examDeadlineAt: mode == QuizMode.exam ? expires : null,
        questions: [
          for (var i = 0; i < count; i++)
            QuizSessionQuestion(
              id: questions[i].id,
              topicId: topicId,
              questionText: questions[i].questionText,
              options: questions[i].options,
              questionOrder: i + 1,
            ),
        ],
      );
    });
  }

  @override
  Future<QuizSessionValidation> validateQuizSession({
    required String sessionId,
  }) => store.access((data) {
    final raw = (data['sessions'] as Map)[sessionId] as Map?;
    final now = DateTime.now().toUtc();
    if (raw == null) {
      return QuizSessionValidation(
        sessionId: sessionId,
        status: QuizSessionServerStatus.notFound,
        canResume: false,
        serverTime: now,
      );
    }
    final expiry = DateTime.parse(raw['expiresAt']);
    final status = raw['attempt'] != null
        ? QuizSessionServerStatus.submitted
        : (expiry.isAfter(now)
              ? QuizSessionServerStatus.active
              : QuizSessionServerStatus.expired);
    return QuizSessionValidation(
      sessionId: sessionId,
      status: status,
      canResume: status == QuizSessionServerStatus.active,
      serverTime: now,
      topicId: raw['topicId'],
      mode: quizModeFromRouteValue(raw['mode']),
      source: quizSessionSourceFromServerValue(raw['source']),
      questionCount: (raw['questions'] as List).length,
      createdAt: DateTime.parse(raw['createdAt']),
      expiresAt: expiry,
      submittedAt: raw['submittedAt'] == null
          ? null
          : DateTime.parse(raw['submittedAt']),
    );
  });

  @override
  Future<QuizSubmission> submitQuiz({
    required String sessionId,
    required QuizSessionSource sessionSource,
    required Map<String, int> selectedAnswers,
    required Duration elapsedTime,
    required bool autoSubmitted,
  }) async {
    final catalog = await _catalog;
    return store.writeLearning((data) {
      final raw = (data['sessions'] as Map)[sessionId] as Map?;
      if (raw == null || raw['source'] != sessionSource.serverValue) {
        throw const QuizFailure('Sesi latihan tetamu tidak ditemui.');
      }
      if (raw['attempt'] != null) {
        return _submission(
          QuizAttempt.fromJson(Map<String, dynamic>.from(raw['attempt'])),
        );
      }
      final questions = (raw['questions'] as List)
          .map((q) => QuizQuestion.fromJson(Map<String, dynamic>.from(q)))
          .toList();
      if (selectedAnswers.keys.any((id) => !questions.any((q) => q.id == id)) ||
          questions.any(
            (q) =>
                selectedAnswers[q.id] != null &&
                (selectedAnswers[q.id]! < 0 ||
                    selectedAnswers[q.id]! >= q.options.length),
          )) {
        throw const QuizFailure('Pilihan jawapan tidak sah.');
      }
      final correct = questions
          .where((q) => q.isCorrect(selectedAnswers[q.id]))
          .length;
      final xp = awardLocalXp && sessionSource == QuizSessionSource.standard
          ? correct * 10 +
                (selectedAnswers.length == questions.length ? 20 : 0) +
                (correct == questions.length ? 50 : 0)
          : 0;
      final topic = _topics(
        catalog,
      ).firstWhere((t) => t['id'] == raw['topicId']);
      final now = DateTime.now().toUtc();
      final duration = now.difference(DateTime.parse(raw['createdAt']));
      final result = QuizResult(
        topicId: raw['topicId'],
        topicCode: topic['code'],
        topicTitle: topic['title'],
        mode: quizModeFromRouteValue(raw['mode']),
        sessionSource: sessionSource,
        questions: questions,
        selectedAnswers: Map.from(selectedAnswers),
        correctAnswers: correct,
        answeredQuestions: selectedAnswers.length,
        earnedXp: xp,
        elapsedTime: duration.isNegative ? Duration.zero : duration,
        autoSubmitted: autoSubmitted,
      );
      final attempt = QuizAttempt(
        id: sessionId,
        completedAt: now,
        earnedXp: xp,
        result: result,
      );
      (data['attempts'] as List).add(attempt.toJson());
      raw['attempt'] = attempt.toJson();
      raw['submittedAt'] = now.toIso8601String();
      return _submission(attempt);
    });
  }

  QuizSubmission _submission(QuizAttempt a) => QuizSubmission(
    attemptId: a.id,
    earnedXp: a.earnedXp,
    completedAt: a.completedAt,
    result: a.result,
  );

  @override
  Future<QuizHistorySnapshot> fetchHistory({int limit = 30}) =>
      store.access((data) {
        final attempts = _attempts(data, includeHidden: false)
            .where((a) => a.result.sessionSource == QuizSessionSource.standard)
            .toList()
            .reversed
            .toList();
        return QuizHistorySnapshot(
          generatedAt: DateTime.now(),
          totalCount: attempts.length,
          attempts: attempts.take(limit).toList(),
        );
      });
  @override
  Future<void> deleteAttempt(String attemptId) => store.writeLearning((data) {
    for (final a in data['attempts'] as List) {
      if (a['id'] == attemptId) a['hidden'] = true;
    }
  });
  @override
  Future<int> clearHistory() => store.writeLearning((data) {
    final attempts = data['attempts'] as List;
    final count = attempts
        .where(
          (a) =>
              a['result']['sessionSource'] == 'standard' && a['hidden'] != true,
        )
        .length;
    for (final a in attempts) {
      if (a['result']['sessionSource'] == 'standard') a['hidden'] = true;
    }
    return count;
  });

  @override
  Future<UserProgress?> loadProgress() async {
    final topics = await fetchTopics();
    return store.access((data) {
      final attempts = _attempts(data)
          .where((a) => a.result.sessionSource == QuizSessionSource.standard)
          .toList();
      final now = DateTime.now();
      final weekly = List.filled(7, 0);
      for (final a in attempts) {
        if (now.difference(a.completedAt.toLocal()).inDays < 7) {
          weekly[a.completedAt.toLocal().weekday - 1] +=
              a.result.answeredQuestions;
        }
      }
      final profile = data['profile'] as Map? ?? {};
      return UserProgress(
        userId: 'guest-${data['id']}',
        displayName: profile['displayName'] ?? 'Tetamu',
        email: '',
        semesterLabel: profile['semesterLabel'] ?? 'Semester 1',
        avatarId: profile['avatarId'] ?? 'initials',
        school: profile['school'],
        stpmYear: profile['stpmYear'],
        joinedAt: DateTime.parse(data['createdAt']),
        totalXp: attempts.fold(0, (n, a) => n + a.earnedXp),
        weeklyXp: attempts
            .where((a) => now.difference(a.completedAt).inDays < 7)
            .fold(0, (n, a) => n + a.earnedXp),
        monthlyXp: attempts
            .where(
              (a) =>
                  a.completedAt.toLocal().year == now.year &&
                  a.completedAt.toLocal().month == now.month,
            )
            .fold(0, (n, a) => n + a.earnedXp),
        completedQuizzes: attempts.length,
        totalCorrectAnswers: attempts.fold(
          0,
          (n, a) => n + a.result.correctAnswers,
        ),
        totalQuizQuestions: attempts.fold(
          0,
          (n, a) => n + a.result.totalQuestions,
        ),
        highestScore: attempts.fold(0.0, (n, a) => max(n, a.result.percentage)),
        completedTopics: topics.where((t) => t.isCompleted).length,
        totalTopics: topics.length,
        currentStreakDays: 0,
        bestStreakDays: 0,
        weeklyAnsweredQuestions: weekly,
      );
    });
  }

  @override
  Future<void> saveProgress(UserProgress progress) =>
      updateProfile(userId: progress.userId, details: progress.profileDetails);
  @override
  Future<void> updateProfile({
    required String userId,
    required UserProfileDetails details,
  }) => store.writeLearning((data) {
    if (userId != 'guest-${data['id']}') {
      throw StateError('Identiti tetamu berubah.');
    }
    data['profile'] = {
      'displayName': details.displayName,
      'semesterLabel': details.semesterLabel,
      'avatarId': details.avatarId,
      'school': details.school,
      'stpmYear': details.stpmYear,
    };
  });
  @override
  Future<void> clearProgress() => store.writeLearning((data) {
    data['attempts'] = <dynamic>[];
    data['sessions'] = <String, dynamic>{};
  });

  List<MistakeBookQuestionItem> _mistakes(
    List<QuizAttempt> attempts,
    String topicId,
    Set<String> activeQuestionIds,
  ) {
    final items = <String, MistakeBookQuestionItem>{};
    for (final a in attempts.where((a) => a.result.topicId == topicId)) {
      for (final q in a.result.questions) {
        final selected = a.result.selectedAnswers[q.id];
        if (selected == null) continue;
        final old = items[q.id];
        final review =
            a.result.sessionSource == QuizSessionSource.mistakeReview;
        if (q.isCorrect(selected)) {
          if (!review || old == null) continue;
          items[q.id] = MistakeBookQuestionItem(
            questionId: q.id,
            questionText: q.questionText,
            options: q.options,
            selectedOptionIndex: old.selectedOptionIndex,
            correctOptionIndex: q.correctOptionIndex,
            explanation: q.explanation,
            status: MistakeBookQuestionStatus.mastered,
            incorrectCount: old.incorrectCount,
            reviewCount: old.reviewCount + 1,
            firstIncorrectAt: old.firstIncorrectAt,
            lastIncorrectAt: old.lastIncorrectAt,
            lastReviewedAt: a.completedAt,
            masteredAt: a.completedAt,
          );
        } else {
          items[q.id] = MistakeBookQuestionItem(
            questionId: q.id,
            questionText: q.questionText,
            options: q.options,
            selectedOptionIndex: selected,
            correctOptionIndex: q.correctOptionIndex,
            explanation: q.explanation,
            status: MistakeBookQuestionStatus.needsReview,
            isReviewable: activeQuestionIds.contains(q.id),
            incorrectCount: (old?.incorrectCount ?? 0) + 1,
            reviewCount: (old?.reviewCount ?? 0) + (review ? 1 : 0),
            firstIncorrectAt: old?.firstIncorrectAt ?? a.completedAt,
            lastIncorrectAt: a.completedAt,
            lastReviewedAt: review ? a.completedAt : old?.lastReviewedAt,
            masteredAt: null,
          );
        }
      }
    }
    return items.values.toList();
  }

  @override
  Future<MistakeBookTopicDetail> fetchMistakeBookTopic(String topicId) async {
    final catalog = await _catalog;
    return store.access((data) {
      final topic = _topics(catalog).firstWhere((t) => t['id'] == topicId);
      final activeIds = _questions(
        catalog,
      ).where((q) => q.topicId == topicId).map((q) => q.id).toSet();
      final items = _mistakes(_attempts(data), topicId, activeIds);
      return MistakeBookTopicDetail(
        generatedAt: DateTime.now(),
        topicId: topicId,
        topicCode: topic['code'],
        topicTitle: topic['title'],
        semester: topic['semester'],
        sortOrder: topic['sortOrder'],
        needsReviewCount: items.where((q) => q.needsReview).length,
        reviewableCount: items.where((q) => q.isReviewable).length,
        masteredCount: items.where((q) => q.isMastered).length,
        items: items,
      );
    });
  }

  @override
  Future<MistakeBookSnapshot> fetchMistakeBook() async {
    final catalog = await _catalog;
    final topics = <MistakeBookTopicSummary>[];
    for (final topic in _topics(catalog)) {
      final detail = await fetchMistakeBookTopic(topic['id']);
      if (detail.isEmpty) continue;
      topics.add(
        MistakeBookTopicSummary(
          topicId: detail.topicId,
          topicCode: detail.topicCode,
          topicTitle: detail.topicTitle,
          semester: detail.semester,
          sortOrder: detail.sortOrder,
          needsReviewCount: detail.needsReviewCount,
          reviewableCount: detail.reviewableCount,
          masteredCount: detail.masteredCount,
          lastMistakeAt: detail.items
              .map((q) => q.lastIncorrectAt)
              .reduce((a, b) => a.isAfter(b) ? a : b),
        ),
      );
    }
    return MistakeBookSnapshot(
      generatedAt: DateTime.now(),
      needsReviewCount: topics.fold(0, (n, t) => n + t.needsReviewCount),
      reviewableCount: topics.fold<int>(0, (n, t) => n + t.reviewableCount),
      masteredCount: topics.fold(0, (n, t) => n + t.masteredCount),
      topics: topics,
    );
  }

  @override
  Future<TopicAnalyticsSnapshot> fetchAnalytics() async {
    final catalog = await _catalog;
    return store.access(
      (data) => TopicAnalyticsSnapshot(
        generatedAt: DateTime.now(),
        performances: [
          for (final topic in _topics(catalog))
            _performance(topic, _attempts(data, includeHidden: false)),
        ],
      ),
    );
  }

  TopicPerformance _performance(
    Map<String, dynamic> t,
    List<QuizAttempt> history,
  ) {
    final a = history
        .where(
          (a) =>
              a.result.topicId == t['id'] &&
              a.result.sessionSource == QuizSessionSource.standard,
        )
        .toList();
    return TopicPerformance(
      topicId: t['id'],
      topicCode: t['code'],
      topicTitle: t['title'],
      semester: t['semester'],
      attemptCount: a.length,
      totalQuestions: a.fold(0, (n, a) => n + a.result.totalQuestions),
      totalCorrectAnswers: a.fold(0, (n, a) => n + a.result.correctAnswers),
      bestScore: a.fold(0.0, (n, a) => max(n, a.result.percentage)),
      totalEarnedXp: a.fold(0, (n, a) => n + a.earnedXp),
    );
  }

  @override
  Future<LeaderboardSnapshot> fetchLeaderboard({
    required LeaderboardPeriod period,
    int limit = 100,
  }) async => LeaderboardSnapshot(
    period: period,
    generatedAt: DateTime.now(),
    participantCount: 0,
    entries: const [],
    isParticipating: false,
  );
  @override
  Future<LeaderboardPreference> fetchPreference() async =>
      LeaderboardPreference(
        isOptedIn: false,
        requiredConsentVersion: LeaderboardPreference.fallbackConsentVersion,
        serverTime: DateTime.now(),
      );
  @override
  Future<LeaderboardPreference> updateParticipation({
    required bool optIn,
    required String consentVersion,
  }) => Future.error(StateError('Daftar akaun untuk menyertai ranking.'));
}
