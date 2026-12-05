import 'dart:js_interop';
import 'dart:js_interop_unsafe';

const _key = 'una_performance.pendingRun';

/// In a browser every run gets a page of its own: CanvasKit keeps the GPU
/// programs it has compiled for as long as the page lives, so the modes
/// measured later would not pay for the first use of a blur or a shader
/// that an earlier one compiled.
bool get canReload => true;

JSObject? get _storage {
  try {
    return globalContext.getProperty<JSObject?>('sessionStorage'.toJS);
  } on Object {
    return null;
  }
}

String? readPendingRun() {
  final storage = _storage;
  if (storage == null) return null;
  return storage.callMethod<JSString?>('getItem'.toJS, _key.toJS)?.toDart;
}

void writePendingRun(String? value) {
  final storage = _storage;
  if (storage == null) return;
  if (value == null) {
    storage.callMethod<JSAny?>('removeItem'.toJS, _key.toJS);
  } else {
    storage.callMethod<JSAny?>('setItem'.toJS, _key.toJS, value.toJS);
  }
}

void reloadPage() {
  globalContext
      .getProperty<JSObject>('location'.toJS)
      .callMethod<JSAny?>('reload'.toJS);
}
