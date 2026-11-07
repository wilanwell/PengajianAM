import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/domain/entities/topic_performance.dart';

void main() {
  test('TopicPerformance menyimpan semester secara eksplisit', () {
    const performance = TopicPerformance(
      topicId: 's3-01',
      topicCode: 'S3-01',
      topicTitle: 'Ekonomi Malaysia',
      semester: 3,
      attemptCount: 2,
      totalQuestions: 20,
      totalCorrectAnswers: 15,
      bestScore: 80,
      totalEarnedXp: 170,
    );

    expect(performance.semester, 3);

    expect(performance.averageScore, 75);
  });
}
