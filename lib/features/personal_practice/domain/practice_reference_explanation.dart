import '../../quiz/domain/entities/quiz_question.dart';

/// Local editorial notes. Never infer a learner's motives or call an AI service.
class PracticeReferenceExplanation {
  const PracticeReferenceExplanation({
    required this.selectedDefinition,
    required this.clue,
    required this.selfCheck,
  });

  final String? selectedDefinition;
  final String clue;
  final String selfCheck;
}

class PracticeReferenceCatalog {
  const PracticeReferenceCatalog._(this._data);
  const PracticeReferenceCatalog.empty() : _data = const {};
  factory PracticeReferenceCatalog.fromJson(Map<String, dynamic> data) {
    if (data['schemaVersion'] != 1 ||
        data['definitions'] is! Map ||
        data['questions'] is! Map) {
      return const PracticeReferenceCatalog.empty();
    }
    return PracticeReferenceCatalog._(data);
  }
  final Map<String, dynamic> _data;

  /// Match the complete content, not just an ID. Stale notes are withheld.
  PracticeReferenceExplanation? forAnswer(QuizQuestion q, String selected) {
    final raw = (_data['questions'] as Map?)?[q.id];
    if (raw is! Map || !q.options.contains(selected)) return null;
    final options = raw['options'];
    if (raw['questionText'] != q.questionText ||
        raw['correctAnswer'] != q.correctAnswerText ||
        raw['explanation'] != q.explanation ||
        options is! List ||
        options.length != q.options.length ||
        List.generate(
          options.length,
          (i) => options[i] == q.options[i],
        ).contains(false)) {
      return null;
    }
    final clue = raw['clue'], check = raw['selfCheck'];
    final definition = (_data['definitions'] as Map?)?[selected];
    if (clue is! String ||
        clue.trim().isEmpty ||
        check is! String ||
        check.trim().isEmpty ||
        definition is! String ||
        definition.trim().isEmpty) {
      return null;
    }
    return PracticeReferenceExplanation(
      selectedDefinition: selected == q.correctAnswerText ? null : definition,
      clue: clue,
      selfCheck: check,
    );
  }
}
