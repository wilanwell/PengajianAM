import '../../domain/entities/home_summary.dart';

enum HomeStatus { initial, loading, success, failure }

enum HomeRankingStatus { loading, success, failure }

class HomeState {
  const HomeState({
    this.status = HomeStatus.initial,
    this.summary,
    this.errorMessage,
    this.rankingStatus = HomeRankingStatus.loading,
  });

  final HomeStatus status;
  final HomeSummary? summary;
  final String? errorMessage;
  final HomeRankingStatus rankingStatus;

  bool get isLoading => status == HomeStatus.loading;

  bool get hasData {
    return summary != null;
  }

  HomeState copyWith({
    HomeStatus? status,
    HomeSummary? summary,
    String? errorMessage,
    bool clearErrorMessage = false,
    HomeRankingStatus? rankingStatus,
  }) {
    return HomeState(
      status: status ?? this.status,
      summary: summary ?? this.summary,
      rankingStatus: rankingStatus ?? this.rankingStatus,
      errorMessage: clearErrorMessage
          ? null
          : errorMessage ?? this.errorMessage,
    );
  }
}
