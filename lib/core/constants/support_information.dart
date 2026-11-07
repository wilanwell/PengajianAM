abstract final class SupportInformation {
  static const String appName = 'Pengajian AM STPM Objektif';

  static const String developerName = 'Welljoel Ali @ Walter';

  static const String supportEmail = 'joelwelljoelwaltervia@gmail.com';

  static const String privacyEmail = 'joelwelljoelwaltervia@gmail.com';

  static const String effectiveDate = '17 Oktober 2026';

  static const String privacyEffectiveDate = '21 Oktober 2026';

  static const String termsVersion = '1.1';

  static const String privacyPolicyVersion = '1.2';

  /// Version comes from the installed build (pubspec `version:`), never from
  /// a hand-maintained constant that can drift from the released app.
  static String versionLabel(String version, String buildNumber) =>
      'Versi $version (Build $buildNumber)';

  const SupportInformation._();
}
