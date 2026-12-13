abstract class PlatformLocalCastServer {
  bool get isSupported;
  int? get port;
  String? get host;

  Future<Uri?> start({String? bindHost});
  Uri? registerFile(String path, {required String contentType});
  void clearRegistry();
  Future<void> stop();
}

PlatformLocalCastServer createPlatformLocalCastServer() =>
    _UnsupportedLocalCastServer();

class _UnsupportedLocalCastServer implements PlatformLocalCastServer {
  @override
  bool get isSupported => false;

  @override
  int? get port => null;

  @override
  String? get host => null;

  @override
  Future<Uri?> start({String? bindHost}) async => null;

  @override
  Uri? registerFile(String path, {required String contentType}) => null;

  @override
  void clearRegistry() {}

  @override
  Future<void> stop() async {}
}
