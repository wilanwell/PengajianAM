import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/errors/error_reporter.dart';
import '../../../core/services/supabase_client_provider.dart';
import '../../personal_practice/data/personal_practice_dependencies.dart';
import '../data/guest_learning_repository.dart';
import '../data/guest_learning_store.dart';

final guestLearningStoreProvider = Provider((ref) => GuestLearningStore());
final guestLearningRepositoryProvider = Provider(
  (ref) => GuestLearningRepository(ref.read(guestLearningStoreProvider)),
);

abstract interface class GuestImportGateway {
  String? get currentUserId;
  Future<Object?> importAttempts(String userId, List<dynamic> attempts);
}

class SupabaseGuestImportGateway implements GuestImportGateway {
  SupabaseGuestImportGateway(this.client);
  final SupabaseClient client;
  @override
  String? get currentUserId => client.auth.currentUser?.id;
  @override
  Future<Object?> importAttempts(String userId, List<dynamic> attempts) =>
      client.rpc(
        'import_my_guest_learning',
        params: {'p_owner_id': userId, 'p_attempts': attempts},
      );
}

final guestImportGatewayProvider = Provider<GuestImportGateway>(
  (ref) => SupabaseGuestImportGateway(ref.read(supabaseClientProvider)),
);
final guestModeProvider = NotifierProvider<GuestModeController, bool>(
  GuestModeController.new,
);

class GuestModeController extends Notifier<bool> {
  @override
  bool build() => false;
  Future<void> enter() async {
    await ref.read(guestLearningStoreProvider).setActive(true);
    state = true;
  }

  Future<bool> restore() async {
    state = await ref.read(guestLearningStoreProvider).active;
    return state;
  }

  Future<void> leave() async {
    await ref.read(guestLearningStoreProvider).setActive(false);
    state = false;
  }
}

/// A failed import never blocks account access or deletes the local journal.
/// Retrying the same journal is safe because the server deduplicates attempt IDs.
final guestTransferProvider =
    NotifierProvider<GuestTransferController, String?>(
      GuestTransferController.new,
    );

class GuestTransferController extends Notifier<String?> {
  Future<void>? _inFlight;
  @override
  String? build() => null;
  Future<void> transfer(String userId) =>
      _inFlight ??= _transfer(userId).whenComplete(() => _inFlight = null);
  Future<void> _transfer(String userId) async {
    final store = ref.read(guestLearningStoreProvider);
    try {
      await ref.read(guestModeProvider.notifier).leave();
      final pending = await store.pendingTransfer(userId);
      if (pending == null) {
        state = await store.hasPendingForOtherAccount(userId)
            ? 'Kemajuan tetamu menunggu akaun yang didaftarkan sebelumnya. Log masuk dengan akaun itu untuk memindahkannya.'
            : null;
        return;
      }
      final attempts = pending['attempts'] as List;
      if (attempts.isNotEmpty) {
        final gateway = ref.read(guestImportGatewayProvider);
        if (gateway.currentUserId != userId) {
          throw StateError('Sesi berubah.');
        }
        for (var offset = 0; offset < attempts.length; offset += 50) {
          final batch = attempts.skip(offset).take(50).toList();
          final result = await gateway
              .importAttempts(userId, batch)
              .timeout(const Duration(seconds: 45));
          if (gateway.currentUserId != userId ||
              result is! Map ||
              result['acceptedCount'] != batch.length) {
            throw StateError('Pemindahan belum disahkan.');
          }
        }
      }
      if (ref.read(guestImportGatewayProvider).currentUserId != userId) {
        throw StateError('Sesi berubah.');
      }
      await ref
          .read(personalPracticeStoreProvider)
          .migrateGuest(pending['id'] as String, userId);
      if (ref.read(guestImportGatewayProvider).currentUserId != userId) {
        throw StateError('Sesi berubah.');
      }
      await store.acknowledgeTransfer(userId, pending['id']);
      state = null;
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      state =
          'Kemajuan tetamu masih disimpan pada telefon. Pemindahan belum selesai.';
    }
  }
}
