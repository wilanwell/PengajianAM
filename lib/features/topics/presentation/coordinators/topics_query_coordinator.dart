import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/topics_controller.dart';
import '../controllers/topics_state.dart';

typedef TopicsSearchChangedAction = void Function(String value);

typedef TopicsClearSearchAction = void Function();

typedef TopicsSemesterChangedAction = void Function(int semester);

typedef TopicsFilterChangedAction = void Function(TopicProgressFilter filter);

final topicsQueryCoordinatorProvider = Provider<TopicsQueryCoordinator>((ref) {
  return TopicsQueryCoordinator(
    searchChangedAction: (value) {
      ref.read(topicsControllerProvider.notifier).searchChanged(value);
    },
    clearSearchAction: () {
      ref.read(topicsControllerProvider.notifier).clearSearch();
    },
    semesterChangedAction: (semester) {
      ref.read(topicsControllerProvider.notifier).semesterChanged(semester);
    },
    filterChangedAction: (filter) {
      ref.read(topicsControllerProvider.notifier).filterChanged(filter);
    },
  );
});

class TopicsQueryCoordinator {
  const TopicsQueryCoordinator({
    required this.searchChangedAction,
    required this.clearSearchAction,
    required this.semesterChangedAction,
    required this.filterChangedAction,
  });

  final TopicsSearchChangedAction searchChangedAction;

  final TopicsClearSearchAction clearSearchAction;

  final TopicsSemesterChangedAction semesterChangedAction;

  final TopicsFilterChangedAction filterChangedAction;

  void updateSearch(String value) {
    searchChangedAction(value);
  }

  void clearSearch() {
    clearSearchAction();
  }

  void selectSemester(int semester) {
    semesterChangedAction(semester);
  }

  void selectFilter(TopicProgressFilter filter) {
    filterChangedAction(filter);
  }
}
