import 'local_cast_server_stub.dart'
    if (dart.library.io) 'local_cast_server_io.dart' as impl;
import 'local_cast_server_stub.dart';

String mimeTypeForAudioFormat(String? formatOrPath) {
  final norm = (formatOrPath ?? '').trim().toLowerCase();
  if (norm.endsWith('.flac') || norm == 'flac') return 'audio/flac';
  if (norm.endsWith('.m4a') ||
      norm.endsWith('.aac') ||
      norm == 'aac' ||
      norm == 'm4a' ||
      norm == 'mp4') {
    return 'audio/mp4';
  }
  if (norm.endsWith('.opus') ||
      norm.endsWith('.ogg') ||
      norm == 'opus' ||
      norm == 'ogg') {
    return 'audio/ogg';
  }
  if (norm.endsWith('.wav') || norm == 'wav') return 'audio/wav';
  return 'audio/mpeg';
}

String mimeTypeForImagePath(String? path) {
  final norm = (path ?? '').trim().toLowerCase();
  if (norm.endsWith('.png')) return 'image/png';
  if (norm.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

/// Embedded local HTTP server used to relay downloaded tracks and cached cover
/// art to Chromecast receivers over LAN with full HTTP Range (`206`) support.
class LocalCastServer {
  LocalCastServer({PlatformLocalCastServer? platform})
    : _platform = platform ?? impl.createPlatformLocalCastServer();

  final PlatformLocalCastServer _platform;

  bool get isSupported => _platform.isSupported;
  int? get port => _platform.port;
  String? get host => _platform.host;

  Future<Uri?> start({String? bindHost}) => _platform.start(bindHost: bindHost);

  Uri? registerFile(String path, {required String contentType}) =>
      _platform.registerFile(path, contentType: contentType);

  void clearRegistry() => _platform.clearRegistry();

  Future<void> stop() => _platform.stop();
}
