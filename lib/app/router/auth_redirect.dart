import 'route_names.dart';

/// Locations that are reachable without an account or guest session.
///
/// Delete-account stays public: the store listing links to it, and the page
/// itself explains how to sign in first.
const Set<String> publicRoutePaths = {
  RoutePaths.splash,
  RoutePaths.login,
  RoutePaths.register,
  RoutePaths.forgotPassword,
  RoutePaths.resetPassword,
  RoutePaths.authCallback,
  RoutePaths.termsOfUse,
  RoutePaths.privacyPolicy,
  RoutePaths.deleteAccount,
};

/// Router guard: learning pages need a signed-in user or an active guest.
///
/// A visitor without either is sent to the splash page, which restores a
/// saved guest session or continues to login. Returns `null` to allow.
String? authRedirect({
  required String location,
  required bool hasSession,
  required bool isGuest,
}) {
  if (hasSession || isGuest || publicRoutePaths.contains(location)) {
    return null;
  }
  return RoutePaths.splash;
}
