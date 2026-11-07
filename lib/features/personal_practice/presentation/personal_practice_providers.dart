import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/error_reporter.dart';
import '../../authentication/presentation/controllers/auth_session_controller.dart';
import '../../guest/presentation/guest_providers.dart';
import '../../mistake_book/presentation/controllers/mistake_book_controller.dart';
import '../data/abk_practice_catalog.dart';
import '../data/personal_practice_dependencies.dart';
import '../data/personal_practice_repository.dart';

export '../data/personal_practice_dependencies.dart';

final abkPracticeCatalogProvider = FutureProvider(
  (ref) => AbkPracticeCatalog.load(),
);

final personalPracticeOwnerProvider = FutureProvider<String>((ref) async {
  final guest = ref.watch(guestModeProvider);
  ref.watch(
    authSessionControllerProvider.select((state) => state.session.userId),
  );
  if (guest) {
    return ref.read(guestLearningStoreProvider).access((data) {
      if (data['active'] != true || data['sealed'] == true) {
        throw StateError('Sesi tetamu telah berubah.');
      }
      return 'guest:${data['id']}';
    });
  }
  final session = ref.read(authSessionRepositoryProvider).currentSession;
  if (session == null || !session.hasValidUser) {
    throw StateError('Sesi pembelajaran tidak tersedia.');
  }
  return 'account:${session.userId}';
});

final personalPracticeRepositoryProvider =
    FutureProvider.autoDispose<PersonalPracticeRepository>((ref) async {
      var alive = true;
      ref.onDispose(() => alive = false);
      final owner = await ref.watch(personalPracticeOwnerProvider.future);
      final catalog = await ref.watch(abkPracticeCatalogProvider.future);
      final store = ref.watch(personalPracticeStoreProvider);
      final mistakes = ref.watch(mistakeBookRepositoryProvider);
      return PersonalPracticeRepository(
        owner: owner,
        catalog: catalog,
        store: store,
        mistakeBook: mistakes,
        isCurrentOwner: () async {
          if (!alive) return false;
          try {
            return await ref.read(personalPracticeOwnerProvider.future) ==
                owner;
          } catch (error, stackTrace) {
            reportError(error, stackTrace);
            return false;
          }
        },
      );
    });

final personalPracticeDashboardProvider =
    FutureProvider.autoDispose<PracticeDashboard>((ref) async {
      return (await ref.watch(
        personalPracticeRepositoryProvider.future,
      )).dashboard();
    });
