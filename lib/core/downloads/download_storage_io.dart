import 'dart:async';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'download_storage.dart';

bool get isSupported => true;

Future<String> resolveDownloadsRoot() async {
  final dir = await getApplicationSupportDirectory();
  final root = Directory(p.join(dir.path, 'kikite_downloads'));
  if (!await root.exists()) {
    await root.create(recursive: true);
  }
  return root.path;
}

Future<void> ensureDirectory(String path) async {
  if (path.isEmpty) return;
  final d = Directory(path);
  if (!await d.exists()) {
    await d.create(recursive: true);
  }
}

bool fileExistsSync(String? path) {
  if (path == null || path.isEmpty) return false;
  return File(path).existsSync();
}

int fileSizeSync(String? path) {
  if (path == null || path.isEmpty) return 0;
  final f = File(path);
  if (!f.existsSync()) return 0;
  return f.lengthSync();
}

Future<void> deleteFileQuietly(String? path) async {
  if (path == null || path.isEmpty) return;
  try {
    final f = File(path);
    if (await f.exists()) {
      await f.delete();
    }
  } catch (_) {}
  try {
    final part = File('$path.part');
    if (await part.exists()) {
      await part.delete();
    }
  } catch (_) {}
}

Future<void> writeBytesAtomic(String path, List<int> bytes) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final tmp = File('$path.tmp');
  await tmp.writeAsBytes(bytes, flush: true);
  if (await file.exists()) {
    await file.delete();
  }
  await tmp.rename(path);
}

Future<DownloadFileResult> downloadToFile({
  required http.Client client,
  required Uri uri,
  required String finalPath,
  required DownloadTransferCancelToken cancelToken,
  void Function(int received, int total)? onProgress,
}) async {
  final target = File(finalPath);
  await target.parent.create(recursive: true);
  if (await target.exists() && await target.length() > 0) {
    final len = await target.length();
    onProgress?.call(len, len);
    return DownloadFileResult(finalPath: finalPath, bytes: len);
  }

  final partFile = File('$finalPath.part');
  var existingBytes = 0;
  if (await partFile.exists()) {
    existingBytes = await partFile.length();
  }

  final req = http.Request('GET', uri);
  if (existingBytes > 0) {
    req.headers['Range'] = 'bytes=$existingBytes-';
  }
  final streamed = await client.send(req);

  final resuming = streamed.statusCode == 206 && existingBytes > 0;
  if (!resuming && streamed.statusCode != 200) {
    throw HttpException('HTTP ${streamed.statusCode} downloading $uri');
  }
  if (!resuming && existingBytes > 0) {
    // Server ignored Range header and sent full 200 stream; reset .part file.
    existingBytes = 0;
  }

  final contentLen = streamed.contentLength ?? -1;
  final totalBytes = contentLen >= 0 ? existingBytes + contentLen : 0;
  var received = existingBytes;

  final sink = partFile.openWrite(
    mode: resuming ? FileMode.append : FileMode.write,
  );
  final completer = Completer<DownloadFileResult>();
  late final StreamSubscription<List<int>> sub;
  var closed = false;

  Future<void> closeSink() async {
    if (closed) return;
    closed = true;
    await sink.flush();
    await sink.close();
  }

  cancelToken.onCancel(() {
    if (!completer.isCompleted) {
      unawaited(sub.cancel());
      unawaited(closeSink());
      completer.completeError(const DownloadCancelledException());
    }
  });

  sub = streamed.stream.listen(
    (chunk) {
      if (cancelToken.cancelled) return;
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, totalBytes);
    },
    onError: (Object error, StackTrace stack) async {
      await closeSink();
      if (!completer.isCompleted) {
        completer.completeError(error, stack);
      }
    },
    onDone: () async {
      await closeSink();
      if (cancelToken.cancelled) return;
      if (await target.exists()) {
        await target.delete();
      }
      await partFile.rename(finalPath);
      final finalSize = await target.length();
      onProgress?.call(finalSize, finalSize);
      if (!completer.isCompleted) {
        completer.complete(
          DownloadFileResult(finalPath: finalPath, bytes: finalSize),
        );
      }
    },
    cancelOnError: true,
  );

  return completer.future;
}

class DownloadCancelledException implements Exception {
  const DownloadCancelledException();
  @override
  String toString() => 'Download cancelled';
}

Widget? buildLocalImage({
  required String path,
  required double width,
  required double height,
  required int cacheWidth,
  required int cacheHeight,
  required FilterQuality filterQuality,
  required Widget fallback,
}) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return Image.file(
    f,
    width: width,
    height: height,
    cacheWidth: cacheWidth,
    cacheHeight: cacheHeight,
    gaplessPlayback: true,
    filterQuality: filterQuality,
    fit: BoxFit.cover,
    errorBuilder: (_, _, _) => fallback,
  );
}
