import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/theme/app_theme.dart';
import 'package:pengajian_am_stpm_objektif/features/profile/presentation/widgets/profile_avatar_editor.dart';

void main() {
  for (final scale in [1.0, 2.0]) {
    testWidgets('avatar choices remain usable at 320px and text scale $scale', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final semantics = tester.ensureSemantics();
      var selected = 'initials';
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(scale)),
            child: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: StatefulBuilder(
                  builder: (context, setState) => ProfileAvatarEditor(
                    displayName: 'Aina Najwa',
                    avatarId: selected,
                    expanded: true,
                    busy: false,
                    picking: false,
                    hasChanges: selected != 'initials',
                    onToggle: () {},
                    onPickPhoto: () {},
                    onRemovePhoto: () {},
                    onAvatarSelected: (value) =>
                        setState(() => selected = value),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final choice = find.byKey(const Key('profile-avatar-graduation'));
      await tester.ensureVisible(choice);
      await tester.pumpAndSettle();
      expect(tester.getSize(choice).shortestSide, greaterThanOrEqualTo(48));
      await tester.tap(choice);
      await tester.pumpAndSettle();
      expect(selected, 'graduation');
      final selectedSemantics = tester.widget<Semantics>(choice).properties;
      expect(selectedSemantics.label, 'Avatar Graduasi');
      expect(selectedSemantics.selected, isTrue);
      expect(selectedSemantics.inMutuallyExclusiveGroup, isTrue);
      expect(
        tester.getSemantics(choice).getSemanticsData().label,
        'Avatar Graduasi',
      );
      expect(
        tester
            .widget<Semantics>(find.byKey(const Key('profile-avatar-initials')))
            .properties
            .selected,
        isFalse,
      );
      await tester.ensureVisible(find.text('Perubahan belum disimpan'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      semantics.dispose();
    });
  }

  testWidgets('upload failure is announced beside the enabled retry action', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ProfileAvatarEditor(
              displayName: 'Aina Najwa',
              avatarId: 'book',
              expanded: true,
              busy: false,
              picking: false,
              hasChanges: false,
              photoError:
                  'Foto tidak dapat dibuka. Sila cuba pilih foto semula.',
              onToggle: () {},
              onPickPhoto: () => retries++,
              onRemovePhoto: () {},
              onAvatarSelected: (_) {},
            ),
          ),
        ),
      ),
    );
    final error = find.byKey(const Key('profile-photo-error'));
    expect(error, findsOneWidget);
    expect(
      find.ancestor(
        of: error,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Semantics && widget.properties.liveRegion == true,
        ),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const Key('profile-photo-upload')));
    expect(retries, 1);
    expect(tester.takeException(), isNull);
  });
}
