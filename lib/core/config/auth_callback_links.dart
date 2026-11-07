abstract final class AuthCallbackLinks {
  static const host = 'pengajianam-stpm-legal.navy-rhea-0804.chatgpt.site';
  static const scheme = 'com.welljoel.pengajianam';
  static const confirmationUrl = 'https://$host/email-confirmed';

  static bool isConfirmation(Uri uri) {
    if (uri.userInfo.isNotEmpty) return false;
    if (uri.scheme == 'https' && uri.host == host && uri.port == 443) {
      return uri.path == '/email-confirmed' || uri.path == '/email-confirmed/';
    }
    return uri.scheme == scheme &&
        uri.host == 'email-confirmed' &&
        !uri.hasPort &&
        (uri.path.isEmpty || uri.path == '/');
  }

  static bool isRecovery(Uri uri) =>
      uri.scheme == scheme &&
      uri.host == 'reset-password' &&
      uri.userInfo.isEmpty &&
      !uri.hasPort &&
      (uri.path.isEmpty || uri.path == '/');

  static bool accepts(Uri uri) => isConfirmation(uri) || isRecovery(uri);
}
