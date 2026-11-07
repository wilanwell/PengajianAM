import 'package:flutter/material.dart';

import '../controllers/topics_state.dart';

class SemesterSelector extends StatelessWidget {
  const SemesterSelector({
    required this.selectedSemester,
    required this.onSemesterSelected,
    super.key,
  });

  final int selectedSemester;
  final ValueChanged<int> onSemesterSelected;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      key: const Key('topics-semester-selector'),
      showSelectedIcon: false,
      segments: [
        for (final semester in TopicsState.supportedSemesters)
          ButtonSegment<int>(
            value: semester,
            label: Text(
              '$semester',
              key: Key('topics-semester-option-$semester'),
            ),
          ),
      ],
      selected: {selectedSemester},
      onSelectionChanged: (selection) {
        if (selection.isEmpty) {
          return;
        }

        onSemesterSelected(selection.first);
      },
    );
  }
}
