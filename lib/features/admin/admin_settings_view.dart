import 'dart:async';

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/subsonic_client.dart';
import '../../core/theme/tokens.dart';
import 'admin_widgets.dart';

/// Live runtime server settings tab for Onzoku Admin (`GET/POST /rest/onzoku/settings`).
class AdminSettingsTab extends StatefulWidget {
  const AdminSettingsTab({
    super.key,
    required this.client,
    required this.settings,
    required this.loading,
    required this.onSettingsUpdated,
    required this.onRefresh,
    required this.onCapabilitiesChanged,
  });

  final SubsonicClient client;
  final OnzokuRuntimeSettings? settings;
  final bool loading;
  final ValueChanged<OnzokuRuntimeSettings> onSettingsUpdated;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onCapabilitiesChanged;

  @override
  State<AdminSettingsTab> createState() => _AdminSettingsTabState();
}

class _AdminSettingsTabState extends State<AdminSettingsTab> {
  late OnzokuRuntimeSettings _saved;
  late OnzokuRuntimeSettings _draft;
  late TextEditingController _publicUrlCtrl;
  late TextEditingController _fedCacheCtrl;
  late TextEditingController _debounceCtrl;
  late TextEditingController _scanIntervalCtrl;
  late TextEditingController _uploadFolderCtrl;

  bool _saving = false;
  String? _error;
  String? _savedBanner;

  @override
  void initState() {
    super.initState();
    _saved = widget.settings ?? const OnzokuRuntimeSettings();
    _draft = _saved;
    _publicUrlCtrl = TextEditingController(text: _draft.publicUrl);
    _fedCacheCtrl = TextEditingController(text: '${_draft.federationCacheMB}');
    _debounceCtrl = TextEditingController(
      text: '${_draft.watchDebounceSeconds}',
    );
    _scanIntervalCtrl = TextEditingController(text: _draft.scanInterval);
    _uploadFolderCtrl = TextEditingController(text: _draft.uploadFolder);
  }

  @override
  void didUpdateWidget(covariant AdminSettingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.settings != null && widget.settings != oldWidget.settings) {
      final incoming = widget.settings!;
      if (incoming != _saved && !_saving) {
        _saved = incoming;
        _draft = incoming;
        _syncControllers(incoming);
      }
    }
  }

  void _syncControllers(OnzokuRuntimeSettings s) {
    _publicUrlCtrl.text = s.publicUrl;
    _fedCacheCtrl.text = '${s.federationCacheMB}';
    _debounceCtrl.text = '${s.watchDebounceSeconds}';
    _scanIntervalCtrl.text = s.scanInterval;
    _uploadFolderCtrl.text = s.uploadFolder;
  }

  @override
  void dispose() {
    _publicUrlCtrl.dispose();
    _fedCacheCtrl.dispose();
    _debounceCtrl.dispose();
    _scanIntervalCtrl.dispose();
    _uploadFolderCtrl.dispose();
    super.dispose();
  }

  static const int _minFederationCacheMB = 10;
  static const int _maxFederationCacheMB = 10240;
  static const int _minWatchDebounceSeconds = 1;
  static const int _maxWatchDebounceSeconds = 300;

  OnzokuRuntimeSettings _collectFromFields(OnzokuRuntimeSettings base) {
    final cacheMb = int.tryParse(_fedCacheCtrl.text.trim());
    final debounce = int.tryParse(_debounceCtrl.text.trim());
    return base.copyWith(
      publicUrl: _publicUrlCtrl.text.trim(),
      federationCacheMB: cacheMb != null
          ? cacheMb.clamp(_minFederationCacheMB, _maxFederationCacheMB)
          : base.federationCacheMB,
      watchDebounceSeconds: debounce != null
          ? debounce.clamp(_minWatchDebounceSeconds, _maxWatchDebounceSeconds)
          : base.watchDebounceSeconds,
      scanInterval: _scanIntervalCtrl.text.trim(),
      uploadFolder: _uploadFolderCtrl.text.trim(),
    );
  }

  bool get _hasUnsavedTextChanges {
    final current = _collectFromFields(_draft);
    return current != _saved;
  }

  Future<void> _applySettings(
    OnzokuRuntimeSettings next, {
    String? feedbackLabel,
  }) async {
    final sanitized = next.copyWith(
      federationCacheMB: next.federationCacheMB.clamp(
        _minFederationCacheMB,
        _maxFederationCacheMB,
      ),
      watchDebounceSeconds: next.watchDebounceSeconds.clamp(
        _minWatchDebounceSeconds,
        _maxWatchDebounceSeconds,
      ),
    );
    final previous = _saved;
    final federationChanged =
        sanitized.federationEnabled != previous.federationEnabled;
    setState(() {
      _draft = sanitized;
      _saving = true;
      _error = null;
      _savedBanner = null;
    });
    try {
      final updated = await widget.client.updateOnzokuSettings(sanitized);
      if (!mounted) return;
      setState(() {
        _saved = updated;
        _draft = updated;
        _syncControllers(updated);
        _saving = false;
        _savedBanner = feedbackLabel ?? 'Settings applied live.';
      });
      widget.onSettingsUpdated(updated);
      if (federationChanged) {
        unawaited(widget.onCapabilitiesChanged());
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _draft = previous;
        _syncControllers(previous);
        _saving = false;
        _error = '$e';
      });
    }
  }

  Future<void> _saveFormFields() async {
    final next = _collectFromFields(_draft);
    await _applySettings(next, feedbackLabel: 'Saved and applied live.');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (widget.loading && widget.settings == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(AppTokens.spaceLg),
        children: [
          // Live-apply notice + save bar
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 480;
              final noticeRow = Row(
                children: [
                  Icon(LucideIcons.zap, size: 15, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Changes apply live immediately without restarting Onzoku.',
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ),
                ],
              );
              final actions = Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.end,
                children: [
                  if (_saving)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else if (_savedBanner != null)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(LucideIcons.circleCheck, size: 14, color: c.ok),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            _savedBanner!,
                            style: TextStyle(
                              color: c.ok,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  FilledButton(
                    onPressed: _saving || !_hasUnsavedTextChanges
                        ? null
                        : () => unawaited(_saveFormFields()),
                    child: const Text('Save changes'),
                  ),
                ],
              );
              if (narrow) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    noticeRow,
                    const SizedBox(height: 10),
                    Align(alignment: Alignment.centerRight, child: actions),
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: noticeRow),
                  const SizedBox(width: 10),
                  actions,
                ],
              );
            },
          ),
          const SizedBox(height: AppTokens.spaceMd),
          if (_error != null) ...[
            AdminErrorBanner(message: _error!, onRetry: widget.onRefresh),
            const SizedBox(height: AppTokens.spaceMd),
          ],

          // Public access
          AdminSectionCard(
            title: 'Public access',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EditorialFieldRow(
                  title: 'Public URL',
                  subtitle:
                      'Used for Discord cover art, Listen-Along links, public shares, and invites — even when you connect over a local IP.',
                  controlWidth: 320,
                  child: TextField(
                    controller: _publicUrlCtrl,
                    enabled: !_saving,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'https://music.example.com',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => unawaited(_saveFormFields()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),

          // Federation
          AdminSectionCard(
            title: 'Federation',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EditorialToggleRow(
                  title: 'Enable federation',
                  subtitle:
                      'Allow federated listening sessions and cross-server track streaming. Refreshes server capabilities automatically.',
                  value: _draft.federationEnabled,
                  disabled: _saving,
                  onChanged: (v) => unawaited(
                    _applySettings(
                      _collectFromFields(_draft).copyWith(federationEnabled: v),
                      feedbackLabel: v
                          ? 'Federation enabled live.'
                          : 'Federation disabled live.',
                    ),
                  ),
                ),
                Divider(height: 1, color: c.line.withValues(alpha: 0.65)),
                _EditorialToggleRow(
                  title: 'Allow private / LAN peers',
                  subtitle:
                      'Permit federation requests to RFC1918, loopback, and local network addresses',
                  value: _draft.federationAllowPrivate,
                  disabled: _saving || !_draft.federationEnabled,
                  onChanged: (v) => unawaited(
                    _applySettings(
                      _collectFromFields(
                        _draft,
                      ).copyWith(federationAllowPrivate: v),
                      feedbackLabel: 'Private peer policy updated live.',
                    ),
                  ),
                ),
                Divider(height: 1, color: c.line.withValues(alpha: 0.65)),
                _EditorialFieldRow(
                  title: 'Federation cache size (MB)',
                  subtitle:
                      'Disk cache budget for proxied remote tracks and cover art (10–10240 MB)',
                  controlWidth: 140,
                  child: TextField(
                    controller: _fedCacheCtrl,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      isDense: true,
                      suffixText: 'MB',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => unawaited(_saveFormFields()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),

          // Library Scanner & Watcher
          AdminSectionCard(
            title: 'Library scanner & watcher',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EditorialToggleRow(
                  title: 'Watch library folders',
                  subtitle:
                      'Automatically detect new, modified, or removed audio files on disk',
                  value: _draft.watchEnabled,
                  disabled: _saving,
                  onChanged: (v) => unawaited(
                    _applySettings(
                      _collectFromFields(_draft).copyWith(watchEnabled: v),
                      feedbackLabel: v
                          ? 'Folder watcher enabled live.'
                          : 'Folder watcher disabled live.',
                    ),
                  ),
                ),
                Divider(height: 1, color: c.line.withValues(alpha: 0.65)),
                _EditorialFieldRow(
                  title: 'Watch debounce (seconds)',
                  subtitle:
                      'Wait time after filesystem events settle before triggering an incremental scan (1–300 s)',
                  controlWidth: 140,
                  child: TextField(
                    controller: _debounceCtrl,
                    enabled: !_saving,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      isDense: true,
                      suffixText: 's',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => unawaited(_saveFormFields()),
                  ),
                ),
                Divider(height: 1, color: c.line.withValues(alpha: 0.65)),
                _EditorialFieldRow(
                  title: 'Periodic scan interval',
                  subtitle:
                      'Go duration string such as 30m, 6h, or 24h (leave empty or 0 to disable)',
                  controlWidth: 180,
                  child: TextField(
                    controller: _scanIntervalCtrl,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: 'e.g. 6h',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => unawaited(_saveFormFields()),
                  ),
                ),
                Divider(height: 1, color: c.line.withValues(alpha: 0.65)),
                _EditorialToggleRow(
                  title: 'Compute ReplayGain during scan',
                  subtitle:
                      'Calculate loudness tags automatically for tracks missing ReplayGain metadata',
                  value: _draft.computeReplayGain,
                  disabled: _saving,
                  onChanged: (v) => unawaited(
                    _applySettings(
                      _collectFromFields(_draft).copyWith(computeReplayGain: v),
                      feedbackLabel: 'ReplayGain scan setting applied live.',
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.spaceMd),

          // Uploads & Diagnostics
          AdminSectionCard(
            title: 'Uploads & diagnostics',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EditorialFieldRow(
                  title: 'Upload folder',
                  subtitle:
                      'Server directory path where uploaded audio files and archives are stored',
                  controlWidth: 280,
                  child: TextField(
                    controller: _uploadFolderCtrl,
                    enabled: !_saving,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: '/media/uploads',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                    onSubmitted: (_) => unawaited(_saveFormFields()),
                  ),
                ),
                Divider(height: 1, color: c.line.withValues(alpha: 0.65)),
                _EditorialFieldRow(
                  title: 'Log level',
                  subtitle:
                      'Runtime verbosity for server logs and the live Logs tab',
                  controlWidth: 180,
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('onzoku-log-level-${_draft.logLevel}'),
                    initialValue: OnzokuRuntimeSettings.validLogLevels.contains(
                      _draft.logLevel,
                    )
                        ? _draft.logLevel
                        : 'info',
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'debug', child: Text('Debug')),
                      DropdownMenuItem(value: 'info', child: Text('Info')),
                      DropdownMenuItem(value: 'warn', child: Text('Warn')),
                      DropdownMenuItem(value: 'error', child: Text('Error')),
                    ],
                    onChanged: _saving
                        ? null
                        : (v) {
                            if (v == null || v == _draft.logLevel) return;
                            unawaited(
                              _applySettings(
                                _collectFromFields(_draft).copyWith(logLevel: v),
                                feedbackLabel: 'Log level set to $v.',
                              ),
                            );
                          },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EditorialToggleRow extends StatelessWidget {
  const _EditorialToggleRow({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.disabled,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final bool disabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: disabled ? null : () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: disabled ? c.dim : c.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(color: c.dim, fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Switch(
              value: value,
              onChanged: disabled ? null : onChanged,
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorialFieldRow extends StatelessWidget {
  const _EditorialFieldRow({
    required this.title,
    required this.subtitle,
    required this.controlWidth,
    required this.child,
  });

  final String title;
  final String subtitle;
  final double controlWidth;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 540;
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: c.dim, fontSize: 12)),
                const SizedBox(height: 8),
                child,
              ],
            );
          }
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(color: c.dim, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              SizedBox(width: controlWidth, child: child),
            ],
          );
        },
      ),
    );
  }
}
