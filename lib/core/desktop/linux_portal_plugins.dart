import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dbus/dbus.dart';
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:xdg_directories/xdg_directories.dart' as xdg;

/// Canonical desktop application ID used for XDG data/cache directories on
/// Linux so the zero-GTK Wayland + Vulkan runner reads the same vault, cache,
/// and downloads directories as the GTK runner.
const String kKikiteLinuxApplicationId = 'com.pulsar.kikite';

/// Registers zero-GTK XDG Desktop Portal implementations of
/// [PathProviderPlatform], [FileSelectorPlatform], and [UrlLauncherPlatform]
/// when running on the native Wayland + Vulkan runner
/// (`KIKITE_RUNNER=wayland-vulkan`).
void registerLinuxPortalPluginsIfNeeded() {
  if (kIsWeb || !Platform.isLinux) return;
  if (Platform.environment['KIKITE_RUNNER'] != 'wayland-vulkan') return;
  PathProviderPlatform.instance = LinuxKikitePathProvider();
  FileSelectorPlatform.instance = LinuxPortalFileSelector();
  UrlLauncherPlatform.instance = LinuxPortalUrlLauncher();
}

/// Pure-Dart, zero-GTK [PathProviderPlatform] that pins the XDG data/cache
/// subdirectory to [kKikiteLinuxApplicationId] (`com.pulsar.kikite`) instead
/// of probing `libgio-2.0.so` / `g_application_get_default()`.
class LinuxKikitePathProvider extends PathProviderPlatform {
  LinuxKikitePathProvider({
    this.applicationId = kKikiteLinuxApplicationId,
    Map<String, String>? environment,
  }) : _environment = environment ?? Platform.environment;

  final String applicationId;
  final Map<String, String> _environment;

  @override
  Future<String?> getTemporaryPath() {
    final tmp = _environment['TMPDIR'] ?? '';
    return Future<String?>.value(tmp.isEmpty ? '/tmp' : tmp);
  }

  @override
  Future<String?> getApplicationSupportPath() async {
    final directory = Directory(p.join(xdg.dataHome.path, applicationId));
    if (!directory.existsSync()) {
      await directory.create(recursive: true);
    }
    return directory.path;
  }

  @override
  Future<String?> getApplicationCachePath() async {
    final directory = Directory(p.join(xdg.cacheHome.path, applicationId));
    if (!directory.existsSync()) {
      await directory.create(recursive: true);
    }
    return directory.path;
  }

  @override
  Future<String?> getApplicationDocumentsPath() {
    return Future<String?>.value(xdg.getUserDirectory('DOCUMENTS')?.path);
  }

  @override
  Future<String?> getDownloadsPath() {
    return Future<String?>.value(xdg.getUserDirectory('DOWNLOAD')?.path);
  }
}

/// Converts a D-Bus unique sender name (e.g. `:1.42`) into the request path
/// segment required by `org.freedesktop.portal.Request`.
@visibleForTesting
String portalSenderSegment(String uniqueName) {
  final stripped = uniqueName.startsWith(':')
      ? uniqueName.substring(1)
      : uniqueName;
  return stripped.replaceAll('.', '_');
}

/// Decodes a `file://` URI returned by `org.freedesktop.portal.FileChooser`
/// into a local filesystem path, returning `null` for non-file URIs.
@visibleForTesting
String? decodePortalFileUri(String rawUri) {
  final trimmed = rawUri.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.scheme != 'file') return null;
  try {
    return uri.toFilePath();
  } catch (_) {
    return null;
  }
}

/// Encodes a filesystem path as a null-terminated byte array (`ay`) as
/// required by `org.freedesktop.portal.FileChooser`'s `current_folder` option.
@visibleForTesting
DBusArray encodePortalBytePath(String path) {
  final bytes = Uint8List.fromList(<int>[...utf8.encode(path), 0]);
  return DBusArray.byte(bytes);
}

/// Converts Flutter [XTypeGroup] filters into the `a(sa(us))` D-Bus array
/// accepted by `org.freedesktop.portal.FileChooser`.
@visibleForTesting
DBusArray? buildPortalFilters(List<XTypeGroup>? groups) {
  if (groups == null || groups.isEmpty) return null;
  final items = <DBusStruct>[];
  for (final group in groups) {
    final patterns = <DBusStruct>[];
    if (group.allowsAny) {
      patterns.add(DBusStruct([const DBusUint32(0), const DBusString('*')]));
    } else {
      for (final ext in group.extensions ?? const <String>[]) {
        final clean = ext.trim();
        if (clean.isEmpty) continue;
        final glob = clean == '*'
            ? '*'
            : (clean.startsWith('*.')
                  ? clean
                  : clean.startsWith('.')
                  ? '*$clean'
                  : '*.$clean');
        patterns.add(DBusStruct([const DBusUint32(0), DBusString(glob)]));
      }
      for (final mime in group.mimeTypes ?? const <String>[]) {
        final clean = mime.trim();
        if (clean.isEmpty) continue;
        patterns.add(DBusStruct([const DBusUint32(1), DBusString(clean)]));
      }
    }
    if (patterns.isEmpty) continue;
    final label = (group.label?.trim().isNotEmpty ?? false)
        ? group.label!.trim()
        : 'Files';
    items.add(
      DBusStruct([
        DBusString(label),
        DBusArray(
          DBusSignature('(us)'),
          patterns,
        ),
      ]),
    );
  }
  if (items.isEmpty) return null;
  return DBusArray(DBusSignature('(sa(us))'), items);
}

/// Pure-Dart, zero-GTK [FileSelectorPlatform] backed by
/// `org.freedesktop.portal.FileChooser` over the session D-Bus.
class LinuxPortalFileSelector extends FileSelectorPlatform {
  static const _portalDest = 'org.freedesktop.portal.Desktop';
  static const _portalPath = '/org/freedesktop/portal/desktop';
  static const _fileChooserIface = 'org.freedesktop.portal.FileChooser';
  static const _requestIface = 'org.freedesktop.portal.Request';

  final Random _random = Random.secure();

  String _nextHandleToken() {
    final n = _random.nextInt(1 << 30);
    return 'kikite_${pid}_${DateTime.now().microsecondsSinceEpoch}_$n';
  }

  Future<List<String>> _invokeFileChooser({
    required String method,
    required String title,
    required Map<String, DBusValue> options,
  }) async {
    final client = DBusClient.session();
    StreamSubscription<DBusSignal>? signalSub;
    try {
      final token = _nextHandleToken();
      final sender = portalSenderSegment(client.uniqueName);
      final expectedPath = DBusObjectPath(
        '/org/freedesktop/portal/desktop/request/$sender/$token',
      );
      options['handle_token'] = DBusString(token);

      final completer = Completer<List<String>>();
      final signalStream = DBusSignalStream(
        client,
        sender: _portalDest,
        interface: _requestIface,
        name: 'Response',
        path: expectedPath,
      );
      signalSub = signalStream.listen((signal) {
        if (completer.isCompleted) return;
        if (signal.values.length < 2) {
          completer.complete(const <String>[]);
          return;
        }
        final responseCode = (signal.values[0] as DBusUint32).value;
        if (responseCode != 0) {
          completer.complete(const <String>[]);
          return;
        }
        final results = (signal.values[1] as DBusDict).children;
        final urisVal = results[const DBusString('uris')];
        if (urisVal == null) {
          completer.complete(const <String>[]);
          return;
        }
        final inner = urisVal is DBusVariant ? urisVal.value : urisVal;
        final paths = <String>[];
        if (inner is DBusArray) {
          for (final entry in inner.children) {
            if (entry is DBusString) {
              final decoded = decodePortalFileUri(entry.value);
              if (decoded != null) paths.add(decoded);
            }
          }
        }
        completer.complete(paths);
      });

      final portalObject = DBusRemoteObject(
        client,
        name: _portalDest,
        path: DBusObjectPath(_portalPath),
      );
      final response = await portalObject.callMethod(
        _fileChooserIface,
        method,
        [
          const DBusString(''),
          DBusString(title),
          DBusDict.stringVariant(options),
        ],
        replySignature: DBusSignature('o'),
      );

      // Handle older portals that return a different request path than the
      // handle_token-predicted path.
      if (response.returnValues.isNotEmpty &&
          response.returnValues.first is DBusObjectPath) {
        final actualPath = response.returnValues.first as DBusObjectPath;
        if (actualPath != expectedPath && !completer.isCompleted) {
          await signalSub.cancel();
          final fallbackStream = DBusSignalStream(
            client,
            sender: _portalDest,
            interface: _requestIface,
            name: 'Response',
            path: actualPath,
          );
          signalSub = fallbackStream.listen((signal) {
            if (completer.isCompleted) return;
            if (signal.values.length < 2) {
              completer.complete(const <String>[]);
              return;
            }
            final code = (signal.values[0] as DBusUint32).value;
            if (code != 0) {
              completer.complete(const <String>[]);
              return;
            }
            final results = (signal.values[1] as DBusDict).children;
            final urisVal = results[const DBusString('uris')];
            final inner = urisVal is DBusVariant ? urisVal.value : urisVal;
            final paths = <String>[];
            if (inner is DBusArray) {
              for (final entry in inner.children) {
                if (entry is DBusString) {
                  final decoded = decodePortalFileUri(entry.value);
                  if (decoded != null) paths.add(decoded);
                }
              }
            }
            completer.complete(paths);
          });
        }
      }

      return await completer.future;
    } catch (e) {
      debugPrint('[portal] FileChooser.$method failed: $e');
      return const <String>[];
    } finally {
      await signalSub?.cancel();
      await client.close();
    }
  }

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    final options = <String, DBusValue>{
      'modal': const DBusBoolean(true),
      'multiple': const DBusBoolean(false),
    };
    if (confirmButtonText != null && confirmButtonText.isNotEmpty) {
      options['accept_label'] = DBusString(confirmButtonText);
    }
    if (initialDirectory != null && initialDirectory.isNotEmpty) {
      options['current_folder'] = encodePortalBytePath(initialDirectory);
    }
    final filters = buildPortalFilters(acceptedTypeGroups);
    if (filters != null) options['filters'] = filters;

    final paths = await _invokeFileChooser(
      method: 'OpenFile',
      title: confirmButtonText ?? 'Open File',
      options: options,
    );
    return paths.isEmpty ? null : XFile(paths.first);
  }

  @override
  Future<List<XFile>> openFiles({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    final options = <String, DBusValue>{
      'modal': const DBusBoolean(true),
      'multiple': const DBusBoolean(true),
    };
    if (confirmButtonText != null && confirmButtonText.isNotEmpty) {
      options['accept_label'] = DBusString(confirmButtonText);
    }
    if (initialDirectory != null && initialDirectory.isNotEmpty) {
      options['current_folder'] = encodePortalBytePath(initialDirectory);
    }
    final filters = buildPortalFilters(acceptedTypeGroups);
    if (filters != null) options['filters'] = filters;

    final paths = await _invokeFileChooser(
      method: 'OpenFile',
      title: confirmButtonText ?? 'Open Files',
      options: options,
    );
    return paths.map(XFile.new).toList();
  }

  @override
  Future<String?> getSavePath({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? suggestedName,
    String? confirmButtonText,
  }) async {
    final location = await getSaveLocation(
      acceptedTypeGroups: acceptedTypeGroups,
      options: SaveDialogOptions(
        initialDirectory: initialDirectory,
        suggestedName: suggestedName,
        confirmButtonText: confirmButtonText,
      ),
    );
    return location?.path;
  }

  @override
  Future<FileSaveLocation?> getSaveLocation({
    List<XTypeGroup>? acceptedTypeGroups,
    SaveDialogOptions options = const SaveDialogOptions(),
  }) async {
    final dbusOptions = <String, DBusValue>{
      'modal': const DBusBoolean(true),
    };
    if (options.confirmButtonText != null &&
        options.confirmButtonText!.isNotEmpty) {
      dbusOptions['accept_label'] = DBusString(options.confirmButtonText!);
    }
    if (options.suggestedName != null && options.suggestedName!.isNotEmpty) {
      dbusOptions['current_name'] = DBusString(options.suggestedName!);
    }
    if (options.initialDirectory != null &&
        options.initialDirectory!.isNotEmpty) {
      dbusOptions['current_folder'] = encodePortalBytePath(
        options.initialDirectory!,
      );
    }
    final filters = buildPortalFilters(acceptedTypeGroups);
    if (filters != null) dbusOptions['filters'] = filters;

    final paths = await _invokeFileChooser(
      method: 'SaveFile',
      title: options.confirmButtonText ?? 'Save File',
      options: dbusOptions,
    );
    return paths.isEmpty ? null : FileSaveLocation(paths.first);
  }

  @override
  Future<String?> getDirectoryPath({
    String? initialDirectory,
    String? confirmButtonText,
  }) {
    return getDirectoryPathWithOptions(
      FileDialogOptions(
        initialDirectory: initialDirectory,
        confirmButtonText: confirmButtonText,
      ),
    );
  }

  @override
  Future<String?> getDirectoryPathWithOptions(FileDialogOptions options) async {
    final dbusOptions = <String, DBusValue>{
      'modal': const DBusBoolean(true),
      'directory': const DBusBoolean(true),
      'multiple': const DBusBoolean(false),
    };
    if (options.confirmButtonText != null &&
        options.confirmButtonText!.isNotEmpty) {
      dbusOptions['accept_label'] = DBusString(options.confirmButtonText!);
    }
    if (options.initialDirectory != null &&
        options.initialDirectory!.isNotEmpty) {
      dbusOptions['current_folder'] = encodePortalBytePath(
        options.initialDirectory!,
      );
    }
    final paths = await _invokeFileChooser(
      method: 'OpenFile',
      title: options.confirmButtonText ?? 'Choose Folder',
      options: dbusOptions,
    );
    return paths.isEmpty ? null : paths.first;
  }

  @override
  Future<List<String>> getDirectoryPaths({
    String? initialDirectory,
    String? confirmButtonText,
  }) {
    return getDirectoryPathsWithOptions(
      FileDialogOptions(
        initialDirectory: initialDirectory,
        confirmButtonText: confirmButtonText,
      ),
    );
  }

  @override
  Future<List<String>> getDirectoryPathsWithOptions(
    FileDialogOptions options,
  ) {
    final dbusOptions = <String, DBusValue>{
      'modal': const DBusBoolean(true),
      'directory': const DBusBoolean(true),
      'multiple': const DBusBoolean(true),
    };
    if (options.confirmButtonText != null &&
        options.confirmButtonText!.isNotEmpty) {
      dbusOptions['accept_label'] = DBusString(options.confirmButtonText!);
    }
    if (options.initialDirectory != null &&
        options.initialDirectory!.isNotEmpty) {
      dbusOptions['current_folder'] = encodePortalBytePath(
        options.initialDirectory!,
      );
    }
    return _invokeFileChooser(
      method: 'OpenFile',
      title: options.confirmButtonText ?? 'Choose Folders',
      options: dbusOptions,
    );
  }
}

/// Pure-Dart, zero-GTK [UrlLauncherPlatform] backed by `org.freedesktop.portal.OpenURI`
/// with `xdg-open` fallback.
class LinuxPortalUrlLauncher extends UrlLauncherPlatform {
  @override
  final LinkDelegate? linkDelegate = null;

  @override
  Future<bool> canLaunch(String url) async {
    final uri = Uri.tryParse(url);
    return uri != null && uri.hasScheme;
  }

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) {
    return launchUrl(url, const LaunchOptions());
  }

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    try {
      await Process.start(
        'xdg-open',
        [url],
        mode: ProcessStartMode.detached,
      );
      return true;
    } catch (_) {
      // Fall back to org.freedesktop.portal.OpenURI over session D-Bus.
    }

    final client = DBusClient.session();
    try {
      final portal = DBusRemoteObject(
        client,
        name: 'org.freedesktop.portal.Desktop',
        path: DBusObjectPath('/org/freedesktop/portal/desktop'),
      );
      await portal.callMethod(
        'org.freedesktop.portal.OpenURI',
        'OpenURI',
        [
          const DBusString(''),
          DBusString(url),
          DBusDict.stringVariant(const <String, DBusValue>{}),
        ],
        replySignature: DBusSignature('o'),
      );
      return true;
    } catch (e) {
      debugPrint('[portal] OpenURI failed for $url: $e');
      return false;
    } finally {
      await client.close();
    }
  }

  @override
  Future<bool> supportsMode(PreferredLaunchMode mode) async {
    return mode == PreferredLaunchMode.platformDefault ||
        mode == PreferredLaunchMode.externalApplication;
  }

  @override
  Future<bool> supportsCloseForMode(PreferredLaunchMode mode) async => false;
}
