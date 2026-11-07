import 'package:flutter/material.dart';

import '../../../../app/theme/app_spacing.dart';

class AnalyticsSemesterSelector extends StatelessWidget {
  const AnalyticsSemesterSelector({
    required this.selectedSemester,
    required this.onChanged,
    super.key,
  }) : assert(selectedSemester >= 1 && selectedSemester <= 3);

  final int selectedSemester;

  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      key: const Key('topic-analytics-semester-selector'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Semester', style: textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          width: double.infinity,
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment<int>(
                value: 1,
                label: Text('1', key: Key('topic-analytics-semester-1')),
              ),
              ButtonSegment<int>(
                value: 2,
                label: Text('2', key: Key('topic-analytics-semester-2')),
              ),
              ButtonSegment<int>(
                value: 3,
                label: Text('3', key: Key('topic-analytics-semester-3')),
              ),
            ],
            selected: {selectedSemester},
            onSelectionChanged: (selection) {
              if (selection.isEmpty) {
                return;
              }

              onChanged(selection.first);
            },
          ),
        ),
      ],
    );
  }
}
