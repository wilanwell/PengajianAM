import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/domain/entities/student_profile.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/widgets/profile_progress_card.dart';

void main() {
  testWidgets('kemajuan keseluruhan tidak dilabel dengan semester profil', (
    tester,
  ) async {
    final profile = StudentProfile(
      userId: 'user-1',
      displayName: 'Pelajar',
      email: 'student@example.com',
      semesterLabel: 'Semester 3',
      joinedAt: DateTime(2026),
      totalXp: 100,
      completedQuizzes: 2,
      averageScore: 75,
      completedTopics: 2,
      totalTopics: 4,
      currentStreakDays: 1,
      bestStreakDays: 2,
      weeklyAnsweredQuestions: const [0, 0, 0, 0, 0, 0, 0],
      achievements: const [],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfileProgressCard(profile: profile)),
      ),
    );

    expect(
      find.text(
        '50% daripada topik pembelajaran yang tersedia telah diselesaikan.',
      ),
      findsOneWidget,
    );

    expect(find.text('2/4'), findsOneWidget);

    expect(find.textContaining('Semester 3'), findsNothing);
  });
}
