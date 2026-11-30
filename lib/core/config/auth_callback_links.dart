abstract final class AuthCallbackLinks {
  static const host = 'pengajianam-stpm.pages.dev';
  // Retain incoming links from emails sent before the domain migration.
  static const legacyHost =
      'pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site';
  static const scheme = 'com.welljoel.pengajianam';
  static const confirmationUrl = 'https://$host/email-confirmed';

  static String confirmationRedirect(Uri? webOrigin) => webOrigin == null
      ? confirmationUrl
      : webCallback(webOrigin, recovery: false).toString();

  static bool _validWebOrigin(Uri origin) =>
      origin.host.isNotEmpty &&
      origin.userInfo.isEmpty &&
      (origin.scheme == 'https' ||
          (origin.scheme == 'http' &&
              const ['localhost', '127.0.0.1', '[::1]'].contains(origin.host)));

  static Uri webCallback(Uri origin, {required bool recovery}) {
    if (!_validWebOrigin(origin)) {
      throw ArgumentError('Web authentication requires HTTPS or localhost.');
    }
    return Uri.parse(origin.origin).replace(
      path: '/auth/callback',
      queryParameters: {'flow': recovery ? 'recovery' : 'confirmation'},
    );
  }

  static bool _isWebCallback(Uri uri, Uri origin) =>
      _validWebOrigin(origin) &&
      uri.userInfo.isEmpty &&
      uri.scheme == origin.scheme &&
      uri.host == origin.host &&
      uri.port == origin.port &&
      uri.path == '/auth/callback';

  static bool isConfirmation(Uri uri) {
    if (uri.userInfo.isNotEmpty) return false;
    if (uri.scheme == 'https' &&
        (uri.host == host || uri.host == legacyHost) &&
        uri.port == 443) {
      return uri.path == '/email-confirmed' || uri.path == '/email-confirmed/';
    }
    return uri.scheme == scheme &&
        uri.host == 'email-confirmed' &&
        !uri.hasPort &&
        (uri.path.isEmpty || uri.path == '/');
  }

  static bool isRecovery(Uri uri, {Uri? webOrigin}) {
    if (webOrigin != null) {
      return _isWebCallback(uri, webOrigin) &&
          uri.queryParameters['flow'] == 'recovery';
    }
    return uri.scheme == scheme &&
        uri.host == 'reset-password' &&
        uri.userInfo.isEmpty &&
        !uri.hasPort &&
        (uri.path.isEmpty || uri.path == '/');
  }

  static bool accepts(Uri uri, {Uri? webOrigin}) => webOrigin == null
      ? isConfirmation(uri) || isRecovery(uri)
      : _isWebCallback(uri, webOrigin);
}
