import 'web_audio_preload_stub.dart'
    if (dart.library.js_interop) 'web_audio_preload_web.dart' as impl;

/// Warms browser cache for the upcoming track URL on Web to reduce transition gaps.
void preloadWebAudio(String url, {bool corsAnonymous = false}) =>
    impl.preloadWebAudio(url, corsAnonymous: corsAnonymous);

void clearWebAudioPreload() => impl.clearWebAudioPreload();
