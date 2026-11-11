import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/data/abk_practice_catalog.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/domain/practice_reference_explanation.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/presentation/practice_answer_review.dart';
import 'personal_practice_test.dart' show loadCatalog, loadJson;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final catalog = loadCatalog();
  final q = catalog.questions.values.firstWhere(
    (q) =>
        q.correctAnswerText == 'Graf bar komponen' &&
        q.options.contains('Graf bar kompaun'),
  );
  const selected = 'Graf bar kompaun';

  test(
    'all 140 bundled questions cover all 560 choices without network',
    () async {
      final packaged = await AbkPracticeCatalog.load();
      expect(packaged.questions.length, 140);
      var wrong = 0, correct = 0;
      for (final question in packaged.questions.values) {
        for (final answer in question.options.reversed) {
          final notes = packaged.references.forAnswer(question, answer);
          expect(notes, isNotNull, reason: '${question.id}: $answer');
          expect(notes!.clue, isNotEmpty);
          expect(notes.selfCheck.endsWith('?'), isTrue);
          if (answer == question.correctAnswerText) {
            correct++;
            expect(notes.selectedDefinition, isNull);
          } else {
            wrong++;
            expect(notes.selectedDefinition, isNotEmpty);
          }
        }
      }
      expect(wrong, 420);
      expect(correct, 140);
    },
  );

  test(
    'stale question, key, option order or explanation cannot get old notes',
    () {
      for (final changed in [
        q.copyWith(questionText: '${q.questionText} Updated'),
        q.copyWith(correctOptionIndex: (q.correctOptionIndex + 1) % 4),
        q.copyWith(
          options: q.options.reversed.toList(),
          correctOptionIndex: 3 - q.correctOptionIndex,
        ),
        q.copyWith(explanation: 'Revised explanation'),
        q.copyWith(id: 'unknown'),
      ]) {
        expect(catalog.references.forAnswer(changed, selected), isNull);
      }
      expect(catalog.references.forAnswer(q, 'Not an option'), isNull);
    },
  );

  test(
    'malformed optional notes leave original question explanation available',
    () {
      for (final data in <Map<String, dynamic>>[
        {},
        {'schemaVersion': 99},
        {'schemaVersion': 1, 'definitions': [], 'questions': {}},
        {
          'schemaVersion': 1,
          'definitions': {},
          'questions': {q.id: 'invalid'},
        },
      ]) {
        expect(
          PracticeReferenceCatalog.fromJson(data).forAnswer(q, selected),
          isNull,
        );
      }
      final data = loadJson('assets/personal_practice/abk_explanations.json');
      (data['questions'] as Map)[q.id]['clue'] = '';
      expect(
        PracticeReferenceCatalog.fromJson(data).forAnswer(q, selected),
        isNull,
      );
      expect(q.explanation, isNotEmpty);
    },
  );

  const capture = bool.fromEnvironment('PRACTICE_CAPTURE');
  setUpAll(() async {
    if (!capture) return;
    final loader = FontLoader('Roboto')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File(
              'C:/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
            ).readAsBytesSync(),
          ),
        ),
      );
    await loader.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File(
              'C:/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
            ).readAsBytesSync(),
          ),
        ),
      );
    await icons.load();
  });

  Future<void> mount(
    WidgetTester tester, {
    bool correct = false,
    bool fallback = false,
    double scale = 1,
  }) async {
    tester.view.physicalSize = Size(
      scale == 1 ? 432 : 320,
      scale == 1 ? 960 : 640,
    );
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final answer = correct ? q.correctAnswerText : selected;
    await tester.pumpWidget(
      MaterialApp(
        theme: capture
            ? AppTheme.light.copyWith(
                textTheme: AppTheme.light.textTheme.apply(fontFamily: 'Roboto'),
              )
            : AppTheme.light,
        home: Scaffold(
          appBar: AppBar(title: const Text('Semakan Latihan')),
          body: RepaintBoundary(
            key: const Key('capture'),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                PracticeAnswerReview(
                  question: q,
                  selectedAnswer: answer,
                  reference: fallback
                      ? null
                      : catalog.references.forAnswer(q, answer),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'incorrect review opens reference and uses saved shuffled answer text',
    (tester) async {
      await mount(tester);
      expect(find.text('Jawapan anda: $selected'), findsOneWidget);
      expect(
        find.text('Jawapan betul: ${q.correctAnswerText}'),
        findsOneWidget,
      );
      expect(find.text('Mengapa jawapan betul itu sesuai?'), findsOneWidget);
      expect(find.textContaining('rujukan'), findsNothing);
      expect(find.text('Mengapa pilihan anda kurang sesuai?'), findsOneWidget);
      expect(find.text('Petunjuk utama'), findsOneWidget);
      expect(find.text('Semak pemahaman'), findsOneWidget);
      expect(find.text(q.explanation), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Semak pemahaman'), 250);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (capture) {
        await tester.runAsync(() async {
          final boundary = tester.renderObject<RenderRepaintBoundary>(
            find.byKey(const Key('capture')),
          );
          final image = await boundary.toImage(pixelRatio: 2);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final file = File(
            'build/release-checks/practice-reference-review.png',
          );
          await file.parent.create(recursive: true);
          await file.writeAsBytes(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    },
  );

  testWidgets('correct answer can expand notes without suggesting an error', (
    tester,
  ) async {
    await mount(tester, correct: true);
    expect(find.text('Mengapa pilihan anda kurang sesuai?'), findsNothing);
    // The answer is not repeated as a separate "correct answer" line.
    expect(find.text('Jawapan anda betul.'), findsOneWidget);
    expect(find.textContaining('Jawapan betul:'), findsNothing);
    await tester.scrollUntilVisible(find.text('Penerangan'), 200);
    await tester.tap(find.text('Penerangan'));
    await tester.pumpAndSettle();
    expect(find.text('Mengapa jawapan anda betul?'), findsOneWidget);
    expect(find.text('Petunjuk utama'), findsOneWidget);
    expect(find.text('Mengapa pilihan anda kurang sesuai?'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'missing notes retain original explanation without invented detail',
    (tester) async {
      await mount(tester, fallback: true);
      expect(find.text(q.explanation), findsOneWidget);
      expect(find.text('Petunjuk utama'), findsNothing);
      expect(find.text('Mengapa pilihan anda kurang sesuai?'), findsNothing);
    },
  );

  testWidgets(
    '320px screen and 200 percent text remain scrollable without overflow',
    (tester) async {
      await mount(tester, scale: 2);
      await tester.scrollUntilVisible(
        find.text('Semak pemahaman'),
        300,
        maxScrolls: 60,
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Semak pemahaman'), findsOneWidget);
    },
  );
}
