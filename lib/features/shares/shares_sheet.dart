import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_auth.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/audio/playback_controller.dart';
import '../../core/theme/tokens.dart';

/// Prompts for a name and saves [tracks] as a new server playlist.
Future<void> showSaveAsPlaylistDialog(
  BuildContext context,
  WidgetRef ref, {
  required String defaultName,
  required List<Track> tracks,
}) async {
  if (tracks.isEmpty) return;
  final nameCtrl = TextEditingController(text: defaultName);
  final messenger = ScaffoldMessenger.of(context);

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      var saving = false;
      String? errorText;
      return StatefulBuilder(
        builder: (ctx, setState) {
          final c = ctx.colors;
          return AlertDialog(
            backgroundColor: c.elevated,
            title: const Text('Save as playlist'),
            content: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    enabled: !saving,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'Playlist name',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${tracks.length} tracks will be added.',
                    style: TextStyle(fontSize: 12, color: c.dim),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      errorText!,
                      style: TextStyle(fontSize: 12, color: c.err),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: saving
                    ? null
                    : () async {
                        final name = nameCtrl.text.trim();
                        if (name.isEmpty) return;
                        final client = ref.read(subsonicClientProvider);
                        final srv = ref.read(activeServerProvider);
                        if (client == null || srv == null) return;
                        setState(() {
                          saving = true;
                          errorText = null;
                        });
                        try {
                          await client.createPlaylist(
                            name: name,
                            songIds: [for (final t in tracks) t.id],
                          );
                          if (ctx.mounted) Navigator.of(ctx).pop();
                          if (!context.mounted) return;
                          ref
                              .read(serverCacheProvider)
                              .invalidate(srv.id, 'homeFeed');
                          ref
                              .read(serverCacheProvider)
                              .invalidate(srv.id, 'libraryOverview');
                          ref.invalidate(homeFeedProvider);
                          ref.invalidate(libraryOverviewProvider);
                          messenger.showSnackBar(
                            SnackBar(content: Text('Saved playlist "$name"')),
                          );
                        } catch (e) {
                          if (ctx.mounted) {
                            setState(() {
                              saving = false;
                              errorText = e.toString();
                            });
                          }
                        }
                      },
                child: Text(saving ? 'Saving…' : 'Save playlist'),
              ),
            ],
          );
        },
      );
    },
  );
  nameCtrl.dispose();
}

/// Rewrites loopback share URLs (`127.0.0.1` / `localhost` / `0.0.0.0`) returned
/// by a server to match the client's reachable [server] baseUrl and appends
/// [kind] when provided.
String resolvePublicShareUrl(
  String rawUrl,
  ServerConfig? server, {
  ShareKind? kind,
  String? shareId,
}) {
  var result = rawUrl.trim();
  final base = server == null ? '' : normalizeServerUrl(server.baseUrl);
  final baseUri = base.isEmpty ? null : Uri.tryParse(base);
  bool isLoopback(String host) {
    final h = host.trim().toLowerCase();
    return h == '127.0.0.1' || h == 'localhost' || h == '0.0.0.0' || h == '::1';
  }

  var parsed = result.isEmpty ? null : Uri.tryParse(result);
  if (parsed == null && baseUri != null && (shareId ?? '').isNotEmpty) {
    parsed = baseUri.replace(path: '${baseUri.path}/share/$shareId');
  } else if (parsed != null &&
      baseUri != null &&
      isLoopback(parsed.host) &&
      !isLoopback(baseUri.host)) {
    final trimmedBasePath = baseUri.path.endsWith('/')
        ? baseUri.path.substring(0, baseUri.path.length - 1)
        : baseUri.path;
    final relPath = parsed.path.startsWith('/') ? parsed.path : '/${parsed.path}';
    parsed = Uri(
      scheme: baseUri.scheme,
      host: baseUri.host,
      port: baseUri.hasPort ? baseUri.port : null,
      path: '$trimmedBasePath$relPath',
      queryParameters:
          parsed.queryParameters.isEmpty ? null : parsed.queryParameters,
    );
  }
  if (parsed == null) return result;
  if (kind != null && !parsed.queryParameters.containsKey('kind')) {
    parsed = parsed.replace(
      queryParameters: {
        ...parsed.queryParameters,
        'kind': kind.wireValue,
      },
    );
  }
  return parsed.toString();
}

/// Opens a dialog to create a public share URL for [itemIds].
Future<void> showCreateShareDialog(
  BuildContext context,
  WidgetRef ref, {
  required List<String> itemIds,
  String itemLabel = '',
  ShareKind? kind,
}) async {
  if (itemIds.isEmpty) return;
  final descCtrl = TextEditingController(
    text: itemLabel.isNotEmpty ? itemLabel : '',
  );
  int? expiresDays = 7;
  var saving = false;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setState) {
        final c = ctx.colors;
        return AlertDialog(
          backgroundColor: c.elevated,
          title: const Text('Create Share Link'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: descCtrl,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                    hintText: 'Album / track note',
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                DropdownButtonFormField<int?>(
                  initialValue: expiresDays,
                  decoration: const InputDecoration(labelText: 'Expires'),
                  items: const [
                    DropdownMenuItem(value: null, child: Text('Never')),
                    DropdownMenuItem(value: 1, child: Text('In 24 hours')),
                    DropdownMenuItem(value: 7, child: Text('In 7 days')),
                    DropdownMenuItem(value: 30, child: Text('In 30 days')),
                  ],
                  onChanged: saving
                      ? null
                      : (v) => setState(() => expiresDays = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              icon: const Icon(LucideIcons.share2, size: 16),
              label: Text(saving ? 'Sharing…' : 'Share & Copy'),
              onPressed: saving
                  ? null
                  : () async {
                      final client = ref.read(subsonicClientProvider);
                      if (client == null) return;
                      final expiresMs = expiresDays == null
                          ? null
                          : DateTime.now()
                                .add(Duration(days: expiresDays!))
                                .millisecondsSinceEpoch;
                      setState(() => saving = true);
                      try {
                        final sh = await client.createShare(
                          ids: itemIds,
                          description: descCtrl.text,
                          expiresMs: expiresMs,
                        );
                        if (!context.mounted) return;
                        final shareUrl = resolvePublicShareUrl(
                          sh.url,
                          ref.read(activeServerProvider),
                          kind: kind,
                          shareId: sh.id,
                        );
                        await Clipboard.setData(ClipboardData(text: shareUrl));
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                        if (!context.mounted) return;
                        ref.invalidate(sharesProvider);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Copied share URL: $shareUrl'),
                          ),
                        );
                      } on SubsonicException catch (e) {
                        if (dialogCtx.mounted) setState(() => saving = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Share failed: ${e.message}'),
                            ),
                          );
                        }
                      } catch (e) {
                        if (dialogCtx.mounted) setState(() => saving = false);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Share failed: $e')),
                          );
                        }
                      }
                    },
            ),
          ],
        );
      },
    ),
  );
  descCtrl.dispose();
}

/// Opens a sheet listing active shares with copy + delete actions.
Future<void> showSharesManagerDialog(
  BuildContext context,
  WidgetRef ref,
) async {
  await showDialog<void>(
    context: context,
    builder: (_) => const _SharesManagerDialog(),
  );
}

class _SharesManagerDialog extends ConsumerWidget {
  const _SharesManagerDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final sharesAsync = ref.watch(sharesProvider);
    return Dialog(
      backgroundColor: c.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 540),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.share2, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Text('Shares', style: Theme.of(context).textTheme.titleMedium),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Refresh',
                    onPressed: () => ref.invalidate(sharesProvider),
                    icon: const Icon(LucideIcons.refreshCw, size: 16),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm),
              Expanded(
                child: sharesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(
                    child: Text(e.toString(), style: TextStyle(color: c.dim)),
                  ),
                  data: (shares) {
                    if (shares.isEmpty) {
                      return Center(
                        child: Text(
                          'No active shares yet. Right-click any track, album, or playlist to share.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      );
                    }
                    return ListView.separated(
                      itemCount: shares.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 1, color: c.line),
                      itemBuilder: (context, idx) {
                        final sh = shares[idx];
                        return ListTile(
                          dense: true,
                          title: Text(
                            sh.description.isNotEmpty ? sh.description : sh.id,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${sh.entries.length} items · ${sh.visitCount} visits${sh.expires.isNotEmpty ? ' · exp ${sh.expires.split('T').first}' : ''}',
                            style: TextStyle(color: c.dim, fontSize: 11.5),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Edit share',
                                onPressed: () => unawaited(
                                  _showEditShareDialog(context, ref, sh),
                                ),
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 15,
                                ),
                              ),
                              IconButton(
                                tooltip: 'Copy URL',
                                onPressed: () {
                                  final copyUrl = resolvePublicShareUrl(
                                    sh.url,
                                    ref.read(activeServerProvider),
                                    kind: inferShareKind(sh),
                                    shareId: sh.id,
                                  );
                                  unawaited(
                                    Clipboard.setData(
                                      ClipboardData(text: copyUrl),
                                    ),
                                  );
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Copied share URL: $copyUrl'),
                                    ),
                                  );
                                },
                                icon: const Icon(LucideIcons.copy, size: 15),
                              ),
                              IconButton(
                                tooltip: 'Delete share',
                                onPressed: () async {
                                  final label = sh.description.isNotEmpty
                                      ? sh.description
                                      : sh.id;
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (dialogCtx) => AlertDialog(
                                      backgroundColor: c.elevated,
                                      title: const Text('Delete share?'),
                                      content: Text(
                                        'Revoke the share link "$label"? Anyone with the link will no longer be able to access it.',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(dialogCtx).pop(false),
                                          child: const Text('Cancel'),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: c.err,
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () =>
                                              Navigator.of(dialogCtx).pop(true),
                                          child: const Text('Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirmed != true || !context.mounted) {
                                    return;
                                  }
                                  final client = ref.read(
                                    subsonicClientProvider,
                                  );
                                  if (client == null) return;
                                  try {
                                    await client.deleteShare(sh.id);
                                    if (!context.mounted) return;
                                    ref.invalidate(sharesProvider);
                                  } catch (e) {
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Failed to delete share: $e',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                icon: Icon(
                                  LucideIcons.trash2,
                                  size: 15,
                                  color: c.err,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a dialog to edit a share's description and expiry.
Future<void> _showEditShareDialog(
  BuildContext context,
  WidgetRef ref,
  ShareInfo share,
) async {
  final descCtrl = TextEditingController(text: share.description);
  final messenger = ScaffoldMessenger.of(context);
  var expiryChoice = 'keep';
  var saving = false;

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setState) {
        final c = ctx.colors;
        final currentExpiryLabel = share.expires.isNotEmpty
            ? 'Keep current (${share.expires.split('T').first})'
            : 'Keep current (Never)';
        return AlertDialog(
          backgroundColor: c.elevated,
          title: const Text('Edit Share'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: descCtrl,
                  enabled: !saving,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    hintText: 'Album / track note',
                  ),
                ),
                const SizedBox(height: AppTokens.spaceMd),
                DropdownButtonFormField<String>(
                  initialValue: expiryChoice,
                  decoration: const InputDecoration(labelText: 'Expires'),
                  items: [
                    DropdownMenuItem(
                      value: 'keep',
                      child: Text(currentExpiryLabel),
                    ),
                    const DropdownMenuItem(
                      value: '1d',
                      child: Text('In 24 hours'),
                    ),
                    const DropdownMenuItem(
                      value: '7d',
                      child: Text('In 7 days'),
                    ),
                    const DropdownMenuItem(
                      value: '30d',
                      child: Text('In 30 days'),
                    ),
                    const DropdownMenuItem(
                      value: 'never',
                      child: Text('Never'),
                    ),
                  ],
                  onChanged: saving
                      ? null
                      : (v) {
                          if (v != null) setState(() => expiryChoice = v);
                        },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.of(dialogCtx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: saving
                  ? null
                  : () async {
                      final client = ref.read(subsonicClientProvider);
                      if (client == null) return;
                      final int? expires = switch (expiryChoice) {
                        'keep' => null,
                        '1d' => DateTime.now()
                            .add(const Duration(days: 1))
                            .millisecondsSinceEpoch,
                        '7d' => DateTime.now()
                            .add(const Duration(days: 7))
                            .millisecondsSinceEpoch,
                        '30d' => DateTime.now()
                            .add(const Duration(days: 30))
                            .millisecondsSinceEpoch,
                        'never' => 0,
                        _ => null,
                      };
                      setState(() => saving = true);
                      try {
                        await client.updateShare(
                          id: share.id,
                          description: descCtrl.text,
                          expires: expires,
                        );
                        if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                        if (!context.mounted) return;
                        ref.invalidate(sharesProvider);
                        messenger.showSnackBar(
                          const SnackBar(content: Text('Share updated')),
                        );
                      } on SubsonicException catch (e) {
                        if (dialogCtx.mounted) setState(() => saving = false);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Failed to update share: ${e.message}'),
                          ),
                        );
                      } catch (e) {
                        if (dialogCtx.mounted) setState(() => saving = false);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Failed to update share: $e'),
                          ),
                        );
                      }
                    },
              child: Text(saving ? 'Saving…' : 'Save'),
            ),
          ],
        );
      },
    ),
  );
  descCtrl.dispose();
}

/// Opens the Sleep Timer selector.
Future<void> showSleepTimerDialog(BuildContext context, WidgetRef ref) async {
  final c = context.colors;
  final pb = ref.read(playbackProvider);
  final ctrl = ref.read(playbackControllerProvider);

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      backgroundColor: c.elevated,
      title: const Text('Sleep timer'),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pb.sleepTimerMode != SleepTimerMode.off)
              Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.spaceSm),
                child: Text(
                  pb.sleepTimerMode == SleepTimerMode.endOfTrack
                      ? 'Active: Pause at end of current track'
                      : 'Remaining: ${_formatCountdown(pb.sleepRemaining ?? Duration.zero)}',
                  style: TextStyle(
                    color: c.accent,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
            for (final mins in const [15, 30, 45, 60])
              ListTile(
                dense: true,
                leading: const Icon(LucideIcons.timer, size: 17),
                title: Text('$mins minutes'),
                onTap: () {
                  ctrl.setSleepTimer(Duration(minutes: mins));
                  Navigator.of(dialogCtx).pop();
                },
              ),
            ListTile(
              dense: true,
              leading: const Icon(LucideIcons.skipForward, size: 17),
              title: const Text('End of current track'),
              onTap: () {
                ctrl.setSleepEndOfTrack();
                Navigator.of(dialogCtx).pop();
              },
            ),
            if (pb.sleepTimerMode != SleepTimerMode.off)
              ListTile(
                dense: true,
                leading: Icon(LucideIcons.xCircle, size: 17, color: c.err),
                title: Text(
                  'Turn off timer',
                  style: TextStyle(color: c.err),
                ),
                onTap: () {
                  ctrl.cancelSleepTimer();
                  Navigator.of(dialogCtx).pop();
                },
              ),
          ],
        ),
      ),
    ),
  );
}

String _formatCountdown(Duration d) {
  final total = d.inSeconds.clamp(0, 86400);
  final m = (total ~/ 60).toString().padLeft(2, '0');
  final s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
