import 'dart:js_interop';
import 'dart:js_interop_unsafe';

/// What a page can read about the device it runs on. Each may be missing
/// or generic: Safari reports no memory and names every GPU "Apple GPU",
/// and browsers round or cap the core count.
Map<String, Object?> browserSignals() {
  final result = <String, Object?>{};
  Object? read(JSObject object, String key) {
    try {
      return object.getProperty<JSAny?>(key.toJS)?.dartify();
    } on Object {
      return null;
    }
  }

  final navigator = globalContext.getProperty<JSObject?>('navigator'.toJS);
  if (navigator != null) {
    result['userAgent'] = read(navigator, 'userAgent');
    result['hardwareConcurrency'] = read(navigator, 'hardwareConcurrency');
    result['deviceMemory'] = read(navigator, 'deviceMemory');
  }

  try {
    final document = globalContext.getProperty<JSObject>('document'.toJS);
    final canvas = document.callMethod<JSObject>(
      'createElement'.toJS,
      'canvas'.toJS,
    );
    final gl =
        canvas.callMethod<JSObject?>('getContext'.toJS, 'webgl2'.toJS) ??
        canvas.callMethod<JSObject?>('getContext'.toJS, 'webgl'.toJS);
    if (gl != null) {
      Object? parameter(int name) =>
          gl.callMethod<JSAny?>('getParameter'.toJS, name.toJS)?.dartify();
      final info = gl.callMethod<JSObject?>(
        'getExtension'.toJS,
        'WEBGL_debug_renderer_info'.toJS,
      );
      // UNMASKED_VENDOR_WEBGL, UNMASKED_RENDERER_WEBGL; else VENDOR,
      // RENDERER.
      result['gpuVendor'] = parameter(info != null ? 0x9245 : 0x1F00);
      result['gpuRenderer'] = parameter(info != null ? 0x9246 : 0x1F01);
      result['maxTextureSize'] = parameter(0x0D33); // MAX_TEXTURE_SIZE
      // Give the context back: Safari allows only a few at once.
      gl
          .callMethod<JSObject?>(
            'getExtension'.toJS,
            'WEBGL_lose_context'.toJS,
          )
          ?.callMethod<JSAny?>('loseContext'.toJS);
    }
  } on Object {
    // A page may be denied WebGL; the rest still says something.
  }
  return result;
}
