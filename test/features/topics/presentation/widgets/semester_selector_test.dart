import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/widgets/semester_selector.dart';

void main() {
  testWidgets('memaparkan tiga semester dan '
      'menghantar pilihan pengguna', (tester) async {
    int? selectedSemester;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SemesterSelector(
            selectedSemester: 1,
            onSemesterSelected: (semester) {
              selectedSemester = semester;
            },
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('topics-semester-selector')), findsOneWidget);

    expect(find.byKey(const Key('topics-semester-option-1')), findsOneWidget);

    expect(find.byKey(const Key('topics-semester-option-2')), findsOneWidget);

    expect(find.byKey(const Key('topics-semester-option-3')), findsOneWidget);

    await tester.tap(find.byKey(const Key('topics-semester-option-3')));

    await tester.pump();

    expect(selectedSemester, 3);
  });
}
