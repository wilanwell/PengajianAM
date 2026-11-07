import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/error_reporter.dart';
import '../../../../core/network/presentation/providers/network_request_executor_provider.dart';
import '../../../../core/services/supabase_client_provider.dart';
import '../../../essay_preview/essay_storage.dart';
import '../../../guest/presentation/guest_providers.dart';
import '../../../personal_practice/data/personal_practice_dependencies.dart';
import '../../data/repositories/supabase_account_deletion_repository.dart';
import '../../domain/exceptions/account_deletion_failure.dart';
import '../../domain/repositories/account_deletion_repository.dart';
import 'account_deletion_state.dart';

final accountDeletionRepositoryProvider = Provider<AccountDeletionRepository>((
  ref,
) {
  return SupabaseAccountDeletionRepository(
    ref.read(supabaseClientProvider),
    ref.read(networkRequestExecutorProvider),
  );
});

final accountDeletionSessionIdProvider = Provider<String? Function()>(
  (ref) =>
      () => ref.read(supabaseClientProvider).auth.currentUser?.id,
);
final accountDeletionLocalSignOutProvider = Provider<Future<void> Function()>(
  (ref) =>
      () => ref.read(supabaseClientProvider).auth.signOut(),
);

final accountDeletionControllerProvider =
    NotifierProvider<AccountDeletionController, AccountDeletionState>(
      AccountDeletionController.new,
    );

class AccountDeletionController extends Notifier<AccountDeletionState> {
  String? _deletedOwnerId;
  AccountDeletionRepository get _repository {
    return ref.read(accountDeletionRepositoryProvider);
  }

  @override
  AccountDeletionState build() {
    return const AccountDeletionState();
  }

  Future<bool> deleteAccount({required String currentPassword}) async {
    if (state.isDeleting) {
      return false;
    }

    if (currentPassword.trim().isEmpty) {
      state = const AccountDeletionState(
        status: AccountDeletionStatus.failure,
        errorMessage: 'Masukkan kata laluan semasa anda.',
      );

      return false;
    }

    state = const AccountDeletionState(status: AccountDeletionStatus.deleting);

    try {
      // Keep cleanup bound to the account that initiated this request.
      _deletedOwnerId = null;
      try {
        _deletedOwnerId = ref.read(accountDeletionSessionIdProvider)();
      } catch (error, stackTrace) {
        reportError(error, stackTrace);
        /* The repository still verifies the actual Auth session. */
      }
      await _repository.deleteAccount(currentPassword: currentPassword);

      state = const AccountDeletionState(status: AccountDeletionStatus.success);

      return true;
    } on AccountDeletionFailure catch (error) {
      state = AccountDeletionState(
        status: AccountDeletionStatus.failure,
        errorMessage: error.message,
      );

      return false;
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      state = const AccountDeletionState(
        status: AccountDeletionStatus.failure,
        errorMessage:
            'Akaun tidak dapat dipadamkan. '
            'Sila cuba semula.',
      );

      return false;
    }
  }

  /// Bersihkan sesi pada peranti selepas:
  ///
  /// 1. akaun berjaya dipadam pada server;
  /// 2. draft dan tetapan tempatan dibersihkan.
  Future<void> clearLocalSessionAfterDeletion() async {
    if (state.status != AccountDeletionStatus.success) return;
    final id = _deletedOwnerId;
    if (id == null) return;
    try {
      await clearEssayProgress('account:$id');
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // Continue clearing the other local archives if storage is unavailable.
    }
    try {
      await ref.read(personalPracticeStoreProvider).clearOwner('account:$id');
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // Continue the existing guest cleanup if this device write fails.
    }
    try {
      await ref.read(guestLearningStoreProvider).clearForDeletedAccount(id);
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // Server deletion remains successful if device storage is unavailable.
    }
    try {
      final current = ref.read(accountDeletionSessionIdProvider)();
      if (current == null || current == id) {
        await ref.read(accountDeletionLocalSignOutProvider)();
      }
    } catch (error, stackTrace) {
      reportError(error, stackTrace);
      // Do not change the completed server deletion result.
    }
    _deletedOwnerId = null;
  }

  void clearError() {
    if (!state.hasFailure) {
      return;
    }

    state = const AccountDeletionState();
  }

  void reset() {
    state = const AccountDeletionState();
  }
}
