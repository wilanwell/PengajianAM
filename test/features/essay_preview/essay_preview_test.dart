import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_pilots.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_preview_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('each pilot has a valid example and accepts alternative outlines', () {
    final ids = <String>{};
    final prompts = <String>{};
    for (final semester in [1, 2, 3]) {
      final bank = essaysForSemester(semester);
      expect(bank.length, 18);
      expect(bank.map((e) => e.pattern).toSet(), EssayPattern.values.toSet());
      for (final essay in bank) {
        expect(ids.add(essay.id), isTrue);
        expect(prompts.add(essay.prompt), isTrue);
        expect(essay.focusChoices.toSet().length, 4);
        expect(
          essay.correctFocus.map((i) => essay.focusChoices[i]).toSet(),
          containsAll(essay.groups.where(essay.focusChoices.contains)),
        );
        final answer = essay.exampleOutline();
        expect(answer.length, semester == 3 ? 4 : 5);
        expect(essay.checkOutline(answer), isNull);
        for (final (index, card) in essay.cards.indexed) {
          if (card.reason != null) {
            final swapped = Map.of(answer)
              ..remove(answer.keys.first)
              ..[index] = 0;
            expect(essay.checkOutline(swapped), contains(card.reason!));
          }
        }
        if (essay.pattern == EssayPattern.given) {
          final withoutGiven = Map.of(answer)
            ..removeWhere(
              (index, _) => essay.cards[index].concept == essay.requiredConcept,
            );
          expect(essay.checkOutline(withoutGiven), contains('dinamakan'));
        }
        if (essay.pattern == EssayPattern.split && essay.ideaCount == 5) {
          final otherSplit = <int, int>{};
          for (final g in [0, 1]) {
            for (final card
                in essay.cards.indexed
                    .where((v) => v.$2.group == g)
                    .take(g == 0 ? 3 : 2)) {
              otherSplit[card.$1] = g;
            }
          }
          expect(essay.checkOutline(otherSplit), isNull, reason: essay.id);
        }
        expect(
          essay.checkOutline(Map.of(answer)..remove(answer.keys.first)),
          isNotNull,
        );
      }
    }
    final splitFour = essaysForSemester(
      3,
    ).singleWhere((e) => e.id == 's3-penyeludupan');
    expect(splitFour.checkOutline({0: 0, 2: 0, 4: 1, 6: 1}), isNotNull);
    expect(splitFour.checkOutline({0: 0, 3: 0, 5: 0, 1: 1}), contains('3+1'));
    expect(
      splitFour.checkOutline({0: 0, 3: 0, 1: 1, 4: 1, 6: 1}),
      contains('empat'),
    );
    expect(EssayPattern.values.map((p) => p.labelFor(4)), [
      '4+0',
      '1+3',
      '2+2',
    ]);
    final single = essayPilots[0];
    expect(
      single.checkOutline({0: 0, 4: 0, 2: 0, 3: 0, 5: 0}),
      contains('mengulangi'),
    );
    final given = essayPilots[1];
    expect(
      given.checkOutline({0: 1, 3: 1, 4: 1, 5: 1, 7: 1}),
      contains('dinamakan'),
    );
    final split = essayPilots[2];
    expect(split.checkOutline({0: 0, 3: 0, 5: 0, 4: 1, 7: 1}), isNull);
    expect(
      split.checkOutline({0: 1, 3: 0, 5: 0, 4: 1, 7: 1}),
      contains('Punca'),
    );
    expect(split.checkOutline({2: 0}), contains('kesan'));
  });

  testWidgets(
    'first outline submission explains every incorrect card and the split',
    (tester) async {
      final essay = essayPilots[2];
      SharedPreferences.setMockInitialValues({
        'essay_preview_v1_${essay.id}': jsonEncode({
          'step': 2,
          'focus': [0, 2],
          'pattern': essay.pattern.index,
          'placements': [
            [0, 1],
            [2, 1],
            [6, 1],
            [1, 1],
            [4, 1],
          ],
          'attempts': [1, 1, 0],
          'results': [
            'Tepat pada cubaan pertama',
            'Tepat pada cubaan pertama',
            null,
          ],
          'feedback': '',
        }),
      });
      await tester.pumpWidget(
        const MaterialApp(home: EssayPracticePage(owner: 'preview')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sambung latihan'));
      await tester.pumpAndSettle();
      expect(find.text('Bina rangka isi'), findsOneWidget);
      expect(find.textContaining('daripada 3'), findsNothing);
      final submit = find.text('Semak');
      await tester.scrollUntilVisible(
        submit,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Salah').hitTestable(), findsOneWidget);
      final message = tester
          .widget<Text>(
            find.textContaining('Ubah pilihan dan semak sekali lagi.'),
          )
          .data!;
      for (final i in [0, 2, 6]) {
        expect(message, contains(essay.cards[i].text));
      }
      expect(message, contains('0+5'));
      expect(message, isNot(contains(essay.cards[1].text)));
    },
  );

  testWidgets(
    'outline count stays visible while scrolling and tracks every change',
    (tester) async {
      final essay = essayPilots[2];
      SharedPreferences.setMockInitialValues({
        'essay_preview_v1_${essay.id}': jsonEncode({
          'step': 2,
          'focus': [0, 2],
          'pattern': essay.pattern.index,
          'placements': [
            [0, 0],
            [3, 0],
            [4, 1],
          ],
          'attempts': [1, 1, 0],
          'results': [
            'Tepat pada cubaan pertama',
            'Tepat pada cubaan pertama',
            null,
          ],
          'feedback': '',
        }),
      });
      await tester.pumpWidget(
        const MaterialApp(home: EssayPracticePage(owner: 'preview')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sambung latihan'));
      await tester.pumpAndSettle();

      final summary = find.byKey(const Key('essay-outline-selection-summary'));
      expect(find.text('3 / 5 isi dipilih'), findsOneWidget);
      expect(find.text('Pilih 2 lagi'), findsOneWidget);
      expect(
        find.text('${essay.groups[0]}: 2 · ${essay.groups[1]}: 1'),
        findsOneWidget,
      );

      // Scroll to the last card: the count must still be on screen.
      final scroller = find.byType(Scrollable).last;
      final lastCard = find.widgetWithText(Card, essay.cards.last.text);
      await tester.scrollUntilVisible(lastCard, 180, scrollable: scroller);
      expect(summary.hitTestable(), findsOneWidget);

      for (final (index, expected, status) in [
        (5, '4 / 5 isi dipilih', 'Pilih 1 lagi'),
        (7, '5 / 5 isi dipilih', 'Cukup. Tekan Semak.'),
        (1, '6 / 5 isi dipilih', 'Lebih 1. Buang pilihan.'),
      ]) {
        final card = find.widgetWithText(Card, essay.cards[index].text);
        await tester.scrollUntilVisible(card, 180, scrollable: scroller);
        final chip = find.descendant(
          of: card,
          matching: find.widgetWithText(FilterChip, essay.groups[1]),
        );
        await tester.ensureVisible(chip);
        await tester.pumpAndSettle();
        await tester.tap(chip);
        await tester.pumpAndSettle();
        expect(find.text(expected), findsOneWidget);
        expect(find.text(status), findsOneWidget);
        expect(summary.hitTestable(), findsOneWidget);
      }
    },
  );

  testWidgets('a learner can retry, resume, finish and see their own outline', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      for (final e in essaysForSemester(
        2,
      ).where((e) => e.id != essayPilots[2].id))
        'essay_preview_v1_${e.id}': jsonEncode({'step': 3}),
    });
    await tester.pumpWidget(
      const MaterialApp(home: EssayPracticePage(owner: 'preview')),
    );
    Future<void> tap(String label) async {
      if (find.text(label).evaluate().isEmpty) {
        await tester.scrollUntilVisible(
          find.text(label),
          120,
          scrollable: find.byType(Scrollable).last,
        );
      }
      final target = find.text(label).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      if (target.hitTestable().evaluate().isEmpty) {
        await tester.drag(find.byType(ListView).last, const Offset(0, -180));
        await tester.pumpAndSettle();
      }
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    final essay = essayPilots[2];
    await tester.pumpAndSettle();
    await tap('Mulakan esei seterusnya');
    await tap(essay.focusChoices[0]);
    await tap('Semak');
    expect(find.text('Salah').hitTestable(), findsOneWidget);
    expect(find.textContaining('semak sekali lagi'), findsOneWidget);
    await tap(essay.focusChoices[2]);
    expect(find.text('Salah'), findsNothing);
    await tap('Semak');
    expect(find.text('Betul').hitTestable(), findsOneWidget);
    await tap('Langkah seterusnya');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tap('Sambung latihan');
    expect(find.text('Pilih agihan lima isi'), findsOneWidget);
    await tap('2+3 atau 3+2');
    await tap('Semak');
    expect(find.text('Betul').hitTestable(), findsOneWidget);
    await tap('Langkah seterusnya');
    final scroller = find.byType(Scrollable).last;
    for (final index in [0, 1, 3, 4, 5]) {
      final card = find.widgetWithText(Card, essay.cards[index].text);
      await tester.scrollUntilVisible(card, 180, scrollable: scroller);
      final group = essay.groups[essay.cards[index].group!];
      final chip = find.descendant(
        of: card,
        matching: find.widgetWithText(FilterChip, group),
      );
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(
      find.text('Semak'),
      200,
      scrollable: scroller,
    );
    await tap('Semak');
    expect(find.text('Betul').hitTestable(), findsOneWidget);
    await tap('Lihat rangka');
    expect(find.text('Tepat selepas petunjuk'), findsOneWidget);
    expect(find.text('Rangka lima isi anda'), findsOneWidget);
    expect(find.textContaining(essay.cards[5].text), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Anda telah menyelesaikan semua esei Bahagian C.'),
      160,
      scrollable: scroller,
    );
    expect(find.text('Esei seterusnya'), findsNothing);
  });

  for (final semester in [1, 2, 3]) {
    testWidgets(
      'Semester $semester continues into its new bank after the original set',
      (tester) async {
        final essays = essaysForSemester(semester);
        SharedPreferences.setMockInitialValues({
          for (final essay in essays.take(3))
            'essay_preview_v1_${essay.id}': jsonEncode({'step': 3}),
        });
        await tester.pumpWidget(
          MaterialApp(
            home: EssayPracticePage(owner: 'preview', semester: semester),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mulakan esei seterusnya'));
        await tester.pumpAndSettle();
        expect(find.text(essays[3].prompt), findsOneWidget);
      },
    );
    testWidgets(
      'Semester $semester opens its next essay directly and Back returns to its guide',
      (tester) async {
        final essays = essaysForSemester(semester);
        final first = essays.first;
        SharedPreferences.setMockInitialValues({
          'essay_preview_v1_${first.id}': jsonEncode({
            'step': 2,
            'focus': first.correctFocus.toList(),
            'pattern': first.pattern.index,
            'placements': [
              for (final item in first.exampleOutline().entries)
                [item.key, item.value],
            ],
            'attempts': [1, 1, 0],
            'results': [
              'Tepat pada cubaan pertama',
              'Tepat pada cubaan pertama',
              null,
            ],
            'feedback': '',
          }),
        });
        await tester.pumpWidget(
          MaterialApp(
            home: EssayPracticePage(owner: 'preview', semester: semester),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sambung latihan'));
        await tester.pumpAndSettle();
        for (final action in ['Semak', 'Lihat rangka', 'Esei seterusnya']) {
          final button = find.text(action);
          await tester.scrollUntilVisible(
            button,
            220,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.ensureVisible(button);
          await tester.pumpAndSettle();
          if (button.hitTestable().evaluate().isEmpty) {
            await tester.drag(
              find.byType(ListView).last,
              const Offset(0, -200),
            );
            await tester.pumpAndSettle();
          }
          await tester.tap(button);
          await tester.pumpAndSettle();
        }
        expect(find.text(essays[1].prompt), findsOneWidget);
        expect(find.text('Kenal pasti kehendak'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.text('Panduan latihan'), findsOneWidget);
        expect(find.text(first.title), findsOneWidget);
      },
    );
  }

  testWidgets('second incorrect submission still labels the correction Salah', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(
      const MaterialApp(home: EssayPracticePage(owner: 'preview')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mula latihan'));
    await tester.pumpAndSettle();
    final essay = essayPilots.first;
    final wrong = essay.focusChoices.asMap().entries.firstWhere(
      (e) => !essay.correctFocus.contains(e.key),
    );
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Semak'))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text(wrong.value));
    await tester.pumpAndSettle();
    for (int attempt = 0; attempt < 2; attempt++) {
      final submit = find.text('Semak');
      await tester.scrollUntilVisible(
        submit,
        100,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
    }
    expect(find.text('Salah').hitTestable(), findsOneWidget);
    expect(find.textContaining(essayPilots.first.focusReason), findsOneWidget);
    expect(find.text('Betul'), findsNothing);
  });
}
