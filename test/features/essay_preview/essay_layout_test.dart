import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_pilots.dart';
import 'package:pengajian_am_stpm_objektif/features/essay_preview/essay_preview_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> open(WidgetTester tester, int semester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.8)),
          child: child!,
        ),
        home: EssayPracticePage(owner: 'preview', semester: semester),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'guide stays readable with large text and keeps instructions optional',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final semantics = tester.ensureSemantics();
      await open(tester, 1);
      expect(tester.takeException(), isNull);
      final start = find.text('Mula latihan');
      await tester.scrollUntilVisible(start, 180);
      await tester.pumpAndSettle();
      final progress = tester.getSemantics(
        find.byType(LinearProgressIndicator),
      );
      expect(progress.label, isNot(contains('LATIHAN SETERUSNYA')));
      await tester.tap(start);
      await tester.pumpAndSettle();
      expect(find.text('Kenal pasti kehendak'), findsOneWidget);
      expect(find.text('Semak').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      semantics.dispose();
    },
  );

  for (final semester in [1, 2, 3]) {
    for (final step in [1, 2, 3]) {
      testWidgets(
        'Semester $semester step $step fits a narrow screen with large text',
        (tester) async {
          final essay = essaysForSemester(semester).first;
          SharedPreferences.setMockInitialValues({
            'essay_preview_v1_${essay.id}': jsonEncode({
              'step': step,
              'focus': essay.correctFocus.toList(),
              'pattern': essay.pattern.index,
              'placements': [
                for (final e in essay.exampleOutline().entries)
                  [e.key, e.value],
              ],
              'attempts': [1, step > 1 ? 1 : 0, step == 3 ? 1 : 0],
              'results': [
                'Tepat pada cubaan pertama',
                step > 1 ? 'Tepat pada cubaan pertama' : null,
                step == 3 ? 'Tepat pada cubaan pertama' : null,
              ],
              'feedback': '',
            }),
          });
          await open(tester, semester);
          final action = find.text(step == 3 ? essay.title : 'Sambung latihan');
          await tester.scrollUntilVisible(
            action,
            180,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.pumpAndSettle();
          await tester.tap(action);
          await tester.pumpAndSettle();
          expect(find.text(essay.prompt), findsOneWidget);
          expect(tester.takeException(), isNull);
          if (step < 3) {
            expect(find.text('Semak').hitTestable(), findsOneWidget);
            // Scroll through every choice, including long group chips.
            for (var n = 0; n < 12; n++) {
              await tester.drag(
                find.byType(ListView).last,
                const Offset(0, -180),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          } else {
            expect(find.text('Hasil latihan'), findsOneWidget);
            final back = find.text('Kembali ke latihan');
            await tester.scrollUntilVisible(
              back,
              200,
              scrollable: find.byType(Scrollable).last,
            );
            expect(tester.takeException(), isNull);
          }
        },
      );
    }
  }
}
