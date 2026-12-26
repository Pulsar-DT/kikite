import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:kikite/core/logging/app_logger.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'download_folder_service.dart';
import 'download_storage.dart';

void _logDownloadStorageDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[download-storage] $message'));
  }
}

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
  if (path == null || path.isEmpty || path.startsWith('content://')) {
    return false;
  }
  return File(path).existsSync();
}

int fileSizeSync(String? path) {
  if (path == null || path.isEmpty || path.startsWith('content://')) return 0;
  final f = File(path);
  if (!f.existsSync()) return 0;
  return f.lengthSync();
}

Future<void> deleteFileQuietly(String? path) async {
  if (path == null || path.isEmpty) return;
  if (path.startsWith('content://')) {
    try {
      await DownloadFolderService.deleteUri(path);
    } catch (e) {
      _logDownloadStorageDebug('Ignoring error deleting SAF uri $path: $e');
    }
    return;
  }
  try {
    final f = File(path);
    if (await f.exists()) {
      await f.delete();
    }
  } catch (e) {
    _logDownloadStorageDebug('Ignoring error deleting file $path: $e');
  }
  try {
    final part = File('$path.part');
    if (await part.exists()) {
      await part.delete();
    }
  } catch (e) {
    _logDownloadStorageDebug('Ignoring error deleting part file $path.part: $e');
  }
}

Future<void> _cancelStreamQuietly(Stream<List<int>> stream) async {
  try {
    await stream.listen((_) {}, onError: (Object _) {}).cancel();
  } catch (_) {}
}

Future<void> writeBytesAtomic(String path, List<int> bytes) async {
  final file = File(path);
  await file.parent.create(recursive: true);
  final unique =
      '${DateTime.now().microsecondsSinceEpoch}.${Random().nextInt(1 << 30)}';
  final tmp = File('$path.$unique.tmp');
  try {
    await tmp.writeAsBytes(bytes, flush: true);
    if (await file.exists()) {
      try {
        await file.delete();
      } on PathNotFoundException {
        // Another concurrent writer may have already deleted or replaced it.
      }
    }
    await tmp.rename(path);
  } catch (_) {
    try {
      if (await tmp.exists()) {
        await tmp.delete();
      }
    } catch (_) {}
    rethrow;
  }
}

const Duration _downloadResponseTimeout = Duration(seconds: 30);
const Duration _downloadChunkTimeout = Duration(seconds: 60);

Future<DownloadFileResult> downloadToFile({
  required http.Client client,
  required Uri uri,
  required String finalPath,
  required DownloadTransferCancelToken cancelToken,
  void Function(int received, int total)? onProgress,
  bool allowResume = true,
}) async {
  final target = File(finalPath);
  await target.parent.create(recursive: true);
  if (await target.exists() && await target.length() > 0) {
    final len = await target.length();
    onProgress?.call(len, len);
    return DownloadFileResult(finalPath: finalPath, bytes: len);
  }

  final reqFmt = uri.queryParameters['format']?.trim().toLowerCase();
  final isTranscoded = reqFmt != null && reqFmt.isNotEmpty && reqFmt != 'raw';
  final canResume = allowResume && !isTranscoded;

  final partFile = File('$finalPath.part');
  var existingBytes = 0;
  if (await partFile.exists()) {
    if (canResume) {
      existingBytes = await partFile.length();
    } else {
      try {
        await partFile.delete();
      } catch (e) {
        _logDownloadStorageDebug(
          'Ignoring error truncating non-resumable part file $finalPath.part: $e',
        );
      }
    }
  }

  if (cancelToken.cancelled) {
    throw const DownloadCancelledException();
  }

  late http.StreamedResponse streamed;
  var resuming = false;
  for (var attempt = 0; attempt < 2; attempt++) {
    final req = http.Request('GET', uri);
    if (existingBytes > 0) {
      req.headers['Range'] = 'bytes=$existingBytes-';
    }
    streamed = await client.send(req).timeout(_downloadResponseTimeout);
    if (cancelToken.cancelled) {
      await _cancelStreamQuietly(streamed.stream);
      throw const DownloadCancelledException();
    }

    if (streamed.statusCode == 416 && existingBytes > 0 && attempt == 0) {
      await _cancelStreamQuietly(streamed.stream);
      try {
        if (await partFile.exists()) {
          await partFile.delete();
        }
      } catch (e) {
        _logDownloadStorageDebug(
          'Ignoring error deleting stale part file after HTTP 416: $e',
        );
      }
      existingBytes = 0;
      continue;
    }

    if (streamed.statusCode == 206 && existingBytes > 0) {
      final contentRange =
          streamed.headers['content-range']?.trim().toLowerCase() ?? '';
      final expectedPrefix = 'bytes $existingBytes-';
      if (contentRange.startsWith(expectedPrefix)) {
        resuming = true;
      } else {
        await _cancelStreamQuietly(streamed.stream);
        try {
          if (await partFile.exists()) {
            await partFile.delete();
          }
        } catch (e) {
          _logDownloadStorageDebug(
            'Ignoring error deleting stale part file after mismatched Content-Range: $e',
          );
        }
        existingBytes = 0;
        if (attempt == 0) {
          continue;
        }
        final safeUri =
            (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty
            ? '${uri.origin}${uri.path}'
            : uri.path;
        throw HttpException(
          'Invalid Content-Range "$contentRange" downloading $safeUri',
        );
      }
    } else {
      resuming = false;
    }

    if (!resuming && streamed.statusCode != 200) {
      await _cancelStreamQuietly(streamed.stream);
      final safeUri =
          (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty
          ? '${uri.origin}${uri.path}'
          : uri.path;
      throw HttpException('HTTP ${streamed.statusCode} downloading $safeUri');
    }
    break;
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
  // Cancelled in cancelToken.onCancel and onDone/onError.
  // ignore: cancel_subscriptions
  StreamSubscription<List<int>>? sub;
  var closed = false;

  Future<void> closeSink() async {
    if (closed) return;
    closed = true;
    await sink.flush();
    await sink.close();
  }

  unawaited(
    sink.done.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) async {
        closed = true;
        final activeSub = sub;
        sub = null;
        if (activeSub != null) {
          try {
            await activeSub.cancel();
          } catch (_) {}
        }
        if (!completer.isCompleted) {
          completer.completeError(error, stack);
        }
      },
    ),
  );

  cancelToken.onCancel(() {
    if (!completer.isCompleted) {
      unawaited(() async {
        try {
          final activeSub = sub;
          sub = null;
          if (activeSub != null) {
            await activeSub.cancel();
          }
        } catch (e) {
          _logDownloadStorageDebug(
            'Ignoring error cancelling download stream: $e',
          );
        }
        try {
          await closeSink();
        } catch (e) {
          _logDownloadStorageDebug(
            'Ignoring error closing download sink after cancel: $e',
          );
        }
        if (!completer.isCompleted) {
          completer.completeError(const DownloadCancelledException());
        }
      }());
    }
  });

  if (cancelToken.cancelled) {
    unawaited(_cancelStreamQuietly(streamed.stream));
    return completer.future;
  }

  sub = streamed.stream.timeout(_downloadChunkTimeout).listen(
    (chunk) {
      if (cancelToken.cancelled || closed) return;
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, totalBytes);
    },
    onError: (Object error, StackTrace stack) async {
      try {
        await closeSink();
      } catch (e) {
        _logDownloadStorageDebug(
          'Ignoring error closing download sink after stream error: $e',
        );
      }
      if (!completer.isCompleted) {
        completer.completeError(error, stack);
      }
    },
    onDone: () async {
      try {
        await closeSink();
        if (cancelToken.cancelled) return;
        final partSize = await partFile.exists() ? await partFile.length() : 0;
        if ((totalBytes > 0 && received < totalBytes) || partSize <= 0) {
          if (partSize <= 0) {
            try {
              if (await partFile.exists()) {
                await partFile.delete();
              }
            } catch (_) {}
          }
          final safeUri =
              (uri.scheme == 'http' || uri.scheme == 'https') &&
                  uri.host.isNotEmpty
              ? '${uri.origin}${uri.path}'
              : uri.path;
          throw HttpException(
            'Incomplete download ($received/$totalBytes bytes, file=$partSize bytes) from $safeUri',
          );
        }
        if (await target.exists()) {
          await target.delete();
        }
        await partFile.rename(finalPath);
        final finalSize = await target.length();
        if (!completer.isCompleted) {
          completer.complete(
            DownloadFileResult(finalPath: finalPath, bytes: finalSize),
          );
        }
      } catch (e, st) {
        if (!completer.isCompleted) {
          completer.completeError(e, st);
        }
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
  if (path.isEmpty || path.startsWith('content://')) return null;
  return Image.file(
    File(path),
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

ImageProvider? localImageProvider(String path) {
  if (path.isEmpty || path.startsWith('content://')) return null;
  return FileImage(File(path));
}
