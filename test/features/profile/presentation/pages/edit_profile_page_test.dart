import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/core/presentation/widgets/user_avatar.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/domain/entities/profile_photo_file.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/domain/repositories/profile_photo_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/pages/edit_profile_page.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/providers/profile_photo_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/services/profile_photo_picker.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_profile_details.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/entities/user_progress.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/domain/repositories/user_progress_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/progress/presentation/controllers/user_progress_controller.dart';

class _Repository implements UserProgressRepository {
  UserProgress progress = UserProgress(
    userId: 'user-1',
    displayName: 'Aina Najwa',
    email: 'aina@example.com',
    semesterLabel: 'Semester 1',
    joinedAt: DateTime(2026),
    school: 'SMK Lama',
    stpmYear: 2026,
    totalXp: 1820,
    weeklyXp: 100,
    monthlyXp: 500,
    completedQuizzes: 8,
    totalCorrectAnswers: 122,
    totalQuizQuestions: 160,
    highestScore: 90,
    completedTopics: 2,
    totalTopics: 7,
    currentStreakDays: 4,
    bestStreakDays: 9,
    weeklyAnsweredQuestions: const [1, 2, 3, 4, 5, 6, 7],
  );
  int saves = 0;
  Object? error;
  Completer<void>? pending;
  @override
  Future<UserProgress?> loadProgress() async => progress;
  @override
  Future<void> saveProgress(UserProgress value) async =>
      throw StateError('Unexpected legacy save');
  @override
  Future<void> clearProgress() async =>
      throw StateError('Learning reset is forbidden');
  @override
  Future<void> updateProfile({
    required String userId,
    required UserProfileDetails details,
  }) async {
    saves++;
    await pending?.future;
    if (error != null) throw error!;
    progress = progress.withProfileDetails(details);
  }
}

const _oldPhoto = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.png';
const _newPhoto = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb.png';
ProfilePhotoFile _photo() => ProfilePhotoFile.fromBytes(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAIAAAACCAYAAABytg0kAAAAEUlEQVR4nGOQTDnxH4QZYAwAS3YJEWsXQjwAAAAASUVORK5CYII=',
  ),
);

class _Picker extends ProfilePhotoPicker {
  _Picker(this.next);
  ProfilePhotoFile? next;
  Object? failure;
  @override
  Future<ProfilePhotoFile?> pick() async {
    if (failure != null) throw failure!;
    return next;
  }

  @override
  Future<ProfilePhotoFile?> recover() async => null;
}

class _Photos implements ProfilePhotoRepository {
  int uploads = 0;
  bool failUpload = false;
  Completer<void>? pending;
  final removed = <String>[];
  @override
  Future<String> upload({
    required String userId,
    required ProfilePhotoFile photo,
  }) async {
    uploads++;
    await pending?.future;
    if (failUpload) throw StateError('Offline');
    return _newPhoto;
  }

  @override
  Future<String> createSignedUrl(String path) =>
      Future.error(StateError('Offline fixture'));
  @override
  Future<void> removeUnused(String path) async {
    removed.add(path);
  }
}

Finder _field(String name) => find.byKey(Key('edit-profile-$name'));

Future<void> _show(
  WidgetTester tester,
  _Repository repository, {
  Size size = const Size(430, 1450),
  double textScale = 1,
  _Picker? picker,
  _Photos? photos,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userProgressRepositoryProvider.overrideWithValue(repository),
        profilePhotoPickerProvider.overrideWithValue(picker ?? _Picker(null)),
        profilePhotoRepositoryProvider.overrideWithValue(photos ?? _Photos()),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const EditProfilePage()),
                ),
                child: const Text('Buka Profil'),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Buka Profil'));
  await tester.pumpAndSettle();
}

Future<void> _reveal(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    200,
    scrollable: find.byWidgetPredicate(
      (widget) =>
          widget is Scrollable && widget.axisDirection == AxisDirection.down,
    ),
  );
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

Future<void> _pickYear(WidgetTester tester, int? year) async {
  await _reveal(tester, _field('year'));
  await tester.tap(_field('year'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(year?.toString() ?? 'Pilih tahun').last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'gallery errors preserve saved photo and allow another selection',
    (tester) async {
      final repository = _Repository()
        ..progress = _Repository().progress.copyWith(photoPath: _oldPhoto);
      final picker = _Picker(_photo())
        ..failure = const FormatException('Foto tidak disokong.');
      await _show(tester, repository, picker: picker);
      await tester.tap(find.text('Tukar avatar'));
      await tester.pumpAndSettle();
      final upload = find.byKey(const Key('profile-photo-upload'));
      await tester.tap(upload);
      await tester.pumpAndSettle();
      expect(find.text('Foto tidak disokong.'), findsOneWidget);
      expect(repository.progress.photoPath, _oldPhoto);
      expect(
        tester
            .widget<UserAvatar>(
              find.byKey(const Key('edit-profile-current-avatar')),
            )
            .previewBytes,
        isNull,
      );
      picker.failure = null;
      await tester.tap(upload);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile-photo-error')), findsNothing);
      expect(
        tester
            .widget<UserAvatar>(
              find.byKey(const Key('edit-profile-current-avatar')),
            )
            .previewBytes,
        isNotNull,
      );
      expect(repository.saves, 0);
    },
  );

  testWidgets('save explains upload and profile stages while locking edits', (
    tester,
  ) async {
    final upload = Completer<void>();
    final save = Completer<void>();
    final repository = _Repository()..pending = save;
    final photos = _Photos()..pending = upload;
    await _show(tester, repository, picker: _Picker(_photo()), photos: photos);
    await tester.tap(find.text('Tukar avatar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-upload')));
    await tester.pumpAndSettle();
    expect(find.text('Perubahan belum disimpan'), findsOneWidget);
    await _reveal(tester, _field('save'));
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pump();
    expect(find.text('Memuat naik foto…'), findsWidgets);
    expect(repository.saves, 0);
    expect(tester.widget<FilledButton>(_field('save')).onPressed, isNull);
    upload.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Menyimpan perubahan…'), findsWidgets);
    expect(repository.saves, 1);
    save.complete();
    await tester.pumpAndSettle();
    expect(repository.progress.photoPath, _newPhoto);
    expect(find.text('Buka Profil'), findsOneWidget);
  });

  testWidgets(
    'selected photo previews before save, persists and reopens without changing learning',
    (tester) async {
      final repository = _Repository()
        ..progress = _Repository().progress.copyWith(photoPath: _oldPhoto);
      final photos = _Photos();
      await _show(
        tester,
        repository,
        picker: _Picker(_photo()),
        photos: photos,
      );
      await tester.tap(find.text('Tukar avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-photo-upload')));
      await tester.pumpAndSettle();
      final preview = tester.widget<UserAvatar>(
        find.byKey(const Key('edit-profile-current-avatar')),
      );
      expect(preview.previewBytes, isNotNull);
      expect(
        find.byWidgetPredicate(
          (widget) => widget is Image && widget.image is MemoryImage,
        ),
        findsOneWidget,
      );
      expect(repository.progress.photoPath, _oldPhoto);
      await _reveal(tester, _field('save'));
      await tester.tap(_field('save'));
      await _acceptPhotoRules(tester);
      await tester.pumpAndSettle();
      expect(repository.progress.photoPath, _newPhoto);
      expect(repository.progress.totalXp, 1820);
      expect(repository.progress.completedQuizzes, 8);
      expect(photos.uploads, 1);
      expect(photos.removed, [_oldPhoto]);
      await tester.tap(find.text('Buka Profil'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<UserAvatar>(
              find.byKey(const Key('edit-profile-current-avatar')),
            )
            .photoPath,
        _newPhoto,
      );
      expect(tester.widget<FilledButton>(_field('save')).onPressed, isNull);
    },
  );

  testWidgets(
    'cancelled picker keeps photo unchanged and choosing icon clears saved photo',
    (tester) async {
      final repository = _Repository()
        ..progress = _Repository().progress.copyWith(photoPath: _oldPhoto);
      final photos = _Photos();
      await _show(tester, repository, picker: _Picker(null), photos: photos);
      await tester.tap(find.text('Tukar avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-photo-upload')));
      await tester.pumpAndSettle();
      expect(tester.widget<FilledButton>(_field('save')).onPressed, isNull);
      expect(repository.progress.photoPath, _oldPhoto);
      await tester.tap(find.byKey(const Key('profile-avatar-book')));
      await tester.pumpAndSettle();
      await _reveal(tester, _field('save'));
      await tester.tap(_field('save'));
      await _acceptPhotoRules(tester);
      await tester.pumpAndSettle();
      expect(repository.progress.photoPath, isNull);
      expect(repository.progress.avatarId, 'book');
      expect(photos.uploads, 0);
      expect(photos.removed, [_oldPhoto]);
    },
  );

  testWidgets(
    'upload and profile save failures retain old photo; retry reuses staged upload',
    (tester) async {
      final repository = _Repository()
        ..progress = _Repository().progress.copyWith(photoPath: _oldPhoto);
      final photos = _Photos()..failUpload = true;
      await _show(
        tester,
        repository,
        picker: _Picker(_photo()),
        photos: photos,
      );
      await tester.tap(find.text('Tukar avatar'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('profile-photo-upload')));
      await tester.pumpAndSettle();
      await _reveal(tester, _field('save'));
      await tester.tap(_field('save'));
      await _acceptPhotoRules(tester);
      await tester.pumpAndSettle();
      expect(repository.progress.photoPath, _oldPhoto);
      expect(photos.removed, isEmpty);
      expect(repository.saves, 0);
      photos.failUpload = false;
      repository.error = StateError('Save failed');
      await _reveal(tester, _field('save'));
      await tester.tap(_field('save'));
      await _acceptPhotoRules(tester);
      await tester.pumpAndSettle();
      expect(repository.progress.photoPath, _oldPhoto);
      expect(photos.uploads, 2);
      expect(photos.removed, isEmpty);
      repository.error = null;
      await _reveal(tester, _field('save'));
      await tester.tap(_field('save'));
      await _acceptPhotoRules(tester);
      await tester.pumpAndSettle();
      expect(repository.progress.photoPath, _newPhoto);
      expect(photos.uploads, 2);
      expect(photos.removed, [_oldPhoto]);
    },
  );

  testWidgets('discarding a staged photo cleans only the unused new upload', (
    tester,
  ) async {
    final repository = _Repository()
      ..progress = _Repository().progress.copyWith(photoPath: _oldPhoto);
    final photos = _Photos();
    repository.error = StateError('Save failed');
    await _show(tester, repository, picker: _Picker(_photo()), photos: photos);
    await tester.tap(find.text('Tukar avatar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-photo-upload')));
    await tester.pumpAndSettle();
    await _reveal(tester, _field('save'));
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang Perubahan'));
    await tester.pumpAndSettle();
    expect(repository.progress.photoPath, _oldPhoto);
    expect(photos.removed, [_newPhoto]);
  });

  testWidgets('avatar choices appear only after tapping Tukar avatar', (
    tester,
  ) async {
    await _show(tester, _Repository());
    expect(find.byKey(const Key('profile-avatar-book')), findsNothing);
    await tester.tap(find.text('Tukar avatar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-avatar-book')), findsOneWidget);
    expect(tester.widget<FilledButton>(_field('save')).onPressed, isNull);
    await tester.tap(find.byKey(const Key('profile-avatar-book')));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Semantics>(find.byKey(const Key('profile-avatar-book')))
          .properties
          .selected,
      isTrue,
    );
    await tester.tap(find.text('Tukar avatar'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profile-avatar-book')), findsNothing);
    expect(tester.widget<FilledButton>(_field('save')).onPressed, isNotNull);
  });

  testWidgets(
    'year dropdown preserves a saved year outside the current window',
    (tester) async {
      final repository = _Repository()
        ..progress = _Repository().progress.copyWith(stpmYear: 2020);
      await _show(tester, repository);
      expect(tester.state<FormFieldState<int>>(_field('year')).value, 2020);
      await _pickYear(tester, 2020);
      await tester.enterText(_field('name'), 'Aina Baharu');
      await _reveal(tester, _field('save'));
      await tester.tap(_field('save'));
      await _acceptPhotoRules(tester);
      await tester.pumpAndSettle();
      expect(repository.progress.stpmYear, 2020);
    },
  );

  testWidgets('save all fields then reopen shows persisted profile', (
    tester,
  ) async {
    final repository = _Repository();
    await _show(tester, repository);
    expect(tester.widget<FilledButton>(_field('save')).onPressed, isNull);
    await tester.enterText(_field('name'), 'Aina Baharu');
    await tester.tap(find.text('Tukar avatar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profile-avatar-book')));
    await tester.tap(_field('semester'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semester 2').last);
    await tester.pumpAndSettle();
    await tester.enterText(_field('school'), 'SMK Baharu');
    await _pickYear(tester, 2027);
    await _reveal(tester, _field('save'));
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pumpAndSettle();
    expect(find.text('Buka Profil'), findsOneWidget);
    expect(repository.saves, 1);
    expect(repository.progress.displayName, 'Aina Baharu');
    expect(repository.progress.avatarId, 'book');
    expect(repository.progress.semesterLabel, 'Semester 2');
    expect(repository.progress.school, 'SMK Baharu');
    expect(repository.progress.stpmYear, 2027);
    expect(repository.progress.totalXp, 1820);
    expect(repository.progress.completedQuizzes, 8);
    await tester.tap(find.text('Buka Profil'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextFormField>(_field('name')).controller!.text,
      'Aina Baharu',
    );
    expect(
      tester.widget<TextFormField>(_field('school')).controller!.text,
      'SMK Baharu',
    );
    expect(tester.state<FormFieldState<int>>(_field('year')).value, 2027);
    await tester.tap(find.text('Tukar avatar'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<Semantics>(find.byKey(const Key('profile-avatar-book')))
          .properties
          .selected,
      isTrue,
    );
    expect(find.text('Semester 2'), findsOneWidget);
  });

  testWidgets('optional fields can be cleared', (tester) async {
    final repository = _Repository();
    await _show(tester, repository);
    await tester.enterText(_field('school'), '');
    await _pickYear(tester, null);
    await _reveal(tester, _field('save'));
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pumpAndSettle();
    expect(repository.progress.school, isNull);
    expect(repository.progress.stpmYear, isNull);
  });

  testWidgets(
    'back confirms unsaved edits and can continue editing or discard',
    (tester) async {
      final repository = _Repository();
      await _show(tester, repository);
      await tester.enterText(_field('name'), 'Nama Baharu');
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan?'), findsOneWidget);
      await tester.tap(find.text('Terus Edit'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextFormField>(_field('name')).controller!.text,
        'Nama Baharu',
      );
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buang Perubahan'));
      await tester.pumpAndSettle();
      expect(find.text('Buka Profil'), findsOneWidget);
      expect(repository.saves, 0);
      expect(repository.progress.displayName, 'Aina Najwa');
    },
  );

  testWidgets('invalid values block save; failure retains draft for retry', (
    tester,
  ) async {
    final repository = _Repository()..error = StateError('Sambungan terputus');
    await _show(tester, repository);
    await tester.enterText(_field('name'), 'A');
    await _reveal(tester, _field('save'));
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pumpAndSettle();
    expect(repository.saves, 0);
    expect(
      find.text('Nama paparan mestilah antara 2 hingga 30 aksara.'),
      findsOneWidget,
    );
    await tester.enterText(_field('name'), 'Aina Baharu');
    await _pickYear(tester, 2027);
    await _reveal(tester, _field('save'));
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pumpAndSettle();
    expect(find.textContaining('Sambungan terputus'), findsOneWidget);
    expect(
      tester.widget<TextFormField>(_field('name')).controller!.text,
      'Aina Baharu',
    );
    expect(repository.progress.displayName, 'Aina Najwa');
    repository.error = null;
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pumpAndSettle();
    expect(find.text('Buka Profil'), findsOneWidget);
  });

  testWidgets('saving disables repeated submissions and back navigation', (
    tester,
  ) async {
    final completion = Completer<void>();
    final repository = _Repository()..pending = completion;
    await _show(tester, repository);
    await tester.enterText(_field('name'), 'Nama Baharu');
    await _reveal(tester, _field('save'));
    await tester.tap(_field('save'));
    await _acceptPhotoRules(tester);
    await tester.pump();
    expect(tester.widget<FilledButton>(_field('save')).onPressed, isNull);
    expect(
      tester
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.arrow_back_rounded),
          )
          .onPressed,
      isNull,
    );
    expect(repository.saves, 1);
    completion.complete();
    await tester.pumpAndSettle();
    expect(find.text('Buka Profil'), findsOneWidget);
  });

  testWidgets('narrow screen with large text keeps save reachable', (
    tester,
  ) async {
    await _show(
      tester,
      _Repository(),
      size: const Size(320, 720),
      textScale: 1.4,
    );
    expect(tester.takeException(), isNull);
    await _reveal(tester, _field('year'));
    await _pickYear(tester, 2027);
    await _reveal(tester, _field('save'));
    expect(_field('save'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _acceptPhotoRules(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  if (find.text('Saya Setuju & Muat Naik').evaluate().isNotEmpty) {
    await tester.tap(find.text('Saya Setuju & Muat Naik'));
    await tester.pump();
  }
}
