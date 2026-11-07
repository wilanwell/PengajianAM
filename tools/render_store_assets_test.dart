import 'dart:async';
// Export utility, run explicitly with flutter test; never included in the app.
// Screens are production Flutter pages with in-memory demonstration state.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
// Available through the existing flutter_launcher_icons tool dependency.
// ignore: depend_on_referenced_packages
import 'package:image/image.dart' as raster;
import 'package:pengajian_am_stpm_objektif/app/theme/app_colors.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/domain/entities/topic_performance.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/presentation/controllers/topic_analytics_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/presentation/controllers/topic_analytics_state.dart';
import 'package:pengajian_am_stpm_objektif/features/analytics/presentation/pages/topic_analytics_page.dart';
import 'package:pengajian_am_stpm_objektif/features/home/domain/entities/home_summary.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/controllers/home_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/controllers/home_state.dart';
import 'package:pengajian_am_stpm_objektif/features/home/presentation/pages/home_page.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/domain/entities/mistake_book_snapshot.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/domain/entities/mistake_book_topic_summary.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/presentation/controllers/mistake_book_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/presentation/controllers/mistake_book_state.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/presentation/pages/mistake_book_page.dart';
import 'package:pengajian_am_stpm_objektif/features/navigation/presentation/pages/main_navigation_page.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/presentation/controllers/user_progress_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_mode.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_question.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_result.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/domain/entities/quiz_session_question.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/presentation/controllers/quiz_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/presentation/controllers/quiz_session_state.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/presentation/pages/quiz_question_page.dart';
import 'package:pengajian_am_stpm_objektif/features/quiz/presentation/pages/quiz_result_page.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/domain/entities/study_topic.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/controllers/topics_state.dart';
import 'package:pengajian_am_stpm_objektif/features/topics/presentation/pages/topics_page.dart';

final _output = Directory('release/google-play/graphics');
final _now = DateTime(2026, 10, 17, 9, 41);
const _topicNames = [
  'Kemahiran Insaniah',
  'Perlembagaan Persekutuan',
  'Sistem dan Struktur Pemerintahan',
  'Demokrasi dan Pilihan Raya',
  'Tadbir Urus Negara',
];
const _codes = ['S1-01', 'S1-03', 'S1-04', 'S1-05', 'S1-06'];
final _topics = List.generate(
  5,
  (i) => StudyTopic(
    id: 'demo-topic-$i',
    code: _codes[i],
    semester: 1,
    title: _topicNames[i],
    description: 'Latihan objektif ${_topicNames[i].toLowerCase()}.',
    questionCount: 30,
    completedQuestionCount: [30, 18, 12, 0, 0][i],
    lastAttemptAt: i < 3 ? _now : null,
  ),
);
final _progress = UserProgress(
  userId: 'local-demonstration-only',
  displayName: 'Pelajar',
  email: 'pelajar@example.invalid',
  semesterLabel: 'Semester 1',
  avatarId: 'book',
  joinedAt: DateTime(2026, 9),
  totalXp: 800,
  weeklyXp: 300,
  monthlyXp: 800,
  completedQuizzes: 8,
  totalCorrectAnswers: 64,
  totalQuizQuestions: 80,
  highestScore: 90,
  completedTopics: 1,
  totalTopics: 5,
  currentStreakDays: 5,
  bestStreakDays: 7,
  weeklyAnsweredQuestions: const [10, 10, 0, 10, 20, 10, 20],
);
const _questionText = 'Apakah undang-undang tertinggi di Malaysia?';
const _options = [
  'Perlembagaan Persekutuan',
  'Akta Parlimen',
  'Enakmen Negeri',
  'Undang-undang kecil',
];
final _sessionQuestions = List.generate(
  10,
  (i) => QuizSessionQuestion(
    id: 'demo-question-$i',
    topicId: 'demo-topic-1',
    questionText: _questionText,
    options: _options,
    questionOrder: i + 1,
  ),
);
final _result = QuizResult(
  topicId: 'demo-topic-1',
  topicCode: 'S1-03',
  topicTitle: _topicNames[1],
  mode: QuizMode.practice,
  questions: List.generate(
    10,
    (i) => QuizQuestion(
      id: 'demo-question-$i',
      topicId: 'demo-topic-1',
      questionText: _questionText,
      options: _options,
      correctOptionIndex: 0,
      explanation:
          'Perlembagaan Persekutuan ialah undang-undang utama Persekutuan.',
    ),
  ),
  selectedAnswers: {
    for (var i = 0; i < 10; i++) 'demo-question-$i': i < 8 ? 0 : 1,
  },
  correctAnswers: 8,
  answeredQuestions: 10,
  elapsedTime: const Duration(minutes: 6, seconds: 24),
  autoSubmitted: false,
  earnedXp: 100,
);

class _Home extends HomeController {
  @override
  HomeState build() => const HomeState(
    status: HomeStatus.success,
    rankingStatus: HomeRankingStatus.success,
    summary: HomeSummary(
      displayName: 'Pelajar',
      semesterLabel: 'Semester 1',
      completedQuizzes: 8,
      averageScore: 80,
      totalXp: 800,
      weeklyRank: null,
      currentTopic: 'Perlembagaan Persekutuan',
      currentTopicProgress: .6,
      completedTopics: 1,
      totalTopics: 5,
      avatarId: 'book',
    ),
  );
  @override
  Future<void> loadDashboard({bool forceRefresh = false}) async {}
}

class _Progress extends UserProgressController {
  @override
  UserProgress build() => _progress;
  @override
  Future<void> initialize({bool forceRefresh = false}) async {}
}

class _Topics extends TopicsController {
  @override
  TopicsState build() =>
      TopicsState(status: TopicsStatus.success, topics: _topics);
  @override
  Future<void> loadTopics({bool forceRefresh = false}) async {}
}

class _Quiz extends QuizSessionController {
  @override
  QuizSessionState build() => QuizSessionState(
    status: QuizSessionStatus.ready,
    sessionId: 'local-demo',
    topicId: 'demo-topic-1',
    questions: _sessionQuestions,
    currentQuestionIndex: 2,
    selectedAnswers: const {
      'demo-question-0': 0,
      'demo-question-1': 1,
      'demo-question-2': 0,
    },
  );
  @override
  Future<void> startQuiz({
    required String topicId,
    required QuizMode mode,
    required int questionCount,
  }) async {}
}

class _Mistakes extends MistakeBookController {
  @override
  MistakeBookState build() => MistakeBookState(
    status: MistakeBookStatus.success,
    snapshot: MistakeBookSnapshot(
      generatedAt: _now,
      needsReviewCount: 6,
      masteredCount: 8,
      topics: List.generate(
        3,
        (i) => MistakeBookTopicSummary(
          topicId: 'demo-topic-$i',
          topicCode: _codes[i],
          topicTitle: _topicNames[i],
          semester: 1,
          sortOrder: i,
          needsReviewCount: [2, 3, 1][i],
          masteredCount: [3, 3, 2][i],
          lastMistakeAt: _now,
        ),
      ),
    ),
  );
  @override
  Future<void> loadMistakeBook({bool forceRefresh = false}) async {}
}

class _Analytics extends TopicAnalyticsController {
  @override
  TopicAnalyticsState build() => TopicAnalyticsState(
    status: TopicAnalyticsStatus.success,
    lastUpdated: _now,
    performances: List.generate(
      3,
      (i) => TopicPerformance(
        topicId: 'demo-topic-$i',
        topicCode: _codes[i],
        topicTitle: _topicNames[i],
        semester: 1,
        attemptCount: [3, 3, 2][i],
        totalQuestions: [30, 30, 20][i],
        totalCorrectAnswers: [27, 21, 16][i],
        bestScore: [90.0, 80.0, 90.0][i],
        totalEarnedXp: [330, 270, 200][i],
      ),
    )..sort((a, b) => b.averageScore.compareTo(a.averageScore)),
  );
  @override
  Future<void> loadAnalytics({bool forceRefresh = false}) async {}
}

Future<void> _loadFonts() async {
  final fontRoot =
      Platform.environment['PLAY_FONT_DIR'] ??
      'C:/flutter/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final name in [
    'roboto-regular.ttf',
    'roboto-medium.ttf',
    'roboto-bold.ttf',
  ]) {
    loader.addFont(
      Future.value(
        ByteData.sublistView(File('$fontRoot/$name').readAsBytesSync()),
      ),
    );
  }
  await loader.load();
  final icons = FontLoader('MaterialIcons');
  icons.addFont(
    Future.value(
      ByteData.sublistView(
        File('$fontRoot/materialicons-regular.otf').readAsBytesSync(),
      ),
    ),
  );
  await icons.load();
}

Future<void> _saveImage(
  ui.Image image,
  String path, {
  bool alpha = false,
}) async {
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) throw StateError('PNG encoding failed: $path');
  final file = File(path);
  file.parent.createSync(recursive: true);
  final decoded = raster.decodePng(data.buffer.asUint8List())!;
  await file.writeAsBytes(
    raster.encodePng(decoded.convert(numChannels: alpha ? 4 : 3), level: 9),
  );
  image.dispose();
}

Future<void> _exportGraphics() async {
  final iconCodec = await ui.instantiateImageCodec(
    File('assets/icons/app_icon.png').readAsBytesSync(),
    targetWidth: 512,
    targetHeight: 512,
  );
  final icon = (await iconCodec.getNextFrame()).image;
  await _saveImage(icon, '${_output.path}/app-icon-512.png', alpha: true);
  iconCodec.dispose();

  final artCodec = await ui.instantiateImageCodec(
    File('release/google-play/source/feature-artwork.png').readAsBytesSync(),
  );
  final art = (await artCodec.getNextFrame()).image;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(AppColors.primaryDark, BlendMode.src);
  canvas.drawImageRect(
    art,
    Rect.fromLTWH(0, 0, art.width.toDouble(), art.height.toDouble()),
    const Rect.fromLTWH(0, 0, 1024, 500),
    Paint()..filterQuality = FilterQuality.high,
  );
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 610, 500),
    Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF0B2550), Color(0xF00B2550), Color(0x000B2550)],
        stops: [0, .58, 1],
      ).createShader(const Rect.fromLTWH(0, 0, 610, 500)),
  );
  void label(
    String text,
    Offset offset,
    double size,
    Color color,
    FontWeight weight, {
    double width = 470,
    double spacing = 0,
  }) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: size,
          height: 1.12,
          color: color,
          fontWeight: weight,
          letterSpacing: spacing,
        ),
      ),
    )..layout(maxWidth: width);
    painter.paint(canvas, offset);
  }

  label(
    'LATIHAN OBJEKTIF',
    const Offset(64, 102),
    16,
    const Color(0xFFE5BE60),
    FontWeight.w600,
    spacing: 2.4,
  );
  label(
    'Pengajian AM\nSTPM Objektif',
    const Offset(61, 147),
    49,
    Colors.white,
    FontWeight.w700,
  );
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(64, 279, 54, 4),
      const Radius.circular(2),
    ),
    Paint()..color = AppColors.accentGold,
  );
  label(
    'Ulang kaji lebih teratur.',
    const Offset(64, 307),
    24,
    Colors.white,
    FontWeight.w500,
  );
  label(
    'Kuiz  ·  Buku Kesilapan  ·  Analitik',
    const Offset(64, 350),
    17,
    const Color(0xFFD6E3F8),
    FontWeight.w400,
  );
  await _saveImage(
    await recorder.endRecording().toImage(1024, 500),
    '${_output.path}/feature-graphic-1024x500.png',
  );
  art.dispose();
  artCodec.dispose();
}

Future<void> _exportPreviewSheet() async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(AppColors.background, BlendMode.src);
  void text(String value, Offset offset, double size) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: 'Roboto',
          fontSize: size,
          fontWeight: FontWeight.w600,
          color: AppColors.primaryDark,
        ),
      ),
    )..layout();
    painter.paint(canvas, offset);
  }

  text('Pratonton penyenaraian aplikasi', const Offset(24, 16), 30);
  text('Paparan Flutter sebenar · Data demonstrasi', const Offset(24, 55), 17);
  final files = [
    '01-utama',
    '02-topik',
    '03-kuiz',
    '04-keputusan',
    '05-buku-kesilapan',
    '06-analitik',
  ];
  final labels = [
    '01  Utama',
    '02  Topik',
    '03  Kuiz',
    '04  Keputusan',
    '05  Buku Kesilapan',
    '06  Analitik',
  ];
  for (var i = 0; i < files.length; i++) {
    final x = 24.0 + (i % 3) * 352;
    final y = 114.0 + (i ~/ 3) * 640;
    text(labels[i], Offset(x, y - 26), 17);
    final codec = await ui.instantiateImageCodec(
      File('${_output.path}/screenshots/${files[i]}.png').readAsBytesSync(),
    );
    final image = (await codec.getNextFrame()).image;
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(x, y, 320, 320 * 16 / 9),
      Paint()..filterQuality = FilterQuality.high,
    );
    image.dispose();
    codec.dispose();
  }
  await _saveImage(
    await recorder.endRecording().toImage(1080, 1350),
    'release/google-play/preview-sheet.png',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('export Play graphics and six production Flutter screens', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await _loadFonts();
      await _exportGraphics();
    });
    // A 9:16 logical viewport, rendered at 1080x1920; no fabricated system UI.
    await tester.binding.setSurfaceSize(const Size(432, 768));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final boundaryKey = GlobalKey();
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) =>
              MainNavigationPage(navigationShell: shell),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/home', builder: (_, _) => const HomePage()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/topics', builder: (_, _) => const TopicsPage()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/quiz', builder: (_, _) => const SizedBox()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/ranking', builder: (_, _) => const SizedBox()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/profile', builder: (_, _) => const SizedBox()),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/question',
          builder: (_, _) => const QuizQuestionPage(
            topicId: 'demo-topic-1',
            mode: QuizMode.practice,
            questionCount: 10,
          ),
        ),
        GoRoute(
          path: '/result',
          builder: (_, _) => QuizResultPage(result: _result),
        ),
        GoRoute(path: '/mistakes', builder: (_, _) => const MistakeBookPage()),
        GoRoute(
          path: '/analytics',
          builder: (_, _) => const TopicAnalyticsPage(),
        ),
      ],
    );
    addTearDown(router.dispose);
    final theme = AppTheme.light;
    ButtonStyle fontStyle(ButtonStyle? style) =>
        (style ?? const ButtonStyle()).copyWith(
          textStyle: WidgetStateProperty.resolveWith(
            (states) =>
                (style?.textStyle?.resolve(states) ??
                        theme.textTheme.labelLarge!)
                    .copyWith(fontFamily: 'Roboto'),
          ),
        );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeControllerProvider.overrideWith(_Home.new),
          userProgressControllerProvider.overrideWith(_Progress.new),
          topicsControllerProvider.overrideWith(_Topics.new),
          quizSessionControllerProvider.overrideWith(_Quiz.new),
          mistakeBookControllerProvider.overrideWith(_Mistakes.new),
          topicAnalyticsControllerProvider.overrideWith(_Analytics.new),
        ],
        child: RepaintBoundary(
          key: boundaryKey,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: theme.copyWith(
              textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
              primaryTextTheme: theme.primaryTextTheme.apply(
                fontFamily: 'Roboto',
              ),
              appBarTheme: theme.appBarTheme.copyWith(
                titleTextStyle: theme.appBarTheme.titleTextStyle?.copyWith(
                  fontFamily: 'Roboto',
                ),
              ),
              filledButtonTheme: FilledButtonThemeData(
                style: fontStyle(theme.filledButtonTheme.style),
              ),
              outlinedButtonTheme: OutlinedButtonThemeData(
                style: fontStyle(theme.outlinedButtonTheme.style),
              ),
              textButtonTheme: TextButtonThemeData(
                style: fontStyle(theme.textButtonTheme.style),
              ),
            ),
            routerConfig: router,
          ),
        ),
      ),
    );
    Future<void> capture(String filename, String expectedText) async {
      await tester.pumpAndSettle();
      expect(find.textContaining(expectedText), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.runAsync(() async {
        final boundary =
            boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        await _saveImage(
          await boundary.toImage(pixelRatio: 2.5),
          '${_output.path}/screenshots/$filename.png',
        );
      });
      // ignore: avoid_print
      print(
        'EXPORTED $filename: 1080x1920, production Flutter UI, demonstration data',
      );
    }

    await capture('01-utama', 'Hai, Pelajar!');
    router.go('/topics');
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -220));
    await capture('02-topik', 'Topik Pembelajaran');
    unawaited(router.push('/question'));
    await capture('03-kuiz', _questionText);
    router.go('/home');
    await tester.pumpAndSettle();
    unawaited(router.push('/result'));
    await capture('04-keputusan', 'Keputusan Kuiz');
    router.go('/home');
    await tester.pumpAndSettle();
    unawaited(router.push('/mistakes'));
    await capture('05-buku-kesilapan', 'Buku Kesilapan');
    router.go('/home');
    await tester.pumpAndSettle();
    unawaited(router.push('/analytics'));
    await capture('06-analitik', 'Analitik Prestasi');
    await tester.runAsync(_exportPreviewSheet);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
