import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/app/router/auth_redirect.dart';
import 'package:pengajian_am_stpm_objektif/app/router/route_names.dart';

void main() {
  const protected = [
    RoutePaths.home,
    RoutePaths.topics,
    RoutePaths.quizHistory,
    RoutePaths.mistakeBook,
    RoutePaths.personalPractice,
    RoutePaths.profile,
    RoutePaths.editProfile,
    RoutePaths.leaderboard,
  ];

  test('signed-out visitors are sent to splash from learning pages', () {
    for (final location in protected) {
      expect(
        authRedirect(location: location, hasSession: false, isGuest: false),
        RoutePaths.splash,
        reason: location,
      );
    }
  });

  test('a signed-in user or an active guest may open learning pages', () {
    for (final location in protected) {
      expect(
        authRedirect(location: location, hasSession: true, isGuest: false),
        isNull,
      );
      expect(
        authRedirect(location: location, hasSession: false, isGuest: true),
        isNull,
      );
    }
  });

  test('public pages never redirect, so splash and login cannot loop', () {
    for (final location in publicRoutePaths) {
      expect(
        authRedirect(location: location, hasSession: false, isGuest: false),
        isNull,
        reason: location,
      );
    }
  });
}
