import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_state.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/coordinators/topics_query_coordinator.dart';

void main() {
  group('TopicsQueryCoordinator', () {
    test('updateSearch menghantar nilai carian', () {
      String? receivedValue;

      final coordinator = TopicsQueryCoordinator(
        searchChangedAction: (value) {
          receivedValue = value;
        },
        clearSearchAction: () {},
        semesterChangedAction: (_) {},
        filterChangedAction: (_) {},
      );

      coordinator.updateSearch('perlembagaan');

      expect(receivedValue, 'perlembagaan');
    });

    test('clearSearch menjalankan tindakan '
        'kosongkan carian', () {
      var clearCount = 0;

      final coordinator = TopicsQueryCoordinator(
        searchChangedAction: (_) {},
        clearSearchAction: () {
          clearCount++;
        },
        semesterChangedAction: (_) {},
        filterChangedAction: (_) {},
      );

      coordinator.clearSearch();

      expect(clearCount, 1);
    });

    test('selectSemester menghantar semester '
        'yang dipilih', () {
      int? receivedSemester;

      final coordinator = TopicsQueryCoordinator(
        searchChangedAction: (_) {},
        clearSearchAction: () {},
        semesterChangedAction: (semester) {
          receivedSemester = semester;
        },
        filterChangedAction: (_) {},
      );

      coordinator.selectSemester(3);

      expect(receivedSemester, 3);
    });

    test('selectFilter menghantar filter '
        'yang dipilih', () {
      TopicProgressFilter? receivedFilter;

      final coordinator = TopicsQueryCoordinator(
        searchChangedAction: (_) {},
        clearSearchAction: () {},
        semesterChangedAction: (_) {},
        filterChangedAction: (filter) {
          receivedFilter = filter;
        },
      );

      coordinator.selectFilter(TopicProgressFilter.inProgress);

      expect(receivedFilter, TopicProgressFilter.inProgress);
    });
  });
}
