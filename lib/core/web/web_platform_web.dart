import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

Future<void> setWebFullscreen(bool fullscreen) async {
  try {
    final doc = globalContext['document'] as JSObject?;
    if (doc == null) return;
    if (fullscreen) {
      final root = doc['documentElement'] as JSObject?;
      if (root == null) return;
      final promise = root.callMethod<JSAny?>('requestFullscreen'.toJS);
      if (promise != null && promise.isA<JSPromise>()) {
        await (promise as JSPromise).toDart;
      }
    } else {
      final active = doc['fullscreenElement'];
      if (active != null && !active.isUndefinedOrNull) {
        final promise = doc.callMethod<JSAny?>('exitFullscreen'.toJS);
        if (promise != null && promise.isA<JSPromise>()) {
          await (promise as JSPromise).toDart;
        }
      }
    }
  } catch (_) {
    // Ignore browser rejection if fullscreen wasn't invoked by a user gesture.
  }
}

bool openWebUrl(String url) {
  final parsed = Uri.tryParse(url.trim());
  if (parsed == null) return false;
  final scheme = parsed.scheme.toLowerCase();
  if ((scheme != 'http' && scheme != 'https') || parsed.host.isEmpty) {
    return false;
  }
  try {
    globalContext.callMethod<JSAny?>(
      'open'.toJS,
      parsed.toString().toJS,
      '_blank'.toJS,
      'noopener,noreferrer'.toJS,
    );
    return true;
  } catch (_) {
    return false;
  }
}

bool downloadWebTextFile(String filename, String content) {
  try {
    final doc = globalContext['document'] as JSObject?;
    final urlApi = globalContext['URL'] as JSObject?;
    if (doc == null || urlApi == null) return false;
    final blobCtor = globalContext['Blob'] as JSFunction?;
    if (blobCtor == null) return false;
    final parts = [content.toJS].toJS;
    final opts = JSObject()..['type'] = 'text/plain;charset=utf-8'.toJS;
    final blob = blobCtor.callAsConstructor<JSObject>(parts, opts);
    final objUrl = urlApi.callMethod<JSString>('createObjectURL'.toJS, blob);
    final anchor = doc.callMethod<JSObject>('createElement'.toJS, 'a'.toJS)
      ..['href'] = objUrl
      ..['download'] = filename.toJS;
    final body = doc['body'] as JSObject?;
    body?.callMethod<JSAny?>('appendChild'.toJS, anchor);
    anchor.callMethod<JSAny?>('click'.toJS);
    body?.callMethod<JSAny?>('removeChild'.toJS, anchor);
    Timer(const Duration(seconds: 2), () {
      try {
        urlApi.callMethod<JSAny?>('revokeObjectURL'.toJS, objUrl);
      } catch (_) {
        // Ignore if context is already torn down.
      }
    });
    return true;
  } catch (_) {
    return false;
  }
}
