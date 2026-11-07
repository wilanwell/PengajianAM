import '../../domain/entities/topic_performance.dart';

enum TopicAnalyticsStatus { initial, loading, success, failure }

class TopicAnalyticsState {
  const TopicAnalyticsState({
    this.status = TopicAnalyticsStatus.initial,
    this.performances = const [],
    this.selectedSemester = 1,
    this.lastUpdated,
    this.errorMessage,
  }) : assert(selectedSemester >= 1 && selectedSemester <= 3);

  static const List<int> supportedSemesters = [1, 2, 3];

  final TopicAnalyticsStatus status;

  final List<TopicPerformance> performances;

  final int selectedSemester;

  final DateTime? lastUpdated;

  final String? errorMessage;

  String get semesterLabel {
    return 'Semester $selectedSemester';
  }

  List<TopicPerformance> get semesterPerformances {
    return List<TopicPerformance>.unmodifiable(
      performances.where(
        (performance) => performance.semester == selectedSemester,
      ),
    );
  }

  int get totalTopics {
    return semesterPerformances.length;
  }

  int get totalAttempts {
    return semesterPerformances.fold<int>(0, (total, performance) {
      return total + performance.attemptCount;
    });
  }

  int get totalQuestions {
    return semesterPerformances.fold<int>(0, (total, performance) {
      return total + performance.totalQuestions;
    });
  }

  int get totalCorrectAnswers {
    return semesterPerformances.fold<int>(0, (total, performance) {
      return total + performance.totalCorrectAnswers;
    });
  }

  double get overallAverageScore {
    if (totalQuestions == 0) {
      return 0;
    }

    return totalCorrectAnswers / totalQuestions * 100;
  }

  TopicPerformance? get strongestTopic {
    final performances = semesterPerformances;

    if (performances.isEmpty) {
      return null;
    }

    return performances.first;
  }

  TopicPerformance? get weakestTopic {
    final performances = semesterPerformances;

    if (performances.isEmpty) {
      return null;
    }

    return performances.last;
  }

  TopicAnalyticsState copyWith({
    TopicAnalyticsStatus? status,
    List<TopicPerformance>? performances,
    int? selectedSemester,
    DateTime? lastUpdated,
    String? errorMessage,
    bool clearLastUpdated = false,
    bool clearErrorMessage = false,
  }) {
    return TopicAnalyticsState(
      status: status ?? this.status,
      performances: performances ?? this.performances,
      selectedSemester: selectedSemester ?? this.selectedSemester,
      lastUpdated: clearLastUpdated ? null : lastUpdated ?? this.lastUpdated,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}
