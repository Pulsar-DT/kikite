import 'dart:js_interop';
import 'dart:js_interop_unsafe';

JSObject? _preloadAudio;
String _lastPreloadedUrl = '';

void preloadWebAudio(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty || trimmed == _lastPreloadedUrl) return;
  _lastPreloadedUrl = trimmed;
  final doc = globalContext['document'] as JSObject?;
  final el =
      _preloadAudio ??= doc?.callMethod<JSObject?>('createElement'.toJS, 'audio'.toJS);
  if (el == null) return;
  el['preload'] = 'auto'.toJS;
  el['muted'] = true.toJS;
  el['src'] = trimmed.toJS;
  el.callMethod<JSAny?>('load'.toJS);
}

void clearWebAudioPreload() {
  _lastPreloadedUrl = '';
  _preloadAudio?.callMethod<JSAny?>('removeAttribute'.toJS, 'src'.toJS);
  _preloadAudio = null;
}
