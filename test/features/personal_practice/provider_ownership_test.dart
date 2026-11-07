import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/entities/auth_session.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/domain/repositories/auth_session_repository.dart';
import 'package:pengajian_am_stpm_objektif/features/authentication/presentation/controllers/auth_session_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/data/guest_learning_store.dart';
import 'package:pengajian_am_stpm_objektif/features/guest/presentation/guest_providers.dart';
import 'package:pengajian_am_stpm_objektif/features/mistake_book/presentation/controllers/mistake_book_controller.dart';
import 'package:pengajian_am_stpm_objektif/features/personal_practice/presentation/personal_practice_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'personal_practice_test.dart' show loadCatalog, PracticeMistakes;

class ProbeAuth extends Fake implements AuthSessionRepository {
  @override
  AuthSession? get currentSession => null;
  @override
  Stream<AuthSession?> get authStateChanges => const Stream.empty();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'provider graph resolves offline data and invalidates the previous owner on logout',
    () async {
      SharedPreferences.setMockInitialValues({});
      final guest = GuestLearningStore();
      await guest.setActive(true);
      final container = ProviderContainer(
        overrides: [
          guestLearningStoreProvider.overrideWithValue(guest),
          authSessionRepositoryProvider.overrideWithValue(ProbeAuth()),
          mistakeBookRepositoryProvider.overrideWithValue(PracticeMistakes()),
          abkPracticeCatalogProvider.overrideWith((ref) async => loadCatalog()),
        ],
      );
      addTearDown(container.dispose);
      await container.read(guestModeProvider.notifier).restore();
      final sub = container.listen(
        personalPracticeOwnerProvider,
        (p, n) {},
        fireImmediately: true,
      );
      addTearDown(sub.close);
      final owner = await container.read(personalPracticeOwnerProvider.future);
      expect(owner, startsWith('guest:'));
      final dash = container.listen(
        personalPracticeDashboardProvider,
        (p, n) {},
        fireImmediately: true,
      );
      addTearDown(dash.close);
      final dashboard = await container.read(
        personalPracticeDashboardProvider.future,
      );
      expect(dashboard.plan.questionIds, hasLength(5));
      final previous = await container.read(
        personalPracticeRepositoryProvider.future,
      );
      await container.read(guestModeProvider.notifier).leave();
      await expectLater(
        container.read(personalPracticeOwnerProvider.future),
        throwsStateError,
      );
      await expectLater(previous.sessions(), throwsStateError);
    },
  );
}
