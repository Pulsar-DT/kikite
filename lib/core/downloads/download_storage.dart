import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'download_storage_stub.dart'
    if (dart.library.io) 'download_storage_io.dart' as impl;

class DownloadTransferCancelToken {
  bool cancelled = false;
  final List<void Function()> _listeners = [];

  void cancel() {
    if (cancelled) return;
    cancelled = true;
    for (final fn in List.of(_listeners)) {
      fn();
    }
    _listeners.clear();
  }

  void onCancel(void Function() listener) {
    if (cancelled) {
      listener();
    } else {
      _listeners.add(listener);
    }
  }
}

class DownloadFileResult {
  const DownloadFileResult({required this.finalPath, required this.bytes});

  final String finalPath;
  final int bytes;
}

abstract final class DownloadStorage {
  static bool get isSupported => impl.isSupported;

  static Future<String> resolveDownloadsRoot() => impl.resolveDownloadsRoot();

  static Future<void> ensureDirectory(String path) => impl.ensureDirectory(path);

  static bool fileExistsSync(String? path) => impl.fileExistsSync(path);

  static int fileSizeSync(String? path) => impl.fileSizeSync(path);

  static Future<void> deleteFileQuietly(String? path) =>
      impl.deleteFileQuietly(path);

  static Future<void> writeBytesAtomic(String path, List<int> bytes) =>
      impl.writeBytesAtomic(path, bytes);

  static Future<DownloadFileResult> downloadToFile({
    required http.Client client,
    required Uri uri,
    required String finalPath,
    required DownloadTransferCancelToken cancelToken,
    void Function(int received, int total)? onProgress,
  }) => impl.downloadToFile(
    client: client,
    uri: uri,
    finalPath: finalPath,
    cancelToken: cancelToken,
    onProgress: onProgress,
  );

  static Widget? buildLocalImage({
    required String path,
    required double width,
    required double height,
    required int cacheWidth,
    required int cacheHeight,
    required FilterQuality filterQuality,
    required Widget fallback,
  }) => impl.buildLocalImage(
    path: path,
    width: width,
    height: height,
    cacheWidth: cacheWidth,
    cacheHeight: cacheHeight,
    filterQuality: filterQuality,
    fallback: fallback,
  );

  static ImageProvider? localImageProvider(String path) =>
      impl.localImageProvider(path);
}
