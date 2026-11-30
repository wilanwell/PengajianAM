import 'dart:async';
import 'dart:js_interop';

@JS('paBrowser.origin')
external JSString get _origin;

@JS('paBrowser.initialAuthUrl')
external JSString? get _initialAuthUrl;

@JS('paBrowser.clearAuthUrl')
external void _clearAuthUrl();

Uri? get browserOrigin => Uri.tryParse(_origin.toDart);
Uri? get initialAuthUri {
  final value = _initialAuthUrl?.toDart;
  return value == null ? null : Uri.tryParse(value);
}

void clearAuthUri() => _clearAuthUrl();

@JS('paBrowser.stateJson')
external JSString _stateJson();
@JS('paBrowser.subscribe')
external void _subscribe(JSFunction callback);
@JS('paBrowser.unsubscribe')
external void _unsubscribe(JSFunction callback);
@JS('paBrowser.install')
external JSPromise<JSAny?> _install();
@JS('paBrowser.activateUpdate')
external JSPromise<JSAny?> _update();
@JS('paBrowser.retryOffline')
external JSPromise<JSAny?> _retry();
@JS('paBrowser.withGuestLock')
external JSPromise<JSAny?> _guestLock(JSFunction action);

Stream<String> get browserPwaStates {
  late StreamController<String> controller;
  late JSFunction callback;
  controller = StreamController<String>(
    onListen: () {
      callback = (() => controller.add(_stateJson().toDart)).toJS;
      _subscribe(callback);
      controller.add(_stateJson().toDart);
    },
    onCancel: () {
      _unsubscribe(callback);
      unawaited(controller.close());
    },
  );
  return controller.stream;
}

Future<void> installPwa() async {
  await _install().toDart;
}

Future<void> updatePwa() async {
  await _update().toDart;
}

Future<void> retryPwa() async {
  await _retry().toDart;
}

Future<T> withGuestStorageLock<T>(Future<T> Function() action) async {
  late T result;
  Future<JSAny?> run() async {
    result = await action();
    return null;
  }

  await _guestLock((() => run().toJS).toJS).toDart;
  return result;
}
