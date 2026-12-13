import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:http/http.dart' as http;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';

void _invalidateLibraryCaches(WidgetRef ref, String serverId) {
  ref.read(serverCacheProvider).invalidate(serverId, 'homeFeed');
  ref.read(serverCacheProvider).invalidate(serverId, 'libraryOverview');
  ref.invalidate(onzokuUploadLibraryProvider);
  ref.invalidate(onzokuAdminLibrariesProvider);
  ref.invalidate(musicFoldersProvider);
  ref.invalidate(homeFeedProvider);
  ref.invalidate(libraryOverviewProvider);
}

/// Opens a dialog that downloads tracks from a remote share and uploads them
/// into the currently signed-in server's library (`upload.view`).
Future<void> showShareUploadDialog(
  BuildContext context,
  WidgetRef ref, {
  required ShareInfo share,
  required ShareKind kind,
  required String shareBaseUrl,
  String sharePassword = '',
  http.Client? httpClient,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _ShareUploadDialog(
      share: share,
      kind: kind,
      shareBaseUrl: shareBaseUrl,
      sharePassword: sharePassword,
      httpClient: httpClient,
    ),
  );
}

/// Builds a safe audio filename for uploading a remote shared [track].
String buildShareUploadFilename(
  Track track,
  Map<String, String> responseHeaders,
) {
  var ext = track.suffix.trim().toLowerCase().replaceAll('.', '');
  if (ext.isEmpty) {
    final cd = responseHeaders['content-disposition'] ?? '';
    final m = RegExp(r'filename="?([^";]+)"?', caseSensitive: false).firstMatch(cd);
    final headerName = m?.group(1) ?? '';
    final headerExt = p.extension(headerName).replaceFirst('.', '').toLowerCase();
    if (headerExt.isNotEmpty) {
      ext = headerExt;
    }
  }
  if (ext.isEmpty) {
    final ct = (responseHeaders['content-type'] ?? '').toLowerCase();
    if (ct.contains('flac')) {
      ext = 'flac';
    } else if (ct.contains('ogg')) {
      ext = 'ogg';
    } else if (ct.contains('opus')) {
      ext = 'opus';
    } else if (ct.contains('mp4') || ct.contains('aac')) {
      ext = 'm4a';
    } else if (ct.contains('wav')) {
      ext = 'wav';
    } else {
      ext = 'mp3';
    }
  }
  final rawTitle = track.title.trim().isNotEmpty ? track.title.trim() : track.id;
  final safeTitle = rawTitle.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  final prefix = track.track > 0 ? '${track.track.toString().padLeft(2, '0')} - ' : '';
  return '$prefix$safeTitle.$ext';
}

/// Opens the Music Upload dialog.
Future<void> showUploadDialog(
  BuildContext context,
  WidgetRef ref, {
  String? initialFolderId,
}) async {
  await showDialog<void>(
    context: context,
    builder: (_) => _UploadDialog(initialFolderId: initialFolderId),
  );
}

class _UploadDialog extends ConsumerStatefulWidget {
  const _UploadDialog({this.initialFolderId});

  final String? initialFolderId;

  @override
  ConsumerState<_UploadDialog> createState() => _UploadDialogState();
}

class _UploadDialogState extends ConsumerState<_UploadDialog> {
  final TextEditingController _pathsCtrl = TextEditingController();
  final Map<String, XFile> _pickedFiles = {};
  String? _selectedFolderId;
  bool _uploading = false;
  int _doneCount = 0;
  int _totalCount = 0;
  final List<String> _logLines = [];
  int _tab = 0; // 0 = Upload, 1 = Manage
  String? _actionStatus;
  int? _browsingLibId;
  String? _browsingLibName;
  bool _loadingAlbums = false;
  List<Album> _browsedAlbums = const [];
  int _browseSeq = 0;

  @override
  void initState() {
    super.initState();
    _selectedFolderId = widget.initialFolderId ?? '';
  }

  @override
  void dispose() {
    _pathsCtrl.dispose();
    super.dispose();
  }

  Future<void> _browseLibraryAlbums(int libId, String libName) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    final seq = ++_browseSeq;
    setState(() {
      _browsingLibId = libId;
      _browsingLibName = libName;
      _loadingAlbums = true;
      _browsedAlbums = const [];
    });
    try {
      final albums = await client.getAlbumList2(
        type: 'newest',
        size: 30,
        musicFolderId: '$libId',
      );
      if (!mounted || seq != _browseSeq) return;
      setState(() {
        _browsedAlbums = albums;
        _loadingAlbums = false;
      });
    } catch (e) {
      if (!mounted || seq != _browseSeq) return;
      setState(() {
        _loadingAlbums = false;
        _actionStatus = 'Failed to list albums: $e';
      });
    }
  }

  Future<void> _runLibAction(
    String message,
    Future<void> Function(SubsonicClient client) op,
  ) async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) return;
    setState(() => _actionStatus = null);
    try {
      await op(client);
      if (!mounted) return;
      ref.read(serverCacheProvider).invalidate(srv.id, 'homeFeed');
      ref.read(serverCacheProvider).invalidate(srv.id, 'libraryOverview');
      ref.invalidate(onzokuUploadLibraryProvider);
      ref.invalidate(onzokuAdminLibrariesProvider);
      ref.invalidate(musicFoldersProvider);
      ref.invalidate(homeFeedProvider);
      ref.invalidate(libraryOverviewProvider);
      setState(() => _actionStatus = message);
    } on SubsonicException catch (e) {
      if (mounted) {
        setState(() => _actionStatus = 'Error: ${e.message}');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _actionStatus = 'Error: $e');
      }
    }
  }

  Future<void> _pickNativeFiles() async {
    const audioGroup = XTypeGroup(
      label: 'Audio & Archives',
      extensions: [
        'flac',
        'mp3',
        'ogg',
        'opus',
        'm4a',
        'aac',
        'wav',
        'aiff',
        'ape',
        'wv',
        'dsf',
        'zip',
        'tar',
        'tgz',
        'tbz2',
      ],
    );
    try {
      final files = await openFiles(acceptedTypeGroups: const [audioGroup]);
      if (files.isNotEmpty && mounted) {
        final keys = <String>[];
        for (final f in files) {
          final key = f.path.isNotEmpty ? f.path : f.name;
          if (key.isEmpty) continue;
          _pickedFiles[key] = f;
          keys.add(key);
        }
        if (keys.isNotEmpty) {
          setState(() {
            final existing = _pathsCtrl.text.trim();
            final added = keys.join('\n');
            _pathsCtrl.text = existing.isEmpty ? added : '$existing\n$added';
          });
        }
      }
      return;
    } catch (_) {
      // Fallback to OS chooser utilities on Linux if portal is unavailable.
    }

    if (!kIsWeb && Platform.isLinux) {
      for (final cmd in const [
        ('kdialog', ['--getopenfilename', '--multiple', '--separate-output']),
        ('zenity', ['--file-selection', '--multiple', '--separator=\n']),
      ]) {
        try {
          final which = await Process.run('which', [cmd.$1]);
          if (which.exitCode != 0) continue;
          final res = await Process.run(cmd.$1, cmd.$2);
          if (res.exitCode == 0) {
            final raw = res.stdout.toString().trim();
            if (raw.isNotEmpty && mounted) {
              setState(() {
                final existing = _pathsCtrl.text.trim();
                _pathsCtrl.text = existing.isEmpty ? raw : '$existing\n$raw';
              });
            }
          }
          return;
        } catch (_) {
        }
      }
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Native file dialog unavailable here — paste file paths below (one per line).',
          ),
        ),
      );
    }
  }

  Future<void> _startUpload() async {
    final paths = _pathsCtrl.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    if (paths.isEmpty) return;

    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null) return;

    setState(() {
      _uploading = true;
      _doneCount = 0;
      _totalCount = paths.length;
      _logLines.clear();
    });

    for (final filePath in paths) {
      final picked = _pickedFiles[filePath];
      final name = picked != null && picked.name.isNotEmpty
          ? p.basename(picked.name)
          : p.basename(filePath);
      try {
        final Uint8List bytes;
        if (picked != null) {
          bytes = await picked.readAsBytes();
        } else if (kIsWeb) {
          _logLines.add('SKIP $name: pick the file using Browse on Web');
          continue;
        } else {
          final file = File(filePath);
          if (!await file.exists()) {
            _logLines.add('SKIP $name: file does not exist');
            continue;
          }
          bytes = await file.readAsBytes();
        }
        final res = await client.uploadFile(
          filename: name,
          bytes: bytes,
          folderId: _selectedFolderId,
        );
        for (final up in res.uploads) {
          _logLines.add(
            'OK ${up.title.isNotEmpty ? up.title : name} (${up.suffix.toUpperCase()})',
          );
        }
        for (final sk in res.skipped) {
          _logLines.add('SKIP ${sk.name}: ${sk.reason}');
        }
        if (res.uploads.isEmpty && res.skipped.isEmpty) {
          _logLines.add('OK $name uploaded');
        }
      } on SubsonicException catch (e) {
        _logLines.add('FAIL $name: ${e.message}');
      } catch (e) {
        _logLines.add('FAIL $name: $e');
      } finally {
        if (mounted) {
          setState(() {
            _doneCount++;
          });
        }
      }
    }

    if (!mounted) return;
    ref.read(serverCacheProvider).invalidate(srv.id, 'homeFeed');
    ref.read(serverCacheProvider).invalidate(srv.id, 'libraryOverview');
    ref.invalidate(homeFeedProvider);
    ref.invalidate(libraryOverviewProvider);
    ref.invalidate(onzokuUploadLibraryProvider);
    ref.invalidate(onzokuAdminLibrariesProvider);
    setState(() => _uploading = false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final isOnzoku = srv?.isOnzoku == true;
    final isAdmin = srv?.isAdmin == true;
    final foldersAsync = ref.watch(musicFoldersProvider);

    return Dialog(
      backgroundColor: c.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 640),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.upload, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Text(
                    isOnzoku ? 'Upload & manage music' : 'Upload music',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed:
                        _uploading ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              if (isOnzoku) ...[
                const SizedBox(height: AppTokens.spaceSm),
                SegmentedButton<int>(
                  segments: [
                    const ButtonSegment(
                      value: 0,
                      label: Text('Upload files'),
                      icon: Icon(LucideIcons.uploadCloud, size: 15),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text(
                        isAdmin ? 'Manage uploads' : 'My upload library',
                      ),
                      icon: const Icon(LucideIcons.folderCog, size: 15),
                    ),
                  ],
                  selected: {_tab},
                  onSelectionChanged: _uploading
                      ? null
                      : (v) => setState(() => _tab = v.first),
                ),
              ],
              const SizedBox(height: AppTokens.spaceMd),
              if (_tab == 0 || !isOnzoku) ...[
                foldersAsync.when(
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                  data: (folders) {
                    // '' sends no sid: the server picks its default (Onzoku:
                    // the caller's own upload library). Library ids below are
                    // resolved by Onzoku as that library's root.
                    return DropdownButtonFormField<String>(
                      initialValue: _selectedFolderId,
                      decoration: const InputDecoration(
                        labelText: 'Upload destination',
                      ),
                      items: [
                        DropdownMenuItem(
                          value: '',
                          child: Text(
                            isOnzoku
                                ? 'Your upload library'
                                : 'Server default',
                          ),
                        ),
                        for (final f in folders)
                          DropdownMenuItem(value: f.id, child: Text(f.name)),
                      ],
                      onChanged: _uploading
                          ? null
                          : (v) => setState(() => _selectedFolderId = v),
                    );
                  },
                ),
                const SizedBox(height: AppTokens.spaceMd),
                TextField(
                  controller: _pathsCtrl,
                  maxLines: 4,
                  enabled: !_uploading,
                  decoration: const InputDecoration(
                    labelText: 'Audio file or archive paths (one per line)',
                    hintText: '/path/to/track.flac\n/path/to/album.zip',
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
                Row(
                  children: [
                    OutlinedButton.icon(
                      onPressed: _uploading ? null : _pickNativeFiles,
                      icon: const Icon(LucideIcons.folderOpen, size: 15),
                      label: const Text('Browse…'),
                    ),
                    const Spacer(),
                    FilledButton.icon(
                      onPressed: _uploading ? null : _startUpload,
                      icon: const Icon(LucideIcons.uploadCloud, size: 16),
                      label: Text(
                        _uploading
                            ? 'Uploading $_doneCount/$_totalCount…'
                            : 'Upload',
                      ),
                    ),
                  ],
                ),
                if (_uploading && _totalCount > 0) ...[
                  const SizedBox(height: AppTokens.spaceSm),
                  LinearProgressIndicator(value: _doneCount / _totalCount),
                ],
                if (_logLines.isNotEmpty) ...[
                  const SizedBox(height: AppTokens.spaceMd),
                  _UploadLogView(lines: _logLines),
                ],
              ] else
                Flexible(
                  child: _ManageUploadsPane(
                    isAdmin: isAdmin,
                    actionStatus: _actionStatus,
                    browsingLibId: _browsingLibId,
                    browsingLibName: _browsingLibName,
                    loadingAlbums: _loadingAlbums,
                    browsedAlbums: _browsedAlbums,
                    onBrowse: _browseLibraryAlbums,
                    onRunAction: _runLibAction,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ManageUploadsPane extends ConsumerWidget {
  const _ManageUploadsPane({
    required this.isAdmin,
    required this.actionStatus,
    required this.browsingLibId,
    required this.browsingLibName,
    required this.loadingAlbums,
    required this.browsedAlbums,
    required this.onBrowse,
    required this.onRunAction,
  });

  final bool isAdmin;
  final String? actionStatus;
  final int? browsingLibId;
  final String? browsingLibName;
  final bool loadingAlbums;
  final List<Album> browsedAlbums;
  final Future<void> Function(int libId, String libName) onBrowse;
  final Future<void> Function(
    String message,
    Future<void> Function(SubsonicClient client) op,
  ) onRunAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final ownAsync = ref.watch(onzokuUploadLibraryProvider);
    final adminLibsAsync = isAdmin ? ref.watch(onzokuAdminLibrariesProvider) : null;

    return ListView(
      shrinkWrap: true,
      children: [
        if (actionStatus != null) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            margin: const EdgeInsets.only(bottom: AppTokens.spaceSm),
            decoration: BoxDecoration(
              color: actionStatus!.startsWith('Error:')
                  ? c.err.withValues(alpha: 0.14)
                  : c.accentDim,
              borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            ),
            child: Text(
              actionStatus!,
              style: TextStyle(
                fontSize: 12,
                color: actionStatus!.startsWith('Error:') ? c.err : c.accent,
              ),
            ),
          ),
        ],
        Text(
          'Your upload library',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: c.dim,
          ),
        ),
        const SizedBox(height: 6),
        ownAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (e, _) => Text(
            'Could not load upload library: $e',
            style: TextStyle(color: c.err, fontSize: 12),
          ),
          data: (own) {
            if (own == null) {
              return Container(
                padding: const EdgeInsets.all(AppTokens.spaceMd),
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  border: Border.all(color: c.line),
                ),
                child: Text(
                  'No personal upload library created yet — upload a track to create one.',
                  style: TextStyle(color: c.dim, fontSize: 12),
                ),
              );
            }
            return Container(
              padding: const EdgeInsets.all(AppTokens.spaceMd),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: c.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          own.name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: own.shared
                              ? c.accentDim
                              : c.text.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          own.shared ? 'Public to all' : 'Private',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: own.shared ? c.accent : c.dim,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${own.songs} songs · ${own.accessCount}/${own.userCount} users',
                    style: TextStyle(fontSize: 11.5, color: c.dim),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => onRunAction(
                          'Force scan started for ${own.name}',
                          (cl) => cl.forceScanOnzokuLibrary(own.id),
                        ),
                        icon: const Icon(LucideIcons.refreshCw, size: 13),
                        label: const Text('Scan'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => onRunAction(
                          own.shared
                              ? '${own.name} is now private'
                              : '${own.name} is now visible to all users',
                          (cl) => cl.setOnzokuUploadLibraryShared(!own.shared),
                        ),
                        icon: Icon(
                          own.shared ? LucideIcons.lock : LucideIcons.globe,
                          size: 13,
                        ),
                        label: Text(
                          own.shared ? 'Make private' : 'Make public to all',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => onBrowse(own.id, own.name),
                        icon: const Icon(LucideIcons.disc3, size: 13),
                        label: const Text('Browse'),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
        if (isAdmin && adminLibsAsync != null) ...[
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            "All users' upload libraries (Admin)",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: c.dim,
            ),
          ),
          const SizedBox(height: 6),
          adminLibsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text(
              'Could not load admin upload libraries: $e',
              style: TextStyle(color: c.err, fontSize: 12),
            ),
            data: (libs) {
              if (libs.isEmpty) {
                return Text(
                  'No per-user upload libraries found.',
                  style: TextStyle(color: c.dim, fontSize: 12),
                );
              }
              return Column(
                children: [
                  for (final lib in libs)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(AppTokens.spaceSm + 4),
                      decoration: BoxDecoration(
                        color: c.card,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${lib.name} · @${lib.owner}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${lib.songs} songs · ${lib.albums} albums · ${lib.path}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: c.dim),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  'Scan started for ${lib.name}',
                                  (cl) => cl.forceScanOnzokuLibrary(lib.id),
                                ),
                                child: const Text('Scan'),
                              ),
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  '${lib.name} shared with all users',
                                  (cl) => cl.setOnzokuLibraryShared(lib.id, true),
                                ),
                                child: const Text('Visible to all'),
                              ),
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  '${lib.name} set to private',
                                  (cl) =>
                                      cl.setOnzokuLibraryShared(lib.id, false),
                                ),
                                child: const Text('Private'),
                              ),
                              OutlinedButton(
                                onPressed: () => onBrowse(lib.id, lib.name),
                                child: const Text('Browse'),
                              ),
                              OutlinedButton(
                                onPressed: () => onRunAction(
                                  'Removed library entry ${lib.name}',
                                  (cl) => cl.removeOnzokuLibrary(lib.id),
                                ),
                                child: Text(
                                  'Remove',
                                  style: TextStyle(color: c.err),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
        if (browsingLibId != null) ...[
          const SizedBox(height: AppTokens.spaceMd),
          Text(
            'Albums in ${browsingLibName ?? 'library'}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: c.accent,
            ),
          ),
          const SizedBox(height: 6),
          if (loadingAlbums)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (browsedAlbums.isEmpty)
            Text(
              'No albums indexed in this library yet.',
              style: TextStyle(color: c.dim, fontSize: 12),
            )
          else
            for (final alb in browsedAlbums)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.disc3, size: 16),
                title: Text(
                  alb.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  alb.formattedArtist,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  context.push('/album/${alb.id}');
                },
              ),
        ],
      ],
    );
  }
}

class _UploadLogView extends StatelessWidget {
  const _UploadLogView({required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      constraints: const BoxConstraints(maxHeight: 160),
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: ListView(
        shrinkWrap: true,
        children: [
          for (final line in lines)
            Text(
              line,
              style: TextStyle(
                fontSize: 11.5,
                color: line.startsWith('FAIL')
                    ? c.err
                    : (line.startsWith('SKIP') ? c.warn : c.text),
              ),
            ),
        ],
      ),
    );
  }
}

class _ShareUploadDialog extends ConsumerStatefulWidget {
  const _ShareUploadDialog({
    required this.share,
    required this.kind,
    required this.shareBaseUrl,
    required this.sharePassword,
    this.httpClient,
  });

  final ShareInfo share;
  final ShareKind kind;
  final String shareBaseUrl;
  final String sharePassword;
  final http.Client? httpClient;

  @override
  ConsumerState<_ShareUploadDialog> createState() => _ShareUploadDialogState();
}

class _ShareUploadDialogState extends ConsumerState<_ShareUploadDialog> {
  String _selectedFolderId = '';
  late bool _createPlaylist = widget.kind == ShareKind.playlist;
  bool _uploading = false;
  bool _finished = false;
  int _doneCount = 0;
  final List<String> _logLines = [];

  Future<void> _startTransfer() async {
    final client = ref.read(subsonicClientProvider);
    final srv = ref.read(activeServerProvider);
    if (client == null || srv == null || widget.share.entries.isEmpty) return;

    setState(() {
      _uploading = true;
      _finished = false;
      _doneCount = 0;
      _logLines.clear();
    });

    final ownedHttp = widget.httpClient == null;
    final downloader = widget.httpClient ?? http.Client();
    final uploadedIds = <String>[];
    try {
      for (final track in widget.share.entries) {
        final streamUri = buildPublicShareStreamUri(
          widget.shareBaseUrl,
          widget.share.id,
          track.id,
          password: widget.sharePassword,
        );
        if (streamUri == null) {
          _logLines.add('FAIL ${track.title}: invalid stream URL');
          if (mounted) setState(() => _doneCount++);
          continue;
        }
        try {
          final dlResp = await downloader
              .get(streamUri)
              .timeout(const Duration(minutes: 5));
          if (dlResp.statusCode < 200 || dlResp.statusCode >= 300) {
            _logLines.add(
              'FAIL ${track.title}: download HTTP ${dlResp.statusCode}',
            );
            continue;
          }
          final filename = buildShareUploadFilename(track, dlResp.headers);
          final res = await client.uploadFile(
            filename: filename,
            bytes: dlResp.bodyBytes,
            folderId: _selectedFolderId.isEmpty ? null : _selectedFolderId,
          );
          for (final up in res.uploads) {
            if (up.id.isNotEmpty) uploadedIds.add(up.id);
            _logLines.add(
              'OK ${up.title.isNotEmpty ? up.title : filename}',
            );
          }
          for (final sk in res.skipped) {
            _logLines.add('SKIP ${sk.name}: ${sk.reason}');
          }
          if (res.uploads.isEmpty && res.skipped.isEmpty) {
            _logLines.add('OK $filename uploaded');
          }
        } on SubsonicException catch (e) {
          _logLines.add('FAIL ${track.title}: ${e.message}');
        } catch (e) {
          _logLines.add('FAIL ${track.title}: $e');
        } finally {
          if (mounted) {
            setState(() => _doneCount++);
          }
        }
      }

      if (_createPlaylist && uploadedIds.isNotEmpty) {
        final plName = widget.share.description.trim().isNotEmpty
            ? widget.share.description.trim()
            : 'Shared Playlist';
        try {
          await client.createPlaylist(name: plName, songIds: uploadedIds);
          _logLines.add(
            'OK Saved playlist "$plName" (${uploadedIds.length} tracks)',
          );
        } catch (e) {
          _logLines.add('FAIL Playlist "$plName": $e');
        }
      }
      if (!mounted) return;
      _invalidateLibraryCaches(ref, srv.id);
    } finally {
      if (ownedHttp) downloader.close();
      if (mounted) {
        setState(() {
          _uploading = false;
          _finished = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final srv = ref.watch(activeServerProvider);
    final foldersAsync = ref.watch(musicFoldersProvider);
    final total = widget.share.entries.length;
    final targetName = srv?.name ?? 'server';
    final shareLabel = widget.share.description.trim().isNotEmpty
        ? widget.share.description.trim()
        : (widget.kind == ShareKind.track
              ? (widget.share.entries.firstOrNull?.title ?? 'Shared items')
              : 'Shared items');

    return Dialog(
      backgroundColor: c.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.uploadCloud, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Upload to $targetName',
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    onPressed:
                        _uploading ? null : () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Transfer $total ${total == 1 ? 'track' : 'tracks'} from "$shareLabel" to your $targetName library.',
                style: TextStyle(color: c.dim, fontSize: 12.5),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              foldersAsync.when(
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
                data: (folders) {
                  if (folders.isEmpty) return const SizedBox.shrink();
                  final showDefault = srv?.isOnzoku == true;
                  if (!showDefault && _selectedFolderId.isEmpty) {
                    _selectedFolderId = folders.first.id;
                  }
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
                    child: DropdownButtonFormField<String>(
                      initialValue: _selectedFolderId,
                      decoration: const InputDecoration(
                        labelText: 'Destination folder',
                      ),
                      items: [
                        if (showDefault)
                          const DropdownMenuItem(
                            value: '',
                            child: Text('Your upload library (default)'),
                          ),
                        for (final f in folders)
                          DropdownMenuItem(value: f.id, child: Text(f.name)),
                      ],
                      onChanged: _uploading
                          ? null
                          : (v) => setState(() => _selectedFolderId = v ?? ''),
                    ),
                  );
                },
              ),
              if (widget.kind == ShareKind.playlist)
                CheckboxListTile(
                  value: _createPlaylist,
                  enabled: !_uploading,
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  title: Text(
                    'Create playlist "${widget.share.description.trim().isNotEmpty ? widget.share.description.trim() : 'Shared Playlist'}" after upload',
                    style: const TextStyle(fontSize: 13),
                  ),
                  onChanged: (v) => setState(() => _createPlaylist = v ?? true),
                ),
              const SizedBox(height: AppTokens.spaceSm),
              if (_uploading && total > 0) ...[
                LinearProgressIndicator(value: _doneCount / total),
                const SizedBox(height: AppTokens.spaceSm),
              ],
              if (_logLines.isNotEmpty) ...[
                _UploadLogView(lines: _logLines),
                const SizedBox(height: AppTokens.spaceMd),
              ],
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed:
                        _uploading ? null : () => Navigator.of(context).pop(),
                    child: Text(_finished ? 'Done' : 'Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    onPressed: _uploading ? null : _startTransfer,
                    icon: const Icon(LucideIcons.uploadCloud, size: 16),
                    label: Text(
                      _uploading
                          ? 'Uploading $_doneCount/$total…'
                          : (_finished ? 'Upload again' : 'Start upload'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
