import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/coordinators/home_semester_coordinator.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/entities/study_topic.dart';

void main() {
  const coordinator = HomeSemesterCoordinator();

  group('HomeSemesterCoordinator', () {
    test('resolveSemester membaca Semester 1 hingga 3', () {
      expect(coordinator.resolveSemester('Semester 1'), 1);

      expect(coordinator.resolveSemester('Semester 2'), 2);

      expect(coordinator.resolveSemester('Semester 3'), 3);
    });

    test('resolveSemester menolak label tidak sah', () {
      expect(
        () => coordinator.resolveSemester('Semester 4'),
        throwsA(isA<FormatException>()),
      );

      expect(
        () => coordinator.resolveSemester('Semester'),
        throwsA(isA<FormatException>()),
      );
    });

    test('topicsForSemester hanya mengembalikan '
        'topik semester dipilih', () {
      final topics = coordinator.topicsForSemester(
        topics: _topics(),
        semester: 3,
      );

      expect(topics.map((topic) => topic.id), ['s3-01', 's3-02']);
    });

    test('resolveCurrentTopic mengutamakan '
        'attempt belum selesai paling terkini', () {
      final topics = coordinator.topicsForSemester(
        topics: _topics(),
        semester: 3,
      );

      final currentTopic = coordinator.resolveCurrentTopic(topics);

      expect(currentTopic?.id, 's3-02');
    });

    test('resolveCurrentTopic mengembalikan null '
        'apabila semester tiada topik', () {
      expect(coordinator.resolveCurrentTopic(const []), isNull);
    });
  });
}

List<StudyTopic> _topics() {
  return [
    const StudyTopic(
      id: 's1-01',
      code: 'S1-01',
      semester: 1,
      title: 'Negara Berdaulat',
      description: 'Konsep negara.',
      questionCount: 20,
      completedQuestionCount: 0,
    ),
    StudyTopic(
      id: 's3-01',
      code: 'S3-01',
      semester: 3,
      title: 'Ekonomi Malaysia',
      description: 'Isu ekonomi Malaysia.',
      questionCount: 20,
      completedQuestionCount: 5,
      lastAttemptAt: DateTime.utc(2026, 8, 10, 10),
    ),
    StudyTopic(
      id: 's3-02',
      code: 'S3-02',
      semester: 3,
      title: 'Hubungan Antarabangsa',
      description: 'Malaysia dan masyarakat antarabangsa.',
      questionCount: 20,
      completedQuestionCount: 10,
      lastAttemptAt: DateTime.utc(2026, 8, 11, 10),
    ),
  ];
}
