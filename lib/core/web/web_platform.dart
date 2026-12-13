import 'web_platform_stub.dart'
    if (dart.library.js_interop) 'web_platform_web.dart' as impl;

Future<void> setWebFullscreen(bool fullscreen) => impl.setWebFullscreen(fullscreen);

bool openWebUrl(String url) => impl.openWebUrl(url);

bool downloadWebTextFile(String filename, String content) =>
    impl.downloadWebTextFile(filename, content);
