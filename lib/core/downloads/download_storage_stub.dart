import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import 'download_storage.dart';

bool get isSupported => false;

Future<String> resolveDownloadsRoot() async => '';

Future<void> ensureDirectory(String path) async {}

bool fileExistsSync(String? path) => false;

int fileSizeSync(String? path) => 0;

Future<void> deleteFileQuietly(String? path) async {}

Future<void> writeBytesAtomic(String path, List<int> bytes) async {}

Future<DownloadFileResult> downloadToFile({
  required http.Client client,
  required Uri uri,
  required String finalPath,
  required DownloadTransferCancelToken cancelToken,
  void Function(int received, int total)? onProgress,
}) {
  throw UnsupportedError('Offline downloads are not supported on Web');
}

Widget? buildLocalImage({
  required String path,
  required double width,
  required double height,
  required int cacheWidth,
  required int cacheHeight,
  required FilterQuality filterQuality,
  required Widget fallback,
}) => null;

ImageProvider? localImageProvider(String path) => null;
