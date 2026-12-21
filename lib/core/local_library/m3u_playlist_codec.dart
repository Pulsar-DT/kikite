import 'package:path/path.dart' as p;

import '../api/subsonic_models.dart';

final RegExp _windowsAbsolutePathRe = RegExp(r'^[A-Za-z]:[\\/]|^\\\\');
final RegExp _windowsFileUriPathRe = RegExp(r'^/[A-Za-z]:/');

/// Parses an `.m3u` / `.m3u8` playlist into normalized local file paths.
///
/// - Strips UTF-8 BOM if present.
/// - Ignores blank lines and `#` comment/directive lines.
/// - Decodes `file://` URIs (including percent-encoded characters).
/// - Resolves relative paths against [baseDir].
List<String> parseM3u(String content, {required String baseDir}) {
  if (content.isEmpty) return const [];

  final cleaned = content.startsWith('\uFEFF') ? content.substring(1) : content;
  final normalizedContent =
      cleaned.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

  final isWindowsBase = _windowsAbsolutePathRe.hasMatch(baseDir.trim());
  final ctx = p.Context(style: isWindowsBase ? p.Style.windows : p.Style.posix);
  final cleanBaseDir = baseDir.trim();

  final results = <String>[];
  for (final rawLine in normalizedContent.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty || line.startsWith('#')) continue;

    // Preserve Android SAF content URIs untouched.
    if (line.startsWith('content://')) {
      results.add(line);
      continue;
    }

    String entryPath;
    if (line.toLowerCase().startsWith('file://')) {
      entryPath = _decodeFileUri(line, preferWindows: isWindowsBase);
    } else {
      entryPath = line;
    }

    if (entryPath.isEmpty) continue;

    final isWinEntry = _windowsAbsolutePathRe.hasMatch(entryPath);
    if (isWinEntry) {
      final winCtx = p.Context(style: p.Style.windows);
      results.add(winCtx.normalize(entryPath));
      continue;
    }

    if (entryPath.startsWith('/')) {
      results.add(p.posix.normalize(entryPath));
      continue;
    }

    // Relative path: normalize backslashes when resolving against a POSIX base.
    final normalizedRel = isWindowsBase
        ? entryPath
        : entryPath.replaceAll('\\', '/');
    if (cleanBaseDir.isEmpty) {
      results.add(ctx.normalize(normalizedRel));
    } else {
      results.add(ctx.normalize(ctx.join(cleanBaseDir, normalizedRel)));
    }
  }

  return results;
}

/// Extracts the `#PLAYLIST:<name>` header value from an M3U/M3U8 string, if
/// present.
String? parseM3uPlaylistName(String content) {
  final cleaned = content.startsWith('\uFEFF') ? content.substring(1) : content;
  final normalized = cleaned.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  for (final rawLine in normalized.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    if (line.toUpperCase().startsWith('#PLAYLIST:')) {
      final name = line.substring('#PLAYLIST:'.length).trim();
      return name.isEmpty ? null : name;
    }
  }
  return null;
}

/// Encodes [tracks] into an Extended M3U8 (`#EXTM3U`) playlist string.
///
/// Outputs `#EXTM3U`, `#PLAYLIST:<name>` (when non-empty), and for each track
/// with a non-empty `path`: `#EXTINF:<duration>,<artist> - <title>` followed
/// by its file path.
String encodeM3u8(String playlistName, List<Track> tracks) {
  final buf = StringBuffer();
  buf.writeln('#EXTM3U');

  final cleanName = _sanitizeSingleLine(playlistName);
  if (cleanName.isNotEmpty) {
    buf.writeln('#PLAYLIST:$cleanName');
  }

  for (final track in tracks) {
    final path = track.path?.trim() ?? '';
    if (path.isEmpty) continue;

    final duration = track.duration >= 0 ? track.duration : -1;
    final artist = _sanitizeSingleLine(track.formattedArtist);
    final title = _sanitizeSingleLine(track.title);

    final String label;
    if (artist.isNotEmpty && title.isNotEmpty) {
      label = '$artist - $title';
    } else if (title.isNotEmpty) {
      label = title;
    } else if (artist.isNotEmpty) {
      label = artist;
    } else {
      label = p.basenameWithoutExtension(path.replaceAll('\\', '/'));
    }

    buf.writeln('#EXTINF:$duration,$label');
    buf.writeln(path);
  }

  return buf.toString();
}

String _sanitizeSingleLine(String value) {
  return value.replaceAll('\r', ' ').replaceAll('\n', ' ').trim();
}

String _decodeFileUri(String rawUri, {required bool preferWindows}) {
  final uri = Uri.tryParse(rawUri);
  if (uri != null && uri.scheme.toLowerCase() == 'file') {
    final decodedPath = _safeDecodeComponent(uri.path);
    final host = uri.host;
    if (_windowsFileUriPathRe.hasMatch(decodedPath)) {
      final drivePath = decodedPath.substring(1);
      return preferWindows ? drivePath.replaceAll('/', '\\') : drivePath;
    }
    if (host.isNotEmpty && host.toLowerCase() != 'localhost') {
      if (preferWindows) {
        return '\\\\$host${decodedPath.replaceAll('/', '\\')}';
      }
      return '//$host$decodedPath';
    }
    return decodedPath;
  }

  // Fallback for file:// URIs containing unescaped spaces or characters.
  var stripped = rawUri.substring('file://'.length);
  if (stripped.toLowerCase().startsWith('localhost/')) {
    stripped = stripped.substring('localhost'.length);
  }
  final decoded = _safeDecodeComponent(stripped);
  if (_windowsFileUriPathRe.hasMatch(decoded)) {
    final drivePath = decoded.substring(1);
    return preferWindows ? drivePath.replaceAll('/', '\\') : drivePath;
  }
  return decoded;
}

String _safeDecodeComponent(String input) {
  try {
    return Uri.decodeComponent(input);
  } on ArgumentError {
    return input;
  }
}
