import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/errors/error_reporter.dart';
import '../../quiz/domain/entities/quiz_question.dart';
import '../domain/personal_practice_models.dart';
import '../domain/practice_reference_explanation.dart';

class AbkPracticeCatalog {
  AbkPracticeCatalog({
    required this.version,
    required this.concepts,
    required this.questions,
    required this.conceptByQuestion,
    this.references = const PracticeReferenceCatalog.empty(),
  });
  final String version;
  final Map<String, PracticeConcept> concepts;
  final Map<String, QuizQuestion> questions;
  final Map<String, String> conceptByQuestion;
  final PracticeReferenceCatalog references;

  static Future<AbkPracticeCatalog> load() async {
    final data = await Future.wait([
      rootBundle.loadString('assets/personal_practice/abk_metadata.json'),
      rootBundle.loadString('assets/guest/catalog.json'),
    ]);
    // Extra notes must not prevent a learner opening an otherwise valid catalog.
    Map<String, dynamic>? referenceData;
    try {
      referenceData =
          jsonDecode(
                await rootBundle.loadString(
                  'assets/personal_practice/abk_explanations.json',
                ),
              )
              as Map<String, dynamic>;
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      referenceData = null;
    }
    return AbkPracticeCatalog.fromJson(
      jsonDecode(data[0]) as Map<String, dynamic>,
      jsonDecode(data[1]) as Map<String, dynamic>,
      referenceData: referenceData,
    );
  }

  factory AbkPracticeCatalog.fromJson(
    Map<String, dynamic> metadata,
    Map<String, dynamic> bank, {
    Map<String, dynamic>? referenceData,
  }) {
    if (metadata['schemaVersion'] != 1 ||
        metadata['topicId'] != 'topic-s2-01') {
      throw const FormatException('Metadata latihan tidak sah.');
    }
    final concepts = <String, PracticeConcept>{};
    for (final raw in metadata['concepts'] as List) {
      final c = Map<String, dynamic>.from(raw as Map);
      final id = c['id'] as String;
      if (concepts.containsKey(id)) {
        throw const FormatException('Konsep berulang.');
      }
      concepts[id] = PracticeConcept(
        id: id,
        title: c['title'] as String,
        summary: c['summary'] as String,
        cues: List<String>.unmodifiable(c['cues'] as List),
      );
    }
    final tags = Map<String, dynamic>.from(metadata['questions'] as Map);
    // Topic questions outside media identification (e.g. calculations) are
    // listed explicitly, so an untagged new question still fails loudly.
    final excluded = Set<String>.from(
      metadata['excludedQuestionIds'] as List? ?? const [],
    );
    if (excluded.any(tags.containsKey)) {
      throw const FormatException('Soalan dikecualikan masih bertag.');
    }
    final questions = <String, QuizQuestion>{};
    final family = <String, String>{};
    for (final raw in bank['questions'] as List) {
      final q = QuizQuestion.fromJson(Map<String, dynamic>.from(raw as Map));
      if (q.topicId != 'topic-s2-01' || excluded.contains(q.id)) continue;
      final tag = tags[q.id] as Map?;
      final conceptId = tag?['conceptId'] as String?;
      if (conceptId == null ||
          !concepts.containsKey(conceptId) ||
          questions.containsKey(q.id) ||
          q.options.length != 4 ||
          q.options.toSet().length != 4 ||
          q.explanation.trim().isEmpty) {
        throw const FormatException('Soalan dan tag latihan tidak sepadan.');
      }
      questions[q.id] = q;
      family[q.id] = conceptId;
    }
    if (questions.length != tags.length ||
        questions.length != 140 ||
        concepts.length != 7) {
      throw const FormatException('Katalog latihan ABK tidak lengkap.');
    }
    return AbkPracticeCatalog(
      version: metadata['contentVersion'] as String,
      concepts: Map.unmodifiable(concepts),
      questions: Map.unmodifiable(questions),
      conceptByQuestion: Map.unmodifiable(family),
      references: referenceData == null
          ? const PracticeReferenceCatalog.empty()
          : PracticeReferenceCatalog.fromJson(referenceData),
    );
  }
}
