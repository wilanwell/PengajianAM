import '../../quiz/domain/entities/quiz_question.dart';

/// Session lengths a learner can choose; shorter concept pools offer fewer.
const List<int> practiceQuestionCounts = [5, 10, 15];

class PracticeConcept {
  const PracticeConcept({
    required this.id,
    required this.title,
    required this.summary,
    required this.cues,
  });
  final String id;
  final String title;
  final String summary;
  final List<String> cues;
}

class PracticeEvidence {
  const PracticeEvidence({
    required this.questionId,
    required this.conceptId,
    required this.incorrectCount,
    this.selectedAnswer,
    this.correctAnswer,
  });
  final String questionId;
  final String conceptId;
  final int incorrectCount;
  final String? selectedAnswer;
  final String? correctAnswer;
}

class PracticePlan {
  const PracticePlan({
    required this.concept,
    required this.evidence,
    required this.questionIds,
  });
  final PracticeConcept? concept;
  final List<PracticeEvidence> evidence;
  final List<String> questionIds;
  bool get isInitialSuggestion => evidence.length < 3;
  String? get confusionNote {
    final pairs = <(String, String), int>{};
    for (final e in evidence) {
      final selected = e.selectedAnswer;
      final correct = e.correctAnswer;
      if (selected != null && correct != null) {
        final key = (selected, correct);
        pairs[key] = (pairs[key] ?? 0) + 1;
      }
    }
    if (pairs.isEmpty) return null;
    final sorted = pairs.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final pair = sorted.first;
    if (pair.value < 2) return null;
    return 'Dalam ${pair.value} soalan, anda memilih ${pair.key.$1.toLowerCase()}. '
        'Jawapan yang sesuai dalam pilihan ialah ${pair.key.$2.toLowerCase()}.';
  }
}

/// Independent reinforcement sessions. They never award competitive XP or
/// replace the app's server-scored quiz/history contracts.
class PersonalPracticeSession {
  const PersonalPracticeSession({
    required this.id,
    required this.contentVersion,
    required this.createdAt,
    required this.conceptId,
    required this.questionIds,
    required this.optionOrders,
    required this.answers,
    this.currentIndex = 0,
    this.completedAt,
    this.correctCount,
    this.responses = const [],
  });
  final String id;
  final String contentVersion;
  final DateTime createdAt;
  final String? conceptId;
  final List<String> questionIds;
  final Map<String, List<int>> optionOrders;
  final Map<String, int> answers;
  final int currentIndex;
  final DateTime? completedAt;
  final int? correctCount;
  final List<Map<String, dynamic>> responses;
  bool get isCompleted => completedAt != null;

  /// Whether every question in this session still exists in [questions].
  ///
  /// The question bank never edits a question in place: a revision gets a new
  /// ID (for example `-r2`) and the old ID is retired. So a session stays
  /// usable across catalog versions as long as all of its IDs remain, instead
  /// of discarding every session whenever any question in the bank changes.
  bool fitsCatalog(Map<String, QuizQuestion> questions) =>
      questionIds.every(questions.containsKey);
  int get answeredCount => answers.length;
  int get percentage =>
      ((correctCount ?? 0) / questionIds.length * 100).round();

  PersonalPracticeSession copyWith({
    Map<String, int>? answers,
    int? currentIndex,
    DateTime? completedAt,
    int? correctCount,
    List<Map<String, dynamic>>? responses,
  }) => PersonalPracticeSession(
    id: id,
    contentVersion: contentVersion,
    createdAt: createdAt,
    conceptId: conceptId,
    questionIds: questionIds,
    optionOrders: optionOrders,
    answers: answers ?? this.answers,
    currentIndex: currentIndex ?? this.currentIndex,
    completedAt: completedAt ?? this.completedAt,
    correctCount: correctCount ?? this.correctCount,
    responses: responses ?? this.responses,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'contentVersion': contentVersion,
    'createdAt': createdAt.toIso8601String(),
    'conceptId': conceptId,
    'questionIds': questionIds,
    'optionOrders': optionOrders,
    'answers': answers,
    'currentIndex': currentIndex,
    'completedAt': completedAt?.toIso8601String(),
    'correctCount': correctCount,
    'responses': responses,
  };

  factory PersonalPracticeSession.fromJson(Map<String, dynamic> json) {
    final ids = List<String>.from(json['questionIds'] as List);
    final orders = (json['optionOrders'] as Map).map(
      (k, v) => MapEntry(k as String, List<int>.unmodifiable(v as List)),
    );
    final answers = Map<String, int>.from(json['answers'] as Map);
    final index = json['currentIndex'] as int;
    final complete = json['completedAt'] == null
        ? null
        : DateTime.parse(json['completedAt'] as String);
    final score = json['correctCount'] as int?;
    final responses = (json['responses'] as List? ?? [])
        .map((r) => Map<String, dynamic>.from(r as Map))
        .toList();
    if ((json['id'] as String).trim().isEmpty ||
        (json['contentVersion'] as String).trim().isEmpty ||
        !practiceQuestionCounts.contains(ids.length) ||
        ids.toSet().length != ids.length ||
        index < 0 ||
        index >= ids.length ||
        orders.length != ids.length ||
        ids.any(
          (id) =>
              orders[id] == null ||
              orders[id]!.length != 4 ||
              orders[id]!.toSet().length != 4 ||
              orders[id]!.any((i) => i < 0 || i > 3),
        ) ||
        answers.entries.any(
          (e) => !ids.contains(e.key) || e.value < 0 || e.value > 3,
        ) ||
        (complete == null && (score != null || responses.isNotEmpty)) ||
        (complete != null &&
            (score == null ||
                score < 0 ||
                score > ids.length ||
                answers.length != ids.length ||
                responses.length != ids.length ||
                responses.map((r) => r['questionId']).toSet().length !=
                    ids.length ||
                responses.any(
                  (r) =>
                      !ids.contains(r['questionId']) ||
                      r['correct'] is! bool ||
                      r['conceptId'] is! String,
                ) ||
                responses.where((r) => r['correct'] == true).length !=
                    score))) {
      throw const FormatException('Rekod latihan peribadi tidak sah.');
    }
    return PersonalPracticeSession(
      id: json['id'] as String,
      contentVersion: json['contentVersion'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      conceptId: json['conceptId'] as String?,
      questionIds: List.unmodifiable(ids),
      optionOrders: Map.unmodifiable(orders),
      answers: Map.unmodifiable(answers),
      currentIndex: index,
      completedAt: complete,
      correctCount: score,
      responses: List.unmodifiable(responses),
    );
  }

  List<String> displayedOptions(QuizQuestion question) =>
      optionOrders[question.id]!
          .map((i) => question.options[i])
          .toList(growable: false);
  bool answerIsCorrect(QuizQuestion question) =>
      answers[question.id] != null &&
      optionOrders[question.id]![answers[question.id]!] ==
          question.correctOptionIndex;
}
