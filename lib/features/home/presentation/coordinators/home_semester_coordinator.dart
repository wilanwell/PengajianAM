import '../../../topics/domain/entities/study_topic.dart';

class HomeSemesterCoordinator {
  const HomeSemesterCoordinator();

  int resolveSemester(String semesterLabel) {
    final normalizedLabel = semesterLabel.trim();

    final match = RegExp(
      r'^Semester\s+([1-3])$',
      caseSensitive: false,
    ).firstMatch(normalizedLabel);

    if (match == null) {
      throw const FormatException('Label semester pengguna tidak sah.');
    }

    return int.parse(match.group(1)!);
  }

  List<StudyTopic> topicsForSemester({
    required List<StudyTopic> topics,
    required int semester,
  }) {
    if (semester < 1 || semester > 3) {
      throw RangeError.range(semester, 1, 3, 'semester');
    }

    return List<StudyTopic>.unmodifiable(
      topics.where((topic) => topic.semester == semester),
    );
  }

  StudyTopic? resolveCurrentTopic(List<StudyTopic> topics) {
    if (topics.isEmpty) {
      return null;
    }

    final attemptedIncompleteTopics = topics
        .where((topic) => !topic.isCompleted && topic.lastAttemptAt != null)
        .toList();

    attemptedIncompleteTopics.sort((first, second) {
      return second.lastAttemptAt!.compareTo(first.lastAttemptAt!);
    });

    if (attemptedIncompleteTopics.isNotEmpty) {
      return attemptedIncompleteTopics.first;
    }

    for (final topic in topics) {
      if (!topic.isCompleted) {
        return topic;
      }
    }

    final attemptedTopics = topics
        .where((topic) => topic.lastAttemptAt != null)
        .toList();

    attemptedTopics.sort((first, second) {
      return second.lastAttemptAt!.compareTo(first.lastAttemptAt!);
    });

    if (attemptedTopics.isNotEmpty) {
      return attemptedTopics.first;
    }

    return topics.first;
  }
}
