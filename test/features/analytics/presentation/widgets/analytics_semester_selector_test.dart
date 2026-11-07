import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/presentation/widgets/analytics_semester_selector.dart';

void main() {
  testWidgets('memaparkan Semester 1 hingga 3', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalyticsSemesterSelector(
            selectedSemester: 1,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    expect(
      find.byKey(const Key('topic-analytics-semester-selector')),
      findsOneWidget,
    );

    expect(find.byKey(const Key('topic-analytics-semester-1')), findsOneWidget);

    expect(find.byKey(const Key('topic-analytics-semester-2')), findsOneWidget);

    expect(find.byKey(const Key('topic-analytics-semester-3')), findsOneWidget);
  });

  testWidgets('menghantar semester baharu apabila dipilih', (tester) async {
    int? selectedSemester;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalyticsSemesterSelector(
            selectedSemester: 1,
            onChanged: (semester) {
              selectedSemester = semester;
            },
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('topic-analytics-semester-3')));

    await tester.pump();

    expect(selectedSemester, 3);
  });

  testWidgets('memaparkan semester yang sedang dipilih', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AnalyticsSemesterSelector(
            selectedSemester: 3,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    final segmentedButton = tester.widget<SegmentedButton<int>>(
      find.byType(SegmentedButton<int>),
    );

    expect(segmentedButton.selected, {3});
  });
}
