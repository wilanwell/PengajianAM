/// Server-side rule for which app builds may still be used.
class AppReleasePolicy {
  const AppReleasePolicy({required this.minSupportedBuild, this.message});

  /// Builds (versionCode) below this must update before the app can be used.
  final int minSupportedBuild;

  /// Optional reason shown on the required-update screen.
  final String? message;

  bool requiresUpdate(int currentBuild) =>
      currentBuild > 0 && currentBuild < minSupportedBuild;
}
