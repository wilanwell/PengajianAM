import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_reporter.dart';
import '../../../../core/network/presentation/providers/network_request_executor_provider.dart';
import '../../../../core/services/supabase_client_provider.dart';
import '../../../guest/presentation/guest_providers.dart';
import '../../../quiz/domain/entities/quiz_result.dart';
import '../../data/repositories/supabase_user_progress_repository.dart';
import '../../domain/entities/user_profile_details.dart';
import '../../domain/entities/user_progress.dart';
import '../../domain/repositories/user_progress_repository.dart';

final userProgressRepositoryProvider = Provider<UserProgressRepository>((ref) {
  if (ref.watch(guestModeProvider)) {
    return ref.read(guestLearningRepositoryProvider);
  }
  return SupabaseUserProgressRepository(
    ref.read(supabaseClientProvider),
    ref.read(networkRequestExecutorProvider),
  );
});

final userProgressControllerProvider =
    NotifierProvider<UserProgressController, UserProgress>(
      UserProgressController.new,
    );

class UserProgressController extends Notifier<UserProgress> {
  Future<void>? _initializationFuture;
  int _sessionGeneration = 0;
  int _initializationGeneration = 0;

  UserProgressRepository get _repository {
    return ref.read(userProgressRepositoryProvider);
  }

  @override
  UserProgress build() {
    _initializationFuture = null;
    ref.onDispose(() {
      _sessionGeneration++;
      _initializationGeneration++;
      _initializationFuture = null;
    });
    return _emptyProgress();
  }

  Future<void> initialize({bool forceRefresh = false}) {
    if (forceRefresh) {
      _initializationFuture = null;
    }

    return _initializationFuture ??= _initializeInternal(
      _sessionGeneration,
      ++_initializationGeneration,
    );
  }

  Future<void> refresh() {
    return initialize(forceRefresh: true);
  }

  Future<void> _initializeInternal(int session, int initialization) async {
    UserProgress? progress;
    try {
      progress = await _repository.loadProgress();
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      if (session == _sessionGeneration &&
          initialization == _initializationGeneration) {
        _initializationFuture = null;
      }
      // A newer load supersedes this failure; its outcome is what counts.
      if (session == _sessionGeneration &&
          initialization != _initializationGeneration) {
        return _awaitNewerInitialization();
      }
      rethrow;
    }

    // Account changed (reset/logout): drop the stale result.
    if (session != _sessionGeneration) return;

    // A newer forced load started while this one ran. Wait for it instead of
    // returning with the state unchanged: callers read the state right after
    // awaiting, and an untouched (empty) state looked like a missing profile.
    if (initialization != _initializationGeneration) {
      return _awaitNewerInitialization();
    }

    if (progress == null) {
      _initializationFuture = null;
      throw StateError('Progress pengguna tidak tersedia.');
    }

    state = progress;
  }

  Future<void> _awaitNewerInitialization() async {
    final newer = _initializationFuture;
    if (newer != null) await newer;
  }

  int calculateEarnedXp(QuizResult result) {
    final correctAnswerXp = result.correctAnswers * 10;

    final completionBonus = result.answeredQuestions == result.totalQuestions
        ? 20
        : 0;

    final perfectScoreBonus =
        result.totalQuestions > 0 &&
            result.correctAnswers == result.totalQuestions
        ? 50
        : 0;

    return correctAnswerXp + completionBonus + perfectScoreBonus;
  }

  Future<void> recordQuizResult(QuizResult result) async {
    await initialize();

    final earnedXp = calculateEarnedXp(result);

    _applyQuizResultLocally(result: result, earnedXp: earnedXp);

    await _saveSafely();
  }

  Future<void> recordServerQuizResult({
    required QuizResult result,
    required int earnedXp,
  }) async {
    await initialize(forceRefresh: true);
  }

  void _applyQuizResultLocally({
    required QuizResult result,
    required int earnedXp,
  }) {
    final normalizedEarnedXp = earnedXp < 0 ? 0 : earnedXp;

    final updatedWeeklyActivity = List<int>.filled(7, 0);

    for (
      var index = 0;
      index < state.weeklyAnsweredQuestions.length &&
          index < updatedWeeklyActivity.length;
      index++
    ) {
      updatedWeeklyActivity[index] = state.weeklyAnsweredQuestions[index];
    }

    final currentDayIndex = DateTime.now().weekday - 1;

    updatedWeeklyActivity[currentDayIndex] += result.answeredQuestions;

    state = state.copyWith(
      totalXp: state.totalXp + normalizedEarnedXp,
      weeklyXp: state.weeklyXp + normalizedEarnedXp,
      monthlyXp: state.monthlyXp + normalizedEarnedXp,
      completedQuizzes: state.completedQuizzes + 1,
      totalCorrectAnswers: state.totalCorrectAnswers + result.correctAnswers,
      totalQuizQuestions: state.totalQuizQuestions + result.totalQuestions,
      highestScore: math.max(state.highestScore, result.percentage),
      weeklyAnsweredQuestions: List<int>.unmodifiable(updatedWeeklyActivity),
    );
  }

  Future<String?> updateDisplayName(String value) async {
    await initialize();

    final normalizedName = value.trim().replaceAll(RegExp(r'\s+'), ' ');

    if (normalizedName.length < 2) {
      return 'Nama mestilah sekurang-kurangnya '
          '2 aksara.';
    }

    if (normalizedName.length > 30) {
      return 'Nama tidak boleh melebihi '
          '30 aksara.';
    }

    final previousState = state;

    state = state.copyWith(displayName: normalizedName);

    try {
      await _repository.saveProgress(state);

      return null;
    } catch (error) {
      state = previousState;

      final message = error.toString().trim();

      if (message.isNotEmpty) {
        return message;
      }

      return 'Nama paparan tidak dapat '
          'dikemas kini.';
    }
  }

  Future<String?> updateProfile(
    UserProfileDetails details, {
    required String expectedUserId,
  }) async {
    final generation = _sessionGeneration;
    try {
      await initialize();
      if (generation != _sessionGeneration ||
          state.userId != expectedUserId ||
          expectedUserId.isEmpty) {
        return 'Sesi pengguna telah berubah. Sila buka semula profil.';
      }
      final normalized = details.normalized;
      final validationMessage = normalized.validationMessage;
      if (validationMessage != null) return validationMessage;

      await _repository.updateProfile(
        userId: expectedUserId,
        details: normalized,
      );
      if (generation != _sessionGeneration || state.userId != expectedUserId) {
        return 'Sesi pengguna telah berubah. Sila buka semula profil.';
      }
      // Apply to the latest state, preserving any concurrent quiz results.
      state = state.withProfileDetails(normalized);
      return null;
    } catch (error) {
      final message = error.toString().trim();
      return message.isEmpty
          ? 'Profil tidak dapat disimpan. Sila cuba semula.'
          : message;
    }
  }

  Future<void> resetToDefaults() {
    return clearLocalProgress();
  }

  Future<void> clearLocalProgress() async {
    await _repository.clearProgress();

    _initializationFuture = null;

    await initialize(forceRefresh: true);
  }

  void resetState() {
    _sessionGeneration++;
    _initializationFuture = null;
    state = _emptyProgress();
  }

  void reset() {
    resetState();
  }

  Future<void> _saveSafely() async {
    try {
      await _repository.saveProgress(state);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // State kekal untuk sesi semasa.
    }
  }

  UserProgress _emptyProgress() {
    return UserProgress(
      userId: '',
      displayName: 'Pelajar',
      email: '',
      semesterLabel: 'Semester 1',
      joinedAt: DateTime(2026),
      totalXp: 0,
      weeklyXp: 0,
      monthlyXp: 0,
      completedQuizzes: 0,
      totalCorrectAnswers: 0,
      totalQuizQuestions: 0,
      highestScore: 0,
      completedTopics: 0,
      totalTopics: 0,
      currentStreakDays: 0,
      bestStreakDays: 0,
      weeklyAnsweredQuestions: List<int>.unmodifiable([0, 0, 0, 0, 0, 0, 0]),
    );
  }
}
