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
