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
import '../../l10n/l10n.dart';
import '../settings/qr_code_widget.dart';

/// Prompts for a name and saves [tracks] as a new server playlist.
Future<void> showSaveAsPlaylistDialog(
  BuildContext context,
  WidgetRef ref, {
  required String defaultName,
  required List<Track> tracks,
}) async {
  if (tracks.isEmpty) return;
  final messenger = ScaffoldMessenger.of(context);
  await showDialog<void>(
    context: context,
    builder: (_) => _SaveAsPlaylistDialog(
      defaultName: defaultName,
      tracks: tracks,
      messenger: messenger,
    ),
  );
}

class _SaveAsPlaylistDialog extends ConsumerStatefulWidget {
  const _SaveAsPlaylistDialog({
    required this.defaultName,
    required this.tracks,
    required this.messenger,
  });

  final String defaultName;
  final List<Track> tracks;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_SaveAsPlaylistDialog> createState() =>
      _SaveAsPlaylistDialogState();
}

class _SaveAsPlaylistDialogState extends ConsumerState<_SaveAsPlaylistDialog> {
  late final TextEditingController _nameCtrl;
  bool _saving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.defaultName);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.playerSaveAsPlaylist),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              enabled: !_saving,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.playlistNameHint,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              l10n.miscTracksWillBeAdded(widget.tracks.length),
              style: TextStyle(fontSize: 12, color: c.dim),
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 8),
              Text(
                _errorText!,
                style: TextStyle(fontSize: 12, color: c.err),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  final name = _nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  final client = ref.read(subsonicClientProvider);
                  final srv = ref.read(activeServerProvider);
                  if (client == null || srv == null) return;
                  setState(() {
                    _saving = true;
                    _errorText = null;
                  });
                  try {
                    await client.createPlaylist(
                      name: name,
                      songIds: [for (final t in widget.tracks) t.id],
                    );
                    if (!mounted) return;
                    ref
                        .read(serverCacheProvider)
                        .invalidate(srv.id, 'homeFeed');
                    ref
                        .read(serverCacheProvider)
                        .invalidate(srv.id, 'libraryOverview');
                    ref.invalidate(homeFeedProvider);
                    ref.invalidate(libraryOverviewProvider);
                    if (context.mounted) Navigator.of(context).pop();
                    if (widget.messenger.mounted) {
                      widget.messenger.showSnackBar(
                        SnackBar(content: Text(l10n.miscSavedPlaylist(name))),
                      );
                    }
                  } catch (e) {
                    if (mounted) {
                      setState(() {
                        _saving = false;
                        _errorText = e.toString();
                      });
                    }
                  }
                },
          child: Text(_saving ? l10n.miscSavingEllipsis : l10n.detailSavePlaylist),
        ),
      ],
    );
  }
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
  final messenger = ScaffoldMessenger.maybeOf(context);
  await showDialog<void>(
    context: context,
    builder: (_) => _CreateShareDialog(
      itemIds: itemIds,
      itemLabel: itemLabel,
      kind: kind,
      messenger: messenger,
    ),
  );
}

class _CreateShareDialog extends ConsumerStatefulWidget {
  const _CreateShareDialog({
    required this.itemIds,
    required this.itemLabel,
    required this.kind,
    required this.messenger,
  });

  final List<String> itemIds;
  final String itemLabel;
  final ShareKind? kind;
  final ScaffoldMessengerState? messenger;

  @override
  ConsumerState<_CreateShareDialog> createState() => _CreateShareDialogState();
}

class _CreateShareDialogState extends ConsumerState<_CreateShareDialog> {
  late final TextEditingController _descCtrl;
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  int? _expiresDays = 7;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(
      text: widget.itemLabel.isNotEmpty ? widget.itemLabel : '',
    );
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.sharesCreateLink),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _descCtrl,
              enabled: !_saving,
              decoration: InputDecoration(
                labelText: l10n.playlistDescriptionOptional,
                hintText: l10n.miscShareDescriptionHint,
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            DropdownButtonFormField<int?>(
              initialValue: _expiresDays,
              decoration: InputDecoration(labelText: l10n.sharesExpires),
              items: [
                DropdownMenuItem(value: null, child: Text(l10n.sharesNever)),
                DropdownMenuItem(value: 1, child: Text(l10n.sharesIn24Hours)),
                DropdownMenuItem(value: 7, child: Text(l10n.sharesIn7Days)),
                DropdownMenuItem(value: 30, child: Text(l10n.sharesIn30Days)),
              ],
              onChanged: _saving
                  ? null
                  : (v) => setState(() => _expiresDays = v),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            TextField(
              controller: _passwordCtrl,
              enabled: !_saving,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: l10n.sharesPasswordOptional,
                hintText: l10n.sharesLeaveBlankOpen,
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? l10n.miscShowPassword
                      : l10n.miscHidePassword,
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton.icon(
          icon: const Icon(LucideIcons.share2, size: 16),
          label: Text(
            _saving ? l10n.miscSharingEllipsis : l10n.miscShareAndCopy,
          ),
          onPressed: _saving
              ? null
              : () async {
                  final client = ref.read(subsonicClientProvider);
                  if (client == null) return;
                  final expiresMs = _expiresDays == null
                      ? null
                      : DateTime.now()
                            .add(Duration(days: _expiresDays!))
                            .millisecondsSinceEpoch;
                  final pw = _passwordCtrl.text.trim();
                  setState(() => _saving = true);
                  try {
                    final sh = await client.createShare(
                      ids: widget.itemIds,
                      description: _descCtrl.text,
                      expiresMs: expiresMs,
                      password: pw.isNotEmpty ? pw : null,
                    );
                    if (!mounted) return;
                    final shareUrl = resolvePublicShareUrl(
                      sh.url,
                      ref.read(activeServerProvider),
                      kind: widget.kind,
                      shareId: sh.id,
                    );
                    await Clipboard.setData(ClipboardData(text: shareUrl));
                    if (!mounted) return;
                    ref.invalidate(sharesProvider);
                    if (context.mounted) Navigator.of(context).pop();
                    if (widget.messenger?.mounted == true) {
                      widget.messenger!.showSnackBar(
                        SnackBar(
                          content: Text(l10n.miscCopiedShareUrl(shareUrl)),
                        ),
                      );
                    }
                  } on SubsonicException catch (e) {
                    if (mounted) setState(() => _saving = false);
                    if (widget.messenger?.mounted == true) {
                      widget.messenger!.showSnackBar(
                        SnackBar(
                          content: Text(l10n.miscShareFailed(e.message)),
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) setState(() => _saving = false);
                    if (widget.messenger?.mounted == true) {
                      widget.messenger!.showSnackBar(
                        SnackBar(
                          content: Text(l10n.miscShareFailed(e.toString())),
                        ),
                      );
                    }
                  }
                },
        ),
      ],
    );
  }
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
    final l10n = context.l10n;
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
                  Text(
                    l10n.sharesTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: l10n.commonRefresh,
                    onPressed: () => ref.invalidate(sharesProvider),
                    icon: const Icon(LucideIcons.refreshCw, size: 16),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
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
                          l10n.miscNoActiveShares,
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
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  sh.description.isNotEmpty
                                      ? sh.description
                                      : sh.id,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              if (sh.hasPassword) ...[
                                const SizedBox(width: 6),
                                Tooltip(
                                  message: l10n.miscPasswordProtected,
                                  child: Icon(
                                    LucideIcons.lock,
                                    size: 13,
                                    color: c.accent,
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: Text(
                            sh.expires.isNotEmpty
                                ? l10n.miscShareSummaryWithExpiry(
                                    sh.entries.length,
                                    sh.visitCount,
                                    sh.expires.split('T').first,
                                  )
                                : l10n.miscShareSummary(
                                    sh.entries.length,
                                    sh.visitCount,
                                  ),
                            style: TextStyle(color: c.dim, fontSize: 11.5),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: l10n.miscEditShareLower,
                                onPressed: () => unawaited(
                                  _showEditShareDialog(context, ref, sh),
                                ),
                                icon: const Icon(
                                  LucideIcons.pencil,
                                  size: 15,
                                ),
                              ),
                              IconButton(
                                tooltip: l10n.sharesShowQr,
                                onPressed: () {
                                  final shareUrl = resolvePublicShareUrl(
                                    sh.url,
                                    ref.read(activeServerProvider),
                                    kind: inferShareKind(sh),
                                    shareId: sh.id,
                                  );
                                  final label = sh.description.isNotEmpty
                                      ? sh.description
                                      : sh.id;
                                  unawaited(
                                    _showShareQrDialog(
                                      context,
                                      label: label,
                                      shareUrl: shareUrl,
                                    ),
                                  );
                                },
                                icon: const Icon(LucideIcons.qrCode, size: 15),
                              ),
                              IconButton(
                                tooltip: l10n.sharesCopyUrl,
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
                                      content: Text(
                                        l10n.miscCopiedShareUrl(copyUrl),
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(LucideIcons.copy, size: 15),
                              ),
                              IconButton(
                                tooltip: l10n.sharesDeleteShare,
                                onPressed: () async {
                                  final label = sh.description.isNotEmpty
                                      ? sh.description
                                      : sh.id;
                                  final confirmed = await showDialog<bool>(
                                    context: context,
                                    builder: (dialogCtx) => AlertDialog(
                                      backgroundColor: c.elevated,
                                      title: Text(
                                        dialogCtx.l10n.sharesDeleteConfirm,
                                      ),
                                      content: Text(
                                        dialogCtx.l10n.miscRevokeShareConfirm(
                                          label,
                                        ),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.of(dialogCtx).pop(false),
                                          child: Text(
                                            dialogCtx.l10n.commonCancel,
                                          ),
                                        ),
                                        FilledButton(
                                          style: FilledButton.styleFrom(
                                            backgroundColor: c.err,
                                            foregroundColor: Colors.white,
                                          ),
                                          onPressed: () =>
                                              Navigator.of(dialogCtx).pop(true),
                                          child: Text(
                                            dialogCtx.l10n.commonDelete,
                                          ),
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
                                          context.l10n.miscFailedToDeleteShare(
                                            e.toString(),
                                          ),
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

/// Opens a dialog showing a scannable QR code for [shareUrl].
Future<void> _showShareQrDialog(
  BuildContext context, {
  required String label,
  required String shareUrl,
}) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      final c = dialogCtx.colors;
      return AlertDialog(
        backgroundColor: c.elevated,
        title: Row(
          children: [
            Icon(LucideIcons.qrCode, size: 18, color: c.accent),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                ),
                child: QrCodeWidget(data: shareUrl, size: 210),
              ),
              const SizedBox(height: 12),
              Text(
                shareUrl,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: c.dim),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              unawaited(Clipboard.setData(ClipboardData(text: shareUrl)));
              if (messenger?.mounted == true) {
                messenger!.showSnackBar(
                  SnackBar(
                    content: Text(dialogCtx.l10n.miscCopiedShareUrl(shareUrl)),
                  ),
                );
              }
            },
            icon: const Icon(LucideIcons.copy, size: 14),
            label: Text(dialogCtx.l10n.sharesCopyUrl),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(dialogCtx.l10n.commonClose),
          ),
        ],
      );
    },
  );
}

/// Opens a dialog to edit a share's description and expiry.
Future<void> _showEditShareDialog(
  BuildContext context,
  WidgetRef ref,
  ShareInfo share,
) async {
  final messenger = ScaffoldMessenger.of(context);
  await showDialog<void>(
    context: context,
    builder: (_) => _EditShareDialog(share: share, messenger: messenger),
  );
}

class _EditShareDialog extends ConsumerStatefulWidget {
  const _EditShareDialog({
    required this.share,
    required this.messenger,
  });

  final ShareInfo share;
  final ScaffoldMessengerState messenger;

  @override
  ConsumerState<_EditShareDialog> createState() => _EditShareDialogState();
}

class _EditShareDialogState extends ConsumerState<_EditShareDialog> {
  late final TextEditingController _descCtrl;
  final TextEditingController _passwordCtrl = TextEditingController();
  bool _obscurePassword = true;
  bool _clearPassword = false;
  String _expiryChoice = 'keep';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _descCtrl = TextEditingController(text: widget.share.description);
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final currentExpiryLabel = widget.share.expires.isNotEmpty
        ? l10n.miscKeepCurrentExpiryDate(widget.share.expires.split('T').first)
        : l10n.miscKeepCurrentExpiryNever;
    return AlertDialog(
      backgroundColor: c.elevated,
      title: Text(l10n.sharesEditShare),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _descCtrl,
              enabled: !_saving,
              autofocus: true,
              decoration: InputDecoration(
                labelText: l10n.playlistDescription,
                hintText: l10n.miscShareDescriptionHint,
              ),
            ),
            const SizedBox(height: AppTokens.spaceMd),
            DropdownButtonFormField<String>(
              initialValue: _expiryChoice,
              decoration: InputDecoration(labelText: l10n.sharesExpires),
              items: [
                DropdownMenuItem(
                  value: 'keep',
                  child: Text(currentExpiryLabel),
                ),
                DropdownMenuItem(
                  value: '1d',
                  child: Text(l10n.sharesIn24Hours),
                ),
                DropdownMenuItem(
                  value: '7d',
                  child: Text(l10n.sharesIn7Days),
                ),
                DropdownMenuItem(
                  value: '30d',
                  child: Text(l10n.sharesIn30Days),
                ),
                DropdownMenuItem(
                  value: 'never',
                  child: Text(l10n.sharesNever),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (v) {
                      if (v != null) setState(() => _expiryChoice = v);
                    },
            ),
            const SizedBox(height: AppTokens.spaceMd),
            TextField(
              controller: _passwordCtrl,
              enabled: !_saving && !_clearPassword,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                labelText: widget.share.hasPassword
                    ? l10n.miscNewPasswordKeepBlank
                    : l10n.sharesPasswordOptional,
                hintText: widget.share.hasPassword
                    ? l10n.miscEnterNewPasswordToReplace
                    : l10n.miscProtectShareWithPassword,
                suffixIcon: IconButton(
                  tooltip: _obscurePassword
                      ? l10n.miscShowPassword
                      : l10n.miscHidePassword,
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                    size: 16,
                  ),
                ),
              ),
            ),
            if (widget.share.hasPassword) ...[
              const SizedBox(height: 6),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  l10n.sharesRemovePassword,
                  style: const TextStyle(fontSize: 13),
                ),
                value: _clearPassword,
                onChanged: _saving
                    ? null
                    : (v) {
                        setState(() {
                          _clearPassword = v == true;
                          if (_clearPassword) _passwordCtrl.clear();
                        });
                      },
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _saving
              ? null
              : () async {
                  final updatedLabel = l10n.sharesUpdated;
                  final client = ref.read(subsonicClientProvider);
                  if (client == null) return;
                  final int? expires = switch (_expiryChoice) {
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
                  final trimmedPw = _passwordCtrl.text.trim();
                  final String? passwordParam = _clearPassword
                      ? ''
                      : (trimmedPw.isNotEmpty ? trimmedPw : null);
                  setState(() => _saving = true);
                  try {
                    await client.updateShare(
                      id: widget.share.id,
                      description: _descCtrl.text,
                      expires: expires,
                      password: passwordParam,
                    );
                    if (!mounted) return;
                    ref.invalidate(sharesProvider);
                    if (context.mounted) Navigator.of(context).pop();
                    if (widget.messenger.mounted) {
                      widget.messenger.showSnackBar(
                        SnackBar(content: Text(updatedLabel)),
                      );
                    }
                  } on SubsonicException catch (e) {
                    if (mounted) setState(() => _saving = false);
                    if (widget.messenger.mounted) {
                      widget.messenger.showSnackBar(
                        SnackBar(
                          content: Text(l10n.miscFailedToUpdateShare(e.message)),
                        ),
                      );
                    }
                  } catch (e) {
                    if (mounted) setState(() => _saving = false);
                    if (widget.messenger.mounted) {
                      widget.messenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.miscFailedToUpdateShare(e.toString()),
                          ),
                        ),
                      );
                    }
                  }
                },
          child: Text(_saving ? l10n.miscSavingEllipsis : l10n.commonSave),
        ),
      ],
    );
  }
}

/// Opens the Sleep Timer selector.
Future<void> showSleepTimerDialog(BuildContext context, WidgetRef ref) async {
  final c = context.colors;
  final pb = ref.read(playbackProvider);
  final ctrl = ref.read(playbackControllerProvider);

  await showDialog<void>(
    context: context,
    builder: (dialogCtx) {
      final l10n = dialogCtx.l10n;
      return AlertDialog(
        backgroundColor: c.elevated,
        title: Text(l10n.playerSleepTimer),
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
                        ? l10n.miscSleepTimerActiveEndOfTrack
                        : l10n.miscSleepTimerRemaining(
                            _formatCountdown(pb.sleepRemaining ?? Duration.zero),
                          ),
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
                  title: Text(l10n.miscSleepTimerMinutes(mins)),
                  onTap: () {
                    ctrl.setSleepTimer(Duration(minutes: mins));
                    Navigator.of(dialogCtx).pop();
                  },
                ),
              ListTile(
                dense: true,
                leading: const Icon(LucideIcons.skipForward, size: 17),
                title: Text(l10n.sleepTimerEndOfTrack),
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
                    l10n.sleepTimerTurnOff,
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
      );
    },
  );
}

String _formatCountdown(Duration d) {
  final total = d.inSeconds.clamp(0, 86400);
  final m = (total ~/ 60).toString().padLeft(2, '0');
  final s = (total % 60).toString().padLeft(2, '0');
  return '$m:$s';
}
