Uri? get browserOrigin => null;
Uri? get initialAuthUri => null;
void clearAuthUri() {}

Stream<String> get browserPwaStates => const Stream.empty();
Future<void> installPwa() async {}
Future<void> updatePwa() async {}
Future<void> retryPwa() async {}
Future<T> withGuestStorageLock<T>(Future<T> Function() action) => action();
