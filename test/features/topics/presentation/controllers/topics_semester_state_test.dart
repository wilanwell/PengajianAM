import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/entities/study_topic.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_state.dart';

void main() {
  group('TopicsState semester filtering', () {
    test('Semester 1 menjadi default', () {
      final state = TopicsState(
        status: TopicsStatus.success,
        topics: _topics(),
      );

      expect(state.selectedSemester, 1);
      expect(state.semesterLabel, 'Semester 1');

      expect(state.semesterTopics.map((topic) => topic.id), ['s1-01', 's1-02']);

      expect(state.totalQuestions, 30);
      expect(state.completedTopics, 1);
    });

    test('Semester 2 hanya mengira data Semester 2', () {
      final state = TopicsState(
        status: TopicsStatus.success,
        topics: _topics(),
        selectedSemester: 2,
      );

      expect(state.semesterLabel, 'Semester 2');

      expect(state.semesterTopics.map((topic) => topic.id), ['s2-01']);

      expect(state.totalQuestions, 20);
      expect(state.completedTopics, 0);
    });

    test('Semester 3 hanya memaparkan topik Semester 3', () {
      final state = TopicsState(
        status: TopicsStatus.success,
        topics: _topics(),
        selectedSemester: 3,
      );

      expect(state.semesterLabel, 'Semester 3');

      expect(state.visibleTopics.map((topic) => topic.id), ['s3-01', 's3-02']);

      expect(state.totalQuestions, 50);
      expect(state.completedTopics, 1);
    });

    test('search hanya dilakukan dalam semester terpilih', () {
      final state = TopicsState(
        status: TopicsStatus.success,
        topics: _topics(),
        selectedSemester: 3,
        searchQuery: 'ekonomi',
      );

      expect(state.visibleTopics.map((topic) => topic.id), ['s3-01']);
    });

    test('progress filter hanya dilakukan dalam semester terpilih', () {
      final state = TopicsState(
        status: TopicsStatus.success,
        topics: _topics(),
        selectedSemester: 3,
        filter: TopicProgressFilter.completed,
      );

      expect(state.visibleTopics.map((topic) => topic.id), ['s3-02']);
    });

    test('copyWith mengekalkan semester apabila tidak ditukar', () {
      final initial = TopicsState(
        status: TopicsStatus.success,
        topics: _topics(),
        selectedSemester: 3,
      );

      final updated = initial.copyWith(searchQuery: 'antarabangsa');

      expect(updated.selectedSemester, 3);
      expect(updated.searchQuery, 'antarabangsa');
    });
  });
}

List<StudyTopic> _topics() {
  return const [
    StudyTopic(
      id: 's1-01',
      code: 'S1-01',
      semester: 1,
      title: 'Negara Berdaulat',
      description: 'Konsep negara.',
      questionCount: 10,
      completedQuestionCount: 0,
    ),
    StudyTopic(
      id: 's1-02',
      code: 'S1-02',
      semester: 1,
      title: 'Perlembagaan',
      description: 'Perlembagaan Malaysia.',
      questionCount: 20,
      completedQuestionCount: 20,
    ),
    StudyTopic(
      id: 's2-01',
      code: 'S2-01',
      semester: 2,
      title: 'Teknologi',
      description: 'Isu teknologi.',
      questionCount: 20,
      completedQuestionCount: 5,
    ),
    StudyTopic(
      id: 's3-01',
      code: 'S3-01',
      semester: 3,
      title: 'Ekonomi Malaysia',
      description: 'Isu ekonomi.',
      questionCount: 20,
      completedQuestionCount: 5,
    ),
    StudyTopic(
      id: 's3-02',
      code: 'S3-02',
      semester: 3,
      title: 'Hubungan Antarabangsa',
      description: 'Malaysia dan masyarakat antarabangsa.',
      questionCount: 30,
      completedQuestionCount: 30,
    ),
  ];
}
