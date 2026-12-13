import 'web_audio_preload_stub.dart'
    if (dart.library.js_interop) 'web_audio_preload_web.dart' as impl;

/// Warms browser cache for the upcoming track URL on Web to reduce transition gaps.
void preloadWebAudio(String url) => impl.preloadWebAudio(url);

void clearWebAudioPreload() => impl.clearWebAudioPreload();
