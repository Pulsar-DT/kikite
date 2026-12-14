import 'dart:js_interop';
import 'dart:js_interop_unsafe';

JSObject? _preloadAudio;
String _lastPreloadKey = '';

void preloadWebAudio(String url, {bool corsAnonymous = false}) {
  final trimmed = url.trim();
  final key = '${corsAnonymous ? 'cors:' : 'nocors:'}$trimmed';
  if (trimmed.isEmpty || key == _lastPreloadKey) return;
  _lastPreloadKey = key;
  final doc = globalContext['document'] as JSObject?;
  final el =
      _preloadAudio ??= doc?.callMethod<JSObject?>('createElement'.toJS, 'audio'.toJS);
  if (el == null) return;
  el['preload'] = 'auto'.toJS;
  el['muted'] = true.toJS;
  if (corsAnonymous) {
    el['crossOrigin'] = 'anonymous'.toJS;
  } else {
    el.callMethod<JSAny?>('removeAttribute'.toJS, 'crossorigin'.toJS);
  }
  el['src'] = trimmed.toJS;
  el.callMethod<JSAny?>('load'.toJS);
}

void clearWebAudioPreload() {
  _lastPreloadKey = '';
  final el = _preloadAudio;
  if (el != null) {
    el.callMethod<JSAny?>('removeAttribute'.toJS, 'src'.toJS);
    el.callMethod<JSAny?>('load'.toJS);
  }
  _preloadAudio = null;
}
