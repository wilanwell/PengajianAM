import 'package:flutter/material.dart';

Future<bool> showLogoutConfirmationDialog(
  BuildContext context, {
  bool isGuest = false,
}) async {
  final shouldLogout = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogContext) {
      return AlertDialog(
        key: const Key('profile-logout-confirmation-dialog'),
        icon: const Icon(Icons.logout_rounded, size: 44),
        title: Text(isGuest ? 'Kembali ke Log Masuk?' : 'Log Keluar?'),
        content: Text(
          isGuest
              ? 'Pembelajaran anda kekal pada telefon ini. Pilih Cuba tanpa akaun untuk menyambungnya kemudian.'
              : 'Anda boleh log masuk semula atau terus mencuba tanpa akaun.',
        ),
        actions: [
          TextButton(
            key: const Key('profile-logout-cancel-button'),
            onPressed: () {
              Navigator.of(dialogContext).pop(false);
            },
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            key: const Key('profile-logout-confirm-button'),
            onPressed: () {
              Navigator.of(dialogContext).pop(true);
            },
            icon: const Icon(Icons.logout_rounded),
            label: Text(isGuest ? 'Teruskan' : 'Log Keluar'),
          ),
        ],
      );
    },
  );

  return shouldLogout ?? false;
}
