import '../../analytics/domain/entities/topic_analytics_snapshot.dart';
import '../../analytics/domain/entities/topic_performance.dart';
import '../../mistake_book/domain/entities/mistake_book_question_item.dart';
import '../../mistake_book/domain/entities/mistake_book_snapshot.dart';
import '../../mistake_book/domain/entities/mistake_book_topic_detail.dart';
import '../../mistake_book/domain/entities/mistake_book_topic_summary.dart';
import '../../progress/domain/entities/user_progress.dart';
import '../../quiz/domain/entities/quiz_attempt.dart';
import '../../quiz/domain/entities/quiz_history_snapshot.dart';
import '../../topics/domain/entities/study_topic.dart';

Map<String, dynamic> mapOf(dynamic value) =>
    Map<String, dynamic>.from(value as Map);
DateTime dateOf(dynamic value) => DateTime.parse(value as String);
DateTime? nullableDate(dynamic value) => value == null ? null : dateOf(value);

class AccountSnapshotCodec<T> {
  const AccountSnapshotCodec(this.encode, this.decode);
  final Object Function(T) encode;
  final T Function(dynamic) decode;
}

final progressCodec = AccountSnapshotCodec<UserProgress>(
  (v) => v.toJson(),
  (v) => UserProgress.fromJson(mapOf(v)),
);
final topicsCodec = AccountSnapshotCodec<List<StudyTopic>>(
  (v) => [
    for (final t in v)
      {
        'id': t.id,
        'code': t.code,
        'semester': t.semester,
        'title': t.title,
        'description': t.description,
        'questionCount': t.questionCount,
        'completedQuestionCount': t.completedQuestionCount,
        'lastAttemptAt': t.lastAttemptAt?.toIso8601String(),
      },
  ],
  (v) => [
    for (final t in v as List)
      StudyTopic(
        id: t['id'],
        code: t['code'],
        semester: t['semester'],
        title: t['title'],
        description: t['description'],
        questionCount: t['questionCount'],
        completedQuestionCount: t['completedQuestionCount'],
        lastAttemptAt: nullableDate(t['lastAttemptAt']),
      ),
  ],
);
final historyCodec = AccountSnapshotCodec<QuizHistorySnapshot>(
  (v) => {
    'generatedAt': v.generatedAt.toIso8601String(),
    'totalCount': v.totalCount,
    'attempts': [for (final a in v.attempts) a.toJson()],
  },
  (v) => QuizHistorySnapshot(
    generatedAt: dateOf(v['generatedAt']),
    totalCount: v['totalCount'],
    attempts: [for (final a in v['attempts']) QuizAttempt.fromJson(mapOf(a))],
  ),
);

Map<String, dynamic> encodeMistake(MistakeBookQuestionItem i) => {
  'questionId': i.questionId,
  'questionText': i.questionText,
  'options': i.options,
  'selectedOptionIndex': i.selectedOptionIndex,
  'correctOptionIndex': i.correctOptionIndex,
  'explanation': i.explanation,
  'status': i.status.name,
  'incorrectCount': i.incorrectCount,
  'reviewCount': i.reviewCount,
  'firstIncorrectAt': i.firstIncorrectAt.toIso8601String(),
  'lastIncorrectAt': i.lastIncorrectAt.toIso8601String(),
  'lastReviewedAt': i.lastReviewedAt?.toIso8601String(),
  'masteredAt': i.masteredAt?.toIso8601String(),
  'isReviewable': i.isReviewable,
};
MistakeBookQuestionItem decodeMistake(dynamic i) => MistakeBookQuestionItem(
  questionId: i['questionId'],
  questionText: i['questionText'],
  options: List<String>.from(i['options']),
  selectedOptionIndex: i['selectedOptionIndex'],
  correctOptionIndex: i['correctOptionIndex'],
  explanation: i['explanation'],
  status: MistakeBookQuestionStatus.values.byName(i['status']),
  incorrectCount: i['incorrectCount'],
  reviewCount: i['reviewCount'],
  firstIncorrectAt: dateOf(i['firstIncorrectAt']),
  lastIncorrectAt: dateOf(i['lastIncorrectAt']),
  lastReviewedAt: nullableDate(i['lastReviewedAt']),
  masteredAt: nullableDate(i['masteredAt']),
  isReviewable: i['isReviewable'],
);
final mistakeTopicCodec = AccountSnapshotCodec<MistakeBookTopicDetail>(
  (v) => {
    'generatedAt': v.generatedAt.toIso8601String(),
    'topicId': v.topicId,
    'topicCode': v.topicCode,
    'topicTitle': v.topicTitle,
    'semester': v.semester,
    'sortOrder': v.sortOrder,
    'needsReviewCount': v.needsReviewCount,
    'masteredCount': v.masteredCount,
    'reviewableCount': v.reviewableCount,
    'items': [for (final i in v.items) encodeMistake(i)],
  },
  (v) => MistakeBookTopicDetail(
    generatedAt: dateOf(v['generatedAt']),
    topicId: v['topicId'],
    topicCode: v['topicCode'],
    topicTitle: v['topicTitle'],
    semester: v['semester'],
    sortOrder: v['sortOrder'],
    needsReviewCount: v['needsReviewCount'],
    masteredCount: v['masteredCount'],
    reviewableCount: v['reviewableCount'],
    items: [for (final i in v['items']) decodeMistake(i)],
  ),
);
final mistakesCodec = AccountSnapshotCodec<MistakeBookSnapshot>(
  (v) => {
    'generatedAt': v.generatedAt.toIso8601String(),
    'needsReviewCount': v.needsReviewCount,
    'masteredCount': v.masteredCount,
    'reviewableCount': v.reviewableCount,
    'topics': [
      for (final t in v.topics)
        {
          'topicId': t.topicId,
          'topicCode': t.topicCode,
          'topicTitle': t.topicTitle,
          'semester': t.semester,
          'sortOrder': t.sortOrder,
          'needsReviewCount': t.needsReviewCount,
          'masteredCount': t.masteredCount,
          'reviewableCount': t.reviewableCount,
          'lastMistakeAt': t.lastMistakeAt.toIso8601String(),
        },
    ],
  },
  (v) => MistakeBookSnapshot(
    generatedAt: dateOf(v['generatedAt']),
    needsReviewCount: v['needsReviewCount'],
    masteredCount: v['masteredCount'],
    reviewableCount: v['reviewableCount'],
    topics: [
      for (final t in v['topics'])
        MistakeBookTopicSummary(
          topicId: t['topicId'],
          topicCode: t['topicCode'],
          topicTitle: t['topicTitle'],
          semester: t['semester'],
          sortOrder: t['sortOrder'],
          needsReviewCount: t['needsReviewCount'],
          masteredCount: t['masteredCount'],
          reviewableCount: t['reviewableCount'],
          lastMistakeAt: dateOf(t['lastMistakeAt']),
        ),
    ],
  ),
);
final analyticsCodec = AccountSnapshotCodec<TopicAnalyticsSnapshot>(
  (v) => {
    'generatedAt': v.generatedAt.toIso8601String(),
    'performances': [
      for (final p in v.performances)
        {
          'topicId': p.topicId,
          'topicCode': p.topicCode,
          'topicTitle': p.topicTitle,
          'semester': p.semester,
          'attemptCount': p.attemptCount,
          'totalQuestions': p.totalQuestions,
          'totalCorrectAnswers': p.totalCorrectAnswers,
          'bestScore': p.bestScore,
          'totalEarnedXp': p.totalEarnedXp,
        },
    ],
  },
  (v) => TopicAnalyticsSnapshot(
    generatedAt: dateOf(v['generatedAt']),
    performances: [
      for (final p in v['performances'])
        TopicPerformance(
          topicId: p['topicId'],
          topicCode: p['topicCode'],
          topicTitle: p['topicTitle'],
          semester: p['semester'],
          attemptCount: p['attemptCount'],
          totalQuestions: p['totalQuestions'],
          totalCorrectAnswers: p['totalCorrectAnswers'],
          bestScore: (p['bestScore'] as num).toDouble(),
          totalEarnedXp: p['totalEarnedXp'],
        ),
    ],
  ),
);
