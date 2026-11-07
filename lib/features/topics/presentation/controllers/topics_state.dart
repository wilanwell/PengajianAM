import '../../domain/entities/study_topic.dart';

enum TopicsStatus { initial, loading, success, failure }

enum TopicProgressFilter { all, notStarted, inProgress, completed }

class TopicsState {
  const TopicsState({
    this.status = TopicsStatus.initial,
    this.topics = const [],
    this.selectedSemester = 1,
    this.searchQuery = '',
    this.filter = TopicProgressFilter.all,
    this.errorMessage,
  }) : assert(
         selectedSemester >= 1 && selectedSemester <= 3,
         'Semester mestilah antara 1 hingga 3.',
       );

  static const supportedSemesters = <int>[1, 2, 3];

  final TopicsStatus status;

  /// Semua topik yang diterima daripada server.
  final List<StudyTopic> topics;

  /// Semester yang sedang dilihat pengguna.
  final int selectedSemester;

  final String searchQuery;

  final TopicProgressFilter filter;

  final String? errorMessage;

  bool get isLoading {
    return status == TopicsStatus.loading;
  }

  String get semesterLabel {
    return 'Semester $selectedSemester';
  }

  List<StudyTopic> get semesterTopics {
    return topics
        .where((topic) => topic.semester == selectedSemester)
        .toList(growable: false);
  }

  int get totalQuestions {
    return semesterTopics.fold<int>(
      0,
      (total, topic) => total + topic.questionCount,
    );
  }

  int get completedTopics {
    return semesterTopics.where((topic) => topic.isCompleted).length;
  }

  List<StudyTopic> get visibleTopics {
    final normalizedQuery = searchQuery.trim().toLowerCase();

    return semesterTopics
        .where((topic) {
          final matchesSearch =
              normalizedQuery.isEmpty ||
              topic.title.toLowerCase().contains(normalizedQuery) ||
              topic.description.toLowerCase().contains(normalizedQuery) ||
              topic.code.toLowerCase().contains(normalizedQuery);

          final matchesFilter = switch (filter) {
            TopicProgressFilter.all => true,
            TopicProgressFilter.notStarted => topic.isNotStarted,
            TopicProgressFilter.inProgress => topic.isInProgress,
            TopicProgressFilter.completed => topic.isCompleted,
          };

          return matchesSearch && matchesFilter;
        })
        .toList(growable: false);
  }

  TopicsState copyWith({
    TopicsStatus? status,
    List<StudyTopic>? topics,
    int? selectedSemester,
    String? searchQuery,
    TopicProgressFilter? filter,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return TopicsState(
      status: status ?? this.status,
      topics: topics ?? this.topics,
      selectedSemester: selectedSemester ?? this.selectedSemester,
      searchQuery: searchQuery ?? this.searchQuery,
      filter: filter ?? this.filter,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}
