import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../core/api/subsonic_client.dart';
import '../../../core/api/subsonic_models.dart';
import '../../../core/desktop/update_service.dart';
import '../../../core/desktop/window_controls.dart';
import '../../../core/tagger/musicbrainz_oauth_service.dart';
import '../../../core/tagger/musicbrainz_seeding.dart';
import '../../../core/tagger/musicbrainz_tagger_listener.dart';
import '../../../core/theme/tokens.dart';
import '../../library/tag_editor_dialog.dart';
import '../../upload/upload_sheet.dart';
import '../settings_widgets.dart';

enum _LibraryTagFilter {
  songs('Songs'),
  albums('Albums'),
  artists('Artists');

  const _LibraryTagFilter(this.label);

  final String label;
}

/// Settings section for Onzoku tagging workflows:
/// - Import Tagging & Uploads (upload dialog + Beets tagging review queue)
/// - Existing Library Tagging (search songs, albums, or artists to edit or auto-tag)
/// - Server Tagger Settings shortcut for admins
class TaggingSettingsSection extends ConsumerStatefulWidget {
  const TaggingSettingsSection({
    super.key,
    this.listenerFactory,
    this.urlLauncher,
    this.browserIntegrationSupportedOverride,
  });

  /// Optional test hook to supply a custom [MusicBrainzTaggerListener].
  final MusicBrainzTaggerListener Function()? listenerFactory;

  /// Optional test hook to intercept external browser URL launches.
  final Future<bool> Function(Uri uri)? urlLauncher;

  /// Optional test hook overriding [MusicBrainzTaggerListener.isSupported].
  final bool? browserIntegrationSupportedOverride;

  @override
  ConsumerState<TaggingSettingsSection> createState() =>
      _TaggingSettingsSectionState();
}

class _TaggingSettingsSectionState
    extends ConsumerState<TaggingSettingsSection> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _mbPortCtrl = TextEditingController(
    text: '${MusicBrainzTaggerListener.defaultPort}',
  );
  final TextEditingController _mbOAuthClientIdCtrl = TextEditingController();
  final TextEditingController _mbOAuthClientSecretCtrl =
      TextEditingController();
  Timer? _searchDebounce;

  TaggerStatus? _status;
  List<TaggerQueueItem> _queue = const [];
  bool _loadingTagger = true;
  String? _taggerError;
  String? _actionError;
  String? _loadedServerId;
  final Set<String> _busyQueueItems = <String>{};
  final Map<String, String> _selectedCandidates = <String, String>{};
  final Map<String, bool> _expandedDiffItems = <String, bool>{};
  final Set<String> _showUnchangedTagItems = <String>{};
  bool _clearingFinished = false;

  MusicBrainzTaggerListener? _mbListener;
  StreamSubscription<MusicBrainzTaggerEvent>? _mbListenerSub;
  bool _mbListenerStarting = false;
  bool _mbListenerActive = false;
  int _mbListenerPort = MusicBrainzTaggerListener.defaultPort;
  String? _mbListenerError;
  String? _mbLastReceivedSummary;
  String? _targetQueueItemId;

  StreamSubscription<MusicBrainzOAuthState>? _mbOAuthSub;
  MusicBrainzOAuthState _mbOAuthState = const MusicBrainzOAuthState();
  bool _mbOAuthConfigExpanded = false;
  bool _mbOAuthClientFieldsInitialized = false;

  _LibraryTagFilter _filter = _LibraryTagFilter.songs;
  String _searchQuery = '';
  bool _searching = false;
  String? _searchError;
  SearchResult? _searchResult;
  final Set<String> _enqueuingKeys = <String>{};

  bool get _browserIntegrationSupported =>
      widget.browserIntegrationSupportedOverride ??
      MusicBrainzTaggerListener.isSupported;

  int? get _activeTaggerPort => _mbListenerActive ? _mbListenerPort : null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_loadTagger());
      unawaited(_initMusicBrainzOAuth());
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    _mbPortCtrl.dispose();
    _mbOAuthClientIdCtrl.dispose();
    _mbOAuthClientSecretCtrl.dispose();
    unawaited(_mbOAuthSub?.cancel());
    unawaited(_mbListenerSub?.cancel());
    unawaited(_mbListener?.dispose());
    super.dispose();
  }

  Future<void> _initMusicBrainzOAuth() async {
    final oauth = ref.read(musicBrainzOAuthServiceProvider);
    unawaited(_mbOAuthSub?.cancel());
    _mbOAuthSub = oauth.stateStream.listen((next) {
      if (!mounted) return;
      setState(() {
        _mbOAuthState = next;
        if (!_mbOAuthClientFieldsInitialized && next.loaded) {
          _mbOAuthClientFieldsInitialized = true;
          _mbOAuthClientIdCtrl.text = next.customClientId;
          _mbOAuthClientSecretCtrl.text = next.customClientSecret;
        }
      });
    });
    final loaded = await oauth.load();
    if (!mounted) return;
    setState(() {
      _mbOAuthState = loaded;
      if (!_mbOAuthClientFieldsInitialized) {
        _mbOAuthClientFieldsInitialized = true;
        _mbOAuthClientIdCtrl.text = loaded.customClientId;
        _mbOAuthClientSecretCtrl.text = loaded.customClientSecret;
      }
    });
  }

  Future<void> _saveMusicBrainzOAuthClientCredentials() async {
    final oauth = ref.read(musicBrainzOAuthServiceProvider);
    await oauth.saveCustomClientCredentials(
      clientId: _mbOAuthClientIdCtrl.text.trim(),
      clientSecret: _mbOAuthClientSecretCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() {
      _mbOAuthState = oauth.state;
      if (oauth.state.hasClientId) {
        _mbOAuthConfigExpanded = false;
      }
    });
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Saved MetaBrainz OAuth app credentials.'),
      ),
    );
  }

  Future<void> _startMusicBrainzOAuthLogin() async {
    final oauth = ref.read(musicBrainzOAuthServiceProvider);
    if (!oauth.state.hasClientId) {
      final enteredId = _mbOAuthClientIdCtrl.text.trim();
      if (enteredId.isNotEmpty) {
        await oauth.saveCustomClientCredentials(
          clientId: enteredId,
          clientSecret: _mbOAuthClientSecretCtrl.text.trim(),
        );
      } else {
        setState(() => _mbOAuthConfigExpanded = true);
        return;
      }
    }
    try {
      final result = await oauth.login(
        launchUri: _launchExternalUri,
        activeListener: _mbListenerActive ? _mbListener : null,
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('Signed in to MusicBrainz as ${result.username}.'),
        ),
      );
    } on MusicBrainzOAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  Future<void> _cancelMusicBrainzOAuthLogin() async {
    final oauth = ref.read(musicBrainzOAuthServiceProvider);
    await oauth.cancelPendingLogin();
  }

  Future<void> _logoutMusicBrainzOAuth() async {
    final oauth = ref.read(musicBrainzOAuthServiceProvider);
    try {
      await oauth.logout();
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Logged out of MusicBrainz.')),
      );
    } on MusicBrainzOAuthException catch (e) {
      if (!mounted) return;
      final forceClear = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('MusicBrainz Logout Error'),
          content: Text(
            'Could not revoke access on MetaBrainz: ${e.message}\n\n'
            'Remove locally stored credentials anyway?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Remove Locally'),
            ),
          ],
        ),
      );
      if (forceClear == true) {
        await oauth.logout(forceLocalOnError: true);
      }
    }
  }

  bool get _beetsReady =>
      _status?.installed == true && _status?.installing != true;

  Future<void> _loadTagger() async {
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    _loadedServerId = srv?.id;
    if (srv == null || !srv.isOnzoku || client == null) {
      if (mounted) {
        setState(() {
          _loadingTagger = false;
          _status = null;
          _queue = const [];
          _taggerError = null;
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _loadingTagger = true;
        _taggerError = null;
      });
    }

    try {
      final results = await Future.wait<Object>([
        client.getTaggerStatus(),
        client.getTaggerQueue(),
      ]);
      if (!mounted) return;
      setState(() {
        _status = results[0] as TaggerStatus;
        _queue = results[1] as List<TaggerQueueItem>;
        _loadingTagger = false;
        _taggerError = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingTagger = false;
        _taggerError = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingTagger = false;
        _taggerError = '$e';
      });
    }
  }

  Future<void> _openUploadDialog() async {
    await showUploadDialog(context, ref);
    if (mounted) {
      await _loadTagger();
    }
  }

  Future<void> _applyQueueItem(
    TaggerQueueItem item,
    TaggerCandidate? candidate,
  ) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyQueueItems.contains(item.id)) return;
    setState(() {
      _busyQueueItems.add(item.id);
      _actionError = null;
    });
    try {
      await client.applyTagger(
        queueId: item.id,
        candidateId: candidate?.id,
      );
      if (!mounted) return;
      invalidateTagCaches(ref);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Tags applied successfully')),
      );
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(item.id));
    }
  }

  Future<void> _skipQueueItem(TaggerQueueItem item) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyQueueItems.contains(item.id)) return;
    setState(() {
      _busyQueueItems.add(item.id);
      _actionError = null;
    });
    try {
      await client.skipTagger(item.id);
      if (!mounted) return;
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(item.id));
    }
  }

  Future<void> _deleteQueueItem(TaggerQueueItem item) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyQueueItems.contains(item.id)) return;
    setState(() {
      _busyQueueItems.add(item.id);
      _actionError = null;
    });
    try {
      await client.deleteTaggerQueueItem(item.id);
      if (!mounted) return;
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(item.id));
    }
  }

  static bool _isFinishedStatus(String status) =>
      status == 'applied' || status == 'skipped' || status == 'error';

  static bool _canManualReview(String status) =>
      status == 'pending_review' ||
      status == 'needs_review' ||
      status == 'error';

  Future<void> _clearFinishedQueueItems() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _clearingFinished) return;
    final finished = _queue
        .where((q) => _isFinishedStatus(q.status))
        .toList(growable: false);
    if (finished.isEmpty) return;

    setState(() {
      _clearingFinished = true;
      _actionError = null;
    });

    String? firstError;
    var removed = 0;
    try {
      for (final item in finished) {
        try {
          await client.deleteTaggerQueueItem(item.id);
          removed++;
        } on SubsonicException catch (e) {
          firstError ??= e.message;
        } catch (e) {
          firstError ??= '$e';
        }
      }
      if (!mounted) return;
      if (firstError != null) {
        setState(() => _actionError = firstError);
      } else if (removed > 0) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(
              'Removed $removed finished ${removed == 1 ? 'item' : 'items'} from queue',
            ),
          ),
        );
      }
      await _loadTagger();
    } finally {
      if (mounted) setState(() => _clearingFinished = false);
    }
  }

  TaggerQueueItem? _effectiveTargetQueueItem() {
    final reviewable = _queue
        .where((q) => _canManualReview(q.status))
        .toList(growable: false);
    if (reviewable.isEmpty) return null;
    if (_targetQueueItemId != null) {
      for (final item in reviewable) {
        if (item.id == _targetQueueItemId) return item;
      }
    }
    return reviewable.first;
  }

  Future<bool> _launchExternalUri(Uri uri) async {
    final customLauncher = widget.urlLauncher;
    if (customLauncher != null) {
      return customLauncher(uri);
    }
    return DesktopUpdateService.openExternalUrl(uri.toString());
  }

  Future<void> _toggleMusicBrainzListener(bool enable) async {
    if (_mbListenerStarting) return;
    if (!enable) {
      await _mbListenerSub?.cancel();
      _mbListenerSub = null;
      await _mbListener?.stop();
      if (!mounted) return;
      setState(() {
        _mbListenerActive = false;
        _mbListenerError = null;
      });
      return;
    }

    final parsedPort = int.tryParse(_mbPortCtrl.text.trim());
    if (parsedPort == null || parsedPort < 1024 || parsedPort > 65535) {
      setState(() {
        _mbListenerError = 'Enter a valid port between 1024 and 65535.';
      });
      return;
    }

    setState(() {
      _mbListenerStarting = true;
      _mbListenerError = null;
    });

    try {
      final listener =
          _mbListener ??
          (widget.listenerFactory ?? createMusicBrainzTaggerListener)();
      _mbListener = listener;
      final bound = await listener.start(port: parsedPort);
      await _mbListenerSub?.cancel();
      _mbListenerSub = listener.events.listen(
        (event) => unawaited(_handleMusicBrainzTaggerEvent(event)),
      );
      if (!mounted) return;
      setState(() {
        _mbListenerStarting = false;
        _mbListenerActive = true;
        _mbListenerPort = bound;
        _mbPortCtrl.text = '$bound';
        _mbListenerError = null;
      });
    } catch (e) {
      if (!mounted) return;
      final raw = '$e';
      final portBusy =
          raw.contains('Address already in use') ||
          raw.contains('errno = 98') ||
          raw.contains('errno = 48') ||
          raw.contains('errno = 10048');
      setState(() {
        _mbListenerStarting = false;
        _mbListenerActive = false;
        _mbListenerError = portBusy
            ? 'Port $parsedPort is already in use (is Picard running?) — try another port like ${parsedPort < 65535 ? parsedPort + 1 : 8001}.'
            : 'Could not start listener on 127.0.0.1:$parsedPort: $e';
      });
    }
  }

  void _applyAttachedQueueResult(
    TaggerQueueItem updatedItem,
    TaggerCandidate? candidate, {
    required String sourceLabel,
  }) {
    final selectedId =
        candidate?.id ??
        (updatedItem.selectedCandidateId.isNotEmpty
            ? updatedItem.selectedCandidateId
            : updatedItem.bestCandidate?.id ?? '');

    setState(() {
      final idx = _queue.indexWhere((q) => q.id == updatedItem.id);
      if (idx >= 0) {
        final next = List<TaggerQueueItem>.of(_queue);
        next[idx] = updatedItem;
        _queue = next;
      } else {
        _queue = [updatedItem, ..._queue];
      }
      if (selectedId.isNotEmpty) {
        _selectedCandidates[updatedItem.id] = selectedId;
      }
      _expandedDiffItems[updatedItem.id] = true;
      _actionError = null;
    });

    final chosen = candidate ?? updatedItem.bestCandidate;
    final label = _candidateDisplayTitle(chosen);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          label.isNotEmpty
              ? '$sourceLabel "$label" — review tag diff and click Apply'
              : '$sourceLabel candidate — review tag diff and click Apply',
        ),
      ),
    );
  }

  Future<void> _handleMusicBrainzTaggerEvent(
    MusicBrainzTaggerEvent event,
  ) async {
    if (!mounted) return;
    unawaited(DesktopWindow.raise());

    final target = _effectiveTargetQueueItem();
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    if (target == null) {
      setState(() {
        _mbLastReceivedSummary =
            'Received ${event.kindLabel} ${event.id} (no reviewable queue item)';
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Received MusicBrainz ${event.kindLabel} (${event.id}), but there is no reviewable item in the queue.',
          ),
        ),
      );
      return;
    }

    if (_busyQueueItems.contains(target.id)) return;
    setState(() {
      _busyQueueItems.add(target.id);
      _actionError = null;
      _mbLastReceivedSummary =
          'Loading ${event.kindLabel} ${event.id} into "${_queueItemTitle(target)}"…';
    });

    try {
      final attached = await client.attachTaggerCandidate(
        queueId: target.id,
        releaseId: event.kind == MusicBrainzTaggerEventKind.release
            ? event.id
            : null,
        recordingId: event.kind == MusicBrainzTaggerEventKind.recording
            ? event.id
            : null,
      );
      if (!mounted) return;
      final chosen = attached.candidate ?? attached.item.bestCandidate;
      final chosenLabel = _candidateDisplayTitle(chosen);
      setState(() {
        _mbLastReceivedSummary =
            'Attached ${chosenLabel.isNotEmpty ? '"$chosenLabel"' : event.id} to "${_queueItemTitle(target)}"';
      });
      _applyAttachedQueueResult(
        attached.item,
        attached.candidate,
        sourceLabel: 'Received from MusicBrainz:',
      );
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _actionError = e.message;
        _mbLastReceivedSummary = 'Failed to load ${event.id}: ${e.message}';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _actionError = '$e';
        _mbLastReceivedSummary = 'Failed to load ${event.id}: $e';
      });
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(target.id));
    }
  }

  bool _isSingleTrackItem(TaggerQueueItem item) {
    final count = item.currentTags.isNotEmpty
        ? item.currentTags.length
        : item.files.length;
    return count <= 1;
  }

  Future<void> _openAddToMusicBrainz(
    TaggerQueueItem item, {
    TaggerCandidate? activeCandidate,
    String? overrideAlbum,
    String? overrideArtist,
    String? overrideTitle,
    int? overrideYear,
    bool standaloneRecording = false,
  }) async {
    if (_mbListenerActive) {
      setState(() => _targetQueueItemId = item.id);
    }
    final fields = standaloneRecording
        ? buildMusicBrainzRecordingSeedFields(
            item,
            activeCandidate: activeCandidate,
            overrideTitle: overrideTitle,
            overrideArtist: overrideArtist,
          )
        : buildMusicBrainzReleaseSeedFields(
            item,
            activeCandidate: activeCandidate,
            overrideAlbum: overrideAlbum,
            overrideArtist: overrideArtist,
            overrideYear: overrideYear,
          );
    final seedPath = standaloneRecording ? '/recording/create' : '/release/add';
    final opened = await launchMusicBrainzSeedPost(
      fields: fields,
      path: seedPath,
      taggerPort: _activeTaggerPort,
      activeListener: _mbListenerActive ? _mbListener : null,
      launchUri: _launchExternalUri,
    );
    if (!mounted) return;
    final editorLabel = standaloneRecording
        ? 'MusicBrainz Recording Editor'
        : 'MusicBrainz Release Editor';
    if (opened) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _mbListenerActive
                ? 'Opened $editorLabel for "${_queueItemTitle(item)}" (click [Tagger] after submitting to pull it straight back)'
                : 'Opened $editorLabel for "${_queueItemTitle(item)}"',
          ),
        ),
      );
    } else {
      setState(
        () => _actionError = 'Could not open $editorLabel.',
      );
    }
  }

  Future<void> _openMusicBrainzSearchInBrowser({
    TaggerQueueItem? item,
    String? artist,
    String? album,
    String? title,
    String? query,
  }) async {
    if (item != null && _mbListenerActive) {
      setState(() => _targetQueueItemId = item.id);
    }
    var effectiveArtist = artist;
    var effectiveAlbum = album;
    var effectiveTitle = title;
    if (item != null &&
        (effectiveArtist == null || effectiveArtist.isEmpty) &&
        (effectiveAlbum == null || effectiveAlbum.isEmpty) &&
        (effectiveTitle == null || effectiveTitle.isEmpty) &&
        (query == null || query.isEmpty)) {
      final hints = _extractSearchHints(item);
      effectiveArtist = hints.artist;
      effectiveAlbum = hints.album;
      effectiveTitle = hints.title;
    }
    final uri = buildMusicBrainzSearchUri(
      artist: effectiveArtist,
      album: effectiveAlbum,
      title: effectiveTitle,
      query: query,
      taggerPort: _activeTaggerPort,
    );
    final opened = await _launchExternalUri(uri);
    if (!mounted) return;
    if (!opened) {
      setState(
        () => _actionError = 'Could not open MusicBrainz search in browser.',
      );
    }
  }

  Future<void> _openManualSearchDialog(TaggerQueueItem item) async {
    final result =
        await showDialog<({TaggerQueueItem item, TaggerCandidate? candidate})>(
          context: context,
          builder: (_) => _TaggerManualSearchDialog(
            item: item,
            activeTaggerPort: _activeTaggerPort,
            onAddToMusicBrainz:
                ({String? overrideAlbum, String? overrideArtist}) =>
                    _openAddToMusicBrainz(
                      item,
                      overrideAlbum: overrideAlbum,
                      overrideArtist: overrideArtist,
                    ),
            onOpenInBrowser:
                ({
                  String? artist,
                  String? album,
                  String? title,
                  String? query,
                }) => _openMusicBrainzSearchInBrowser(
                  item: item,
                  artist: artist,
                  album: album,
                  title: title,
                  query: query,
                ),
          ),
        );
    if (result == null || !mounted) return;

    _applyAttachedQueueResult(
      result.item,
      result.candidate,
      sourceLabel: 'Attached',
    );
  }

  Future<void> _openManualTagEditDialog(
    TaggerQueueItem item,
    TaggerCandidate? activeCandidate,
  ) async {
    final applied = await showDialog<bool>(
      context: context,
      builder: (_) => _ManualTagEditDialog(
        item: item,
        activeCandidate: activeCandidate,
      ),
    );
    if (applied != true || !mounted) return;
    invalidateTagCaches(ref);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(content: Text('Tags applied successfully')),
    );
    await _loadTagger();
  }

  Future<void> _reidentifyQueueItem(
    TaggerQueueItem item, {
    bool splitSingles = false,
  }) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _busyQueueItems.contains(item.id)) return;
    setState(() {
      _busyQueueItems.add(item.id);
      _actionError = null;
    });
    try {
      final updated = await client.reidentifyTaggerQueueItem(
        item.id,
        splitSingles: splitSingles,
      );
      if (!mounted) return;
      _selectedCandidates.remove(item.id);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            splitSingles
                ? 'Split into ${updated.isNotEmpty ? updated.length : item.files.length} single item(s) and re-identified'
                : 'Re-identified "${_queueItemTitle(item)}"',
          ),
        ),
      );
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() => _actionError = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _actionError = '$e');
    } finally {
      if (mounted) setState(() => _busyQueueItems.remove(item.id));
    }
  }

  Color _confidenceColor(AppColors c, int percent) {
    if (percent >= 85) return c.ok;
    if (percent >= 55) return c.warn;
    return c.err;
  }

  void _onSearchChanged(String raw) {
    _searchDebounce?.cancel();
    setState(() {
      _searchQuery = raw;
      if (raw.trim().isEmpty) {
        _searching = false;
        _searchError = null;
        _searchResult = null;
      }
    });
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return;
    _searchDebounce = Timer(
      const Duration(milliseconds: 300),
      () => unawaited(_runSearch(trimmed)),
    );
  }

  Future<void> _runSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      if (mounted) {
        setState(() {
          _searching = false;
          _searchError = null;
          _searchResult = null;
        });
      }
      return;
    }

    final client = ref.read(subsonicClientProvider);
    if (client == null) return;
    if (mounted) {
      setState(() {
        _searching = true;
        _searchError = null;
      });
    }
    try {
      final result = await client.search3(
        trimmed,
        songCount: 10,
        albumCount: 8,
        artistCount: 8,
      );
      if (!mounted || _searchCtrl.text.trim() != trimmed) return;
      setState(() {
        _searchResult = result;
        _searching = false;
        _searchError = null;
      });
    } on SubsonicException catch (e) {
      if (!mounted || _searchCtrl.text.trim() != trimmed) return;
      setState(() {
        _searching = false;
        _searchError = e.message;
      });
    } catch (e) {
      if (!mounted || _searchCtrl.text.trim() != trimmed) return;
      setState(() {
        _searching = false;
        _searchError = '$e';
      });
    }
  }

  Future<void> _enqueueLibraryItem({
    required String key,
    required String label,
    List<String>? songIds,
    String? albumId,
    String? artistId,
  }) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _enqueuingKeys.contains(key)) return;
    setState(() {
      _enqueuingKeys.add(key);
      _actionError = null;
    });
    try {
      final res = await client.enqueueLibraryForTagger(
        songIds: songIds,
        albumId: albumId,
        artistId: artistId,
      );
      if (!mounted) return;
      final count = res.count > 0 ? res.count : 1;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            'Queued "$label" ($count ${count == 1 ? 'item' : 'items'}) for Beets auto-tagging',
          ),
        ),
      );
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Auto-tag failed: ${e.message}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text('Auto-tag failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _enqueuingKeys.remove(key));
    }
  }

  (String, Color) _beetsStatusBadge(BuildContext context) {
    final c = context.colors;
    if (_loadingTagger && _status == null) {
      return ('Checking…', c.dim);
    }
    final status = _status;
    if (status == null) {
      return ('Not installed', c.dim);
    }
    if (status.installing) {
      return ('Installing…', c.warn);
    }
    if (!status.installed) {
      return ('Not installed', c.dim);
    }
    if (!status.config.enabled) {
      return ('Disabled', c.warn);
    }
    return ('Ready', c.ok);
  }

  String _queueItemTitle(TaggerQueueItem item) {
    if (item.label.trim().isNotEmpty) return item.label.trim();
    if (item.sourceDir.isNotEmpty) {
      final segments = item.sourceDir
          .split('/')
          .where((s) => s.isNotEmpty)
          .toList();
      if (segments.isNotEmpty) return segments.last;
    }
    if (item.currentTags.isNotEmpty) {
      final first = item.currentTags.first;
      if (first.album.isNotEmpty) return first.album;
      if (first.title.isNotEmpty) return first.title;
    }
    if (item.files.isNotEmpty) {
      return item.files.first.split('/').last;
    }
    return item.id;
  }

  String _queueItemSubtitle(TaggerQueueItem item) {
    final parts = <String>[
      '${item.files.length} ${item.files.length == 1 ? 'file' : 'files'}',
    ];
    if (item.currentTags.isNotEmpty) {
      final first = item.currentTags.first;
      final meta = [
        if (first.artist.isNotEmpty) first.artist,
        if (first.album.isNotEmpty) first.album,
        if (first.year > 0) '${first.year}',
      ].join(' · ');
      if (meta.isNotEmpty) {
        parts.add(meta);
      } else if (first.title.isNotEmpty) {
        parts.add(first.title);
      }
    } else if (item.files.isNotEmpty) {
      parts.add(item.files.first.split('/').last);
    }
    return parts.join(' · ');
  }

  Widget _buildPill({
    required String label,
    required Color color,
    Key? key,
    bool showDot = false,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.32)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQueueItemCard(BuildContext context, TaggerQueueItem item) {
    final c = context.colors;
    final busy = _busyQueueItems.contains(item.id);
    final selectedId =
        _selectedCandidates[item.id] ?? item.bestCandidate?.id ?? '';
    TaggerCandidate? activeCandidate;
    for (final cand in item.candidates) {
      if (cand.id == selectedId) {
        activeCandidate = cand;
        break;
      }
    }
    activeCandidate ??= item.bestCandidate;

    final statusColor = switch (item.status) {
      'applied' => c.ok,
      'pending_review' => c.warn,
      'error' => c.err,
      _ => c.dim,
    };
    final effectiveTarget = _mbListenerActive
        ? _effectiveTargetQueueItem()
        : null;
    final isBrowserTaggerTarget =
        _mbListenerActive &&
        effectiveTarget != null &&
        effectiveTarget.id == item.id;

    return Container(
      key: Key('tagging-queue-item-${item.id}'),
      padding: const EdgeInsets.all(AppTokens.spaceMd),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(
          color: isBrowserTaggerTarget ? c.accent : c.line,
          width: isBrowserTaggerTarget ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          _queueItemTitle(item),
                          style: TextStyle(
                            color: c.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        _buildPill(
                          label: item.isLibraryItem ? 'Library' : 'Import',
                          color: item.isLibraryItem ? c.accent : c.ok,
                        ),
                        if (_mbListenerActive && _canManualReview(item.status))
                          InkWell(
                            key: Key('tagger-target-${item.id}'),
                            borderRadius: BorderRadius.circular(999),
                            onTap: () =>
                                setState(() => _targetQueueItemId = item.id),
                            child: _buildPill(
                              label: isBrowserTaggerTarget
                                  ? 'Tagger target'
                                  : 'Set as target',
                              color: isBrowserTaggerTarget ? c.accent : c.dim,
                              showDot: isBrowserTaggerTarget,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _queueItemSubtitle(item),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _buildPill(
                label: item.status.replaceAll('_', ' ').toUpperCase(),
                color: statusColor,
              ),
            ],
          ),
          if (item.error.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              item.error,
              style: TextStyle(color: c.err, fontSize: 12),
            ),
          ],
          if (item.candidates.isNotEmpty) ...[
            const SizedBox(height: 10),
            _buildCandidatePicker(
              context,
              item,
              activeCandidate: activeCandidate,
              busy: busy,
            ),
            if (activeCandidate != null) ...[
              const SizedBox(height: 8),
              _buildCandidatePreview(context, item, activeCandidate),
            ],
          ] else if (_canManualReview(item.status)) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: c.elevated.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                border: Border.all(color: c.line.withValues(alpha: 0.7)),
              ),
              child: Text(
                'No automatic matches found. Use "Search / MBID…" to look up a MusicBrainz release, or "Edit Tags" to tag manually.',
                style: TextStyle(color: c.dim, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Tooltip(
                message: 'Remove from queue (keeps audio files on disk)',
                child: TextButton.icon(
                  key: Key('tagger-remove-${item.id}'),
                  onPressed: busy ? null : () => unawaited(_deleteQueueItem(item)),
                  icon: Icon(LucideIcons.trash2, size: 14, color: c.err),
                  label: Text('Remove', style: TextStyle(color: c.err)),
                ),
              ),
              if (_canManualReview(item.status))
                OutlinedButton.icon(
                  key: Key('tagger-search-mbid-${item.id}'),
                  onPressed: busy
                      ? null
                      : () => unawaited(_openManualSearchDialog(item)),
                  icon: const Icon(LucideIcons.search, size: 14),
                  label: const Text('Search / MBID…'),
                ),
              if (_canManualReview(item.status))
                Tooltip(
                  message:
                      'Open MusicBrainz Release Editor pre-filled with this item\'s metadata (via POST, like Picard)',
                  child: OutlinedButton.icon(
                    key: Key('tagger-add-to-mb-${item.id}'),
                    onPressed: busy
                        ? null
                        : () => unawaited(
                              _openAddToMusicBrainz(
                                item,
                                activeCandidate: activeCandidate,
                              ),
                            ),
                    icon: const Icon(LucideIcons.filePlus2, size: 14),
                    label: const Text('Add to MusicBrainz…'),
                  ),
                ),
              if (_canManualReview(item.status) && _isSingleTrackItem(item))
                Tooltip(
                  message:
                      'Open MusicBrainz Standalone Recording editor pre-filled with this track (like Picard)',
                  child: OutlinedButton.icon(
                    key: Key('tagger-add-recording-mb-${item.id}'),
                    onPressed: busy
                        ? null
                        : () => unawaited(
                              _openAddToMusicBrainz(
                                item,
                                activeCandidate: activeCandidate,
                                standaloneRecording: true,
                              ),
                            ),
                    icon: const Icon(LucideIcons.disc3, size: 14),
                    label: const Text('Add Recording…'),
                  ),
                ),
              if (_mbListenerActive && _canManualReview(item.status))
                Tooltip(
                  message:
                      'Search on musicbrainz.org with the green [Tagger] button enabled',
                  child: OutlinedButton.icon(
                    key: Key('tagger-browse-mb-${item.id}'),
                    onPressed: busy
                        ? null
                        : () => unawaited(
                              _openMusicBrainzSearchInBrowser(item: item),
                            ),
                    icon: const Icon(LucideIcons.globe, size: 14),
                    label: const Text('Browse MB'),
                  ),
                ),
              if (_canManualReview(item.status))
                OutlinedButton.icon(
                  key: Key('tagger-edit-tags-${item.id}'),
                  onPressed: busy
                      ? null
                      : () => unawaited(
                            _openManualTagEditDialog(item, activeCandidate),
                          ),
                  icon: const Icon(LucideIcons.pencil, size: 14),
                  label: const Text('Edit Tags'),
                ),
              if (item.status != 'applied')
                OutlinedButton.icon(
                  key: Key('tagger-reidentify-${item.id}'),
                  onPressed: busy
                      ? null
                      : () => unawaited(_reidentifyQueueItem(item)),
                  icon: const Icon(LucideIcons.refreshCw, size: 14),
                  label: const Text('Re-identify'),
                ),
              if (item.status != 'applied' && item.files.length > 1)
                OutlinedButton.icon(
                  key: Key('tagger-split-singles-${item.id}'),
                  onPressed: busy
                      ? null
                      : () => unawaited(
                            _reidentifyQueueItem(item, splitSingles: true),
                          ),
                  icon: const Icon(LucideIcons.split, size: 14),
                  label: const Text('Split to Singles'),
                ),
              if (item.status == 'pending_review')
                OutlinedButton.icon(
                  key: Key('tagger-skip-${item.id}'),
                  onPressed: busy ? null : () => unawaited(_skipQueueItem(item)),
                  icon: const Icon(LucideIcons.skipForward, size: 14),
                  label: const Text('Skip'),
                ),
              if (item.status == 'pending_review' ||
                  item.status == 'needs_review')
                FilledButton.icon(
                  key: Key('tagger-apply-${item.id}'),
                  onPressed: busy || activeCandidate == null
                      ? null
                      : () => unawaited(_applyQueueItem(item, activeCandidate)),
                  icon: busy
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.check, size: 15),
                  label: const Text('Apply'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCandidatePicker(
    BuildContext context,
    TaggerQueueItem item, {
    required TaggerCandidate? activeCandidate,
    required bool busy,
  }) {
    final c = context.colors;
    final candidates = item.candidates;

    Widget buildRow(int index) {
      final cand = candidates[index];
      final isSelected = activeCandidate?.id == cand.id;
      final confidencePct = cand.confidencePercent;
      final confidenceColor = _confidenceColor(c, confidencePct);
      final titleText = _candidateDisplayTitle(cand, fallbackIndex: index);
      final headline = [
        titleText,
        if (cand.artist.isNotEmpty) cand.artist,
        if (cand.year > 0) '${cand.year}',
      ].join(' · ');
      final metaDetails = _candidateMetaDetails(cand);

      return Material(
        color: Colors.transparent,
        child: InkWell(
          key: Key('tagger-candidate-row-${item.id}-${cand.id}'),
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
          onTap: busy
              ? null
              : () => setState(() => _selectedCandidates[item.id] = cand.id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? c.accent.withValues(alpha: 0.11)
                  : c.elevated.withValues(alpha: 0.42),
              borderRadius: BorderRadius.circular(AppTokens.radiusSm),
              border: Border.all(
                color: isSelected ? c.accent : c.line.withValues(alpha: 0.7),
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (isSelected)
                  Icon(LucideIcons.circleCheck, size: 16, color: c.accent)
                else
                  Container(
                    width: 15,
                    height: 15,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: c.faint, width: 1.5),
                    ),
                  ),
                const SizedBox(width: 8),
                _CandidateCoverThumbnail(coverUrl: cand.coverUrl, size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        headline,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.text,
                          fontSize: 12.5,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _buildPill(
                            key: Key(
                              'tagger-candidate-confidence-${item.id}-${cand.id}',
                            ),
                            label: '$confidencePct%',
                            color: confidenceColor,
                            showDot: true,
                          ),
                          if (metaDetails.isNotEmpty)
                            Text(
                              metaDetails.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: c.dim, fontSize: 11.5),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Text(
            candidates.length == 1
                ? 'Match candidate'
                : 'Match candidates (${candidates.length})',
            style: TextStyle(
              color: c.dim,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (candidates.length > 3)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: ListView.separated(
              shrinkWrap: true,
              primary: false,
              itemCount: candidates.length,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (_, idx) => buildRow(idx),
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < candidates.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                buildRow(i),
              ],
            ],
          ),
      ],
    );
  }

  static List<({String field, String before, String after, bool changed})>
  _computeTrackTagDiffs(TaggerTrackMatch match) {
    final b = match.before;
    final a = match.after;

    String fmtNumPair(int val, int total) {
      if (val <= 0 && total <= 0) return '';
      if (total > 0) return '$val/$total';
      return '$val';
    }

    String fmtYear(int y) => y > 0 ? '$y' : '';

    String shortId(String id) =>
        id.length > 13 ? '${id.substring(0, 8)}…${id.substring(id.length - 4)}' : id;

    final entries = <(String, String, String)>[
      ('Title', b.title.trim(), a.title.trim()),
      ('Artist', b.artist.trim(), a.artist.trim()),
      ('Album', b.album.trim(), a.album.trim()),
      ('Album Artist', b.albumArtist.trim(), a.albumArtist.trim()),
      ('Year', fmtYear(b.year), fmtYear(a.year)),
      ('Track', fmtNumPair(b.track, b.trackTotal), fmtNumPair(a.track, a.trackTotal)),
      ('Disc', fmtNumPair(b.disc, b.discTotal), fmtNumPair(a.disc, a.discTotal)),
      ('Genre', b.genre.trim(), a.genre.trim()),
      (
        'MB Track ID',
        shortId(b.mbRecordingId.trim()),
        shortId(a.mbRecordingId.trim()),
      ),
      (
        'MB Release ID',
        shortId(b.mbReleaseId.trim()),
        shortId(a.mbReleaseId.trim()),
      ),
    ];

    return [
      for (final (field, before, after) in entries)
        if (before.isNotEmpty || after.isNotEmpty)
          (
            field: field,
            before: before,
            after: after,
            changed: before != after,
          ),
    ];
  }

  Widget _buildCandidatePreview(
    BuildContext context,
    TaggerQueueItem item,
    TaggerCandidate candidate,
  ) {
    final c = context.colors;
    final tracks = candidate.tracks;
    final trackDiffs = [
      for (final t in tracks) _computeTrackTagDiffs(t),
    ];
    var totalChangedFields = 0;
    var tracksWithChanges = 0;
    for (var i = 0; i < tracks.length; i++) {
      final changedCount = trackDiffs[i].where((d) => d.changed).length;
      final pathChanged =
          tracks[i].destPath.isNotEmpty &&
          tracks[i].sourcePath.isNotEmpty &&
          !tracks[i].sourcePath.endsWith(tracks[i].destPath);
      if (changedCount > 0 || pathChanged) {
        tracksWithChanges++;
      }
      totalChangedFields += changedCount;
    }

    final isExpanded =
        _expandedDiffItems[item.id] ??
        (item.status == 'pending_review' && tracks.isNotEmpty);
    final showAllFields = _showUnchangedTagItems.contains(item.id);

    final confidencePct = candidate.confidencePercent;
    final confidenceColor = _confidenceColor(c, confidencePct);
    final metaDetails = <String>[
      if (candidate.dataSource.isNotEmpty) candidate.dataSource,
      if (candidate.trackCount > 0) '${candidate.trackCount} tracks',
      if (candidate.country.isNotEmpty) candidate.country,
      if (candidate.media.isNotEmpty) candidate.media,
      if (candidate.label.isNotEmpty) candidate.label,
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.elevated.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.line.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          [
                            if (candidate.album.isNotEmpty) candidate.album,
                            if (candidate.artist.isNotEmpty) candidate.artist,
                            if (candidate.year > 0) '${candidate.year}',
                          ].join(' · '),
                          style: TextStyle(
                            color: c.text,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        _buildPill(
                          key: Key('tagger-confidence-${item.id}-${candidate.id}'),
                          label: '$confidencePct% match',
                          color: confidenceColor,
                          showDot: true,
                        ),
                      ],
                    ),
                    if (metaDetails.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        metaDetails.join(' · '),
                        style: TextStyle(color: c.dim, fontSize: 11.5),
                      ),
                    ],
                  ],
                ),
              ),
              if (tracks.isNotEmpty) ...[
                const SizedBox(width: 8),
                _buildPill(
                  label: totalChangedFields > 0
                      ? '$totalChangedFields ${totalChangedFields == 1 ? 'change' : 'changes'} ($tracksWithChanges/${tracks.length})'
                      : 'No tag changes',
                  color: totalChangedFields > 0 ? c.accent : c.ok,
                ),
              ],
            ],
          ),
          if (tracks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  onTap: () => setState(() {
                    _expandedDiffItems[item.id] = !isExpanded;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isExpanded
                              ? LucideIcons.chevronDown
                              : LucideIcons.chevronRight,
                          size: 14,
                          color: c.accent,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          isExpanded
                              ? 'Hide track changes (${tracks.length})'
                              : 'Show track changes (${tracks.length})',
                          style: TextStyle(
                            color: c.accent,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const Spacer(),
                if (isExpanded)
                  InkWell(
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    onTap: () => setState(() {
                      if (showAllFields) {
                        _showUnchangedTagItems.remove(item.id);
                      } else {
                        _showUnchangedTagItems.add(item.id);
                      }
                    }),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        showAllFields ? 'Changes only' : 'Show all tags',
                        style: TextStyle(
                          color: c.dim,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (isExpanded) ...[
              const SizedBox(height: 8),
              Container(
                constraints: const BoxConstraints(maxHeight: 360),
                decoration: BoxDecoration(
                  color: c.bg.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                  border: Border.all(color: c.line.withValues(alpha: 0.65)),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  primary: false,
                  padding: const EdgeInsets.all(8),
                  itemCount: tracks.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 12,
                    color: c.line.withValues(alpha: 0.45),
                  ),
                  itemBuilder: (context, idx) => _buildTrackDiffEntry(
                    context,
                    tracks[idx],
                    trackDiffs[idx],
                    showAllFields: showAllFields,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildTrackDiffEntry(
    BuildContext context,
    TaggerTrackMatch match,
    List<({String field, String before, String after, bool changed})> diffs, {
    required bool showAllFields,
  }) {
    final c = context.colors;
    final changedDiffs = diffs.where((d) => d.changed).toList(growable: false);
    final visibleDiffs = showAllFields ? diffs : changedDiffs;
    final fileName = match.before.filename.isNotEmpty
        ? match.before.filename
        : match.sourcePath.split('/').last;
    final trackNum = match.after.track > 0
        ? match.after.track
        : match.before.track;
    final discNum = match.after.disc > 0 ? match.after.disc : match.before.disc;
    final trackPrefix = discNum > 1 && trackNum > 0
        ? 'D$discNum·${trackNum.toString().padLeft(2, '0')}'
        : trackNum > 0
        ? trackNum.toString().padLeft(2, '0')
        : '—';
    final displayTitle = match.after.title.isNotEmpty
        ? match.after.title
        : (match.before.title.isNotEmpty ? match.before.title : fileName);
    final trackMatchPct = ((1.0 - match.distance) * 100).round().clamp(0, 100);
    final showMove =
        match.destPath.isNotEmpty &&
        match.sourcePath.isNotEmpty &&
        !match.sourcePath.endsWith(match.destPath);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: c.elevated,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                trackPrefix,
                style: TextStyle(
                  color: c.dim,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: c.text,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              changedDiffs.isEmpty
                  ? 'Unchanged · $trackMatchPct%'
                  : '${changedDiffs.length} ${changedDiffs.length == 1 ? 'tag' : 'tags'} · $trackMatchPct%',
              style: TextStyle(
                color: changedDiffs.isEmpty ? c.dim : c.warn,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        if (fileName.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            showMove ? '$fileName → ${match.destPath}' : fileName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: showMove ? c.accent.withValues(alpha: 0.9) : c.faint,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
          ),
        ],
        if (visibleDiffs.isNotEmpty) ...[
          const SizedBox(height: 6),
          for (final d in visibleDiffs)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 92,
                    child: Text(
                      d.field,
                      style: TextStyle(
                        color: d.changed ? c.dim : c.faint,
                        fontSize: 11,
                        fontWeight: d.changed
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ),
                  Expanded(
                    child: d.changed
                        ? Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: d.before.isEmpty
                                      ? '(empty)'
                                      : d.before,
                                  style: TextStyle(
                                    color: d.before.isEmpty
                                        ? c.faint
                                        : c.err.withValues(alpha: 0.88),
                                    fontSize: 11.5,
                                    decoration: d.before.isEmpty
                                        ? null
                                        : TextDecoration.lineThrough,
                                    decorationColor: c.err.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                                TextSpan(
                                  text: '  →  ',
                                  style: TextStyle(
                                    color: c.faint,
                                    fontSize: 11,
                                  ),
                                ),
                                TextSpan(
                                  text: d.after.isEmpty ? '(clear)' : d.after,
                                  style: TextStyle(
                                    color: d.after.isEmpty ? c.warn : c.ok,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : Text(
                            d.after,
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 11.5,
                            ),
                          ),
                  ),
                ],
              ),
            ),
        ] else if (changedDiffs.isEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'All existing tags already match this release.',
            style: TextStyle(color: c.faint, fontSize: 11),
          ),
        ],
      ],
    );
  }

  Widget _buildLibraryResultRow({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required String enqueueKey,
    required VoidCallback onEditTags,
    required VoidCallback onAutoTag,
  }) {
    final c = context.colors;
    final enqueuing = _enqueuingKeys.contains(enqueueKey);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: c.dim),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.dim, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: onEditTags,
                icon: const Icon(LucideIcons.tags, size: 14),
                label: const Text('Edit tags'),
              ),
              FilledButton.tonalIcon(
                onPressed: (_beetsReady && !enqueuing) ? onAutoTag : null,
                icon: enqueuing
                    ? const SizedBox(
                        width: 13,
                        height: 13,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(LucideIcons.sparkles, size: 14),
                label: const Text('Auto-tag'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(BuildContext context) {
    final c = context.colors;
    if (_searching) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (_searchError != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          _searchError!,
          style: TextStyle(color: c.err, fontSize: 12.5),
        ),
      );
    }
    if (_searchQuery.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Text(
          'Search for a song, album, or artist to edit tags or send to Beets.',
          style: TextStyle(color: c.dim, fontSize: 12.5),
        ),
      );
    }

    final result = _searchResult;
    if (result == null) return const SizedBox.shrink();

    final rows = <Widget>[];
    switch (_filter) {
      case _LibraryTagFilter.songs:
        for (final track in result.songs) {
          final subtitle = [
            if (track.formattedArtist.isNotEmpty) track.formattedArtist,
            if (track.album.isNotEmpty) track.album,
            if (track.year > 0) '${track.year}',
          ].join(' · ');
          rows.add(
            _buildLibraryResultRow(
              context: context,
              icon: LucideIcons.music,
              title: track.title,
              subtitle: subtitle,
              enqueueKey: 'song:${track.id}',
              onEditTags: () async {
                final saved = await showSongTagEditorDialog(
                  context,
                  ref,
                  songId: track.id,
                  initialTitle: track.title,
                  albumId: track.albumId,
                  artistId: track.artistId,
                );
                if (saved && mounted) {
                  await _runSearch(_searchCtrl.text.trim());
                }
              },
              onAutoTag: () => unawaited(
                _enqueueLibraryItem(
                  key: 'song:${track.id}',
                  label: track.title,
                  songIds: [track.id],
                ),
              ),
            ),
          );
        }
      case _LibraryTagFilter.albums:
        for (final album in result.albums) {
          final subtitle = [
            if (album.formattedArtist.isNotEmpty) album.formattedArtist,
            if (album.year > 0) '${album.year}',
            if (album.songCount > 0)
              '${album.songCount} ${album.songCount == 1 ? 'track' : 'tracks'}',
          ].join(' · ');
          rows.add(
            _buildLibraryResultRow(
              context: context,
              icon: LucideIcons.disc3,
              title: album.name,
              subtitle: subtitle,
              enqueueKey: 'album:${album.id}',
              onEditTags: () async {
                final saved = await showAlbumTagEditorDialog(
                  context,
                  ref,
                  albumId: album.id,
                  initialName: album.name,
                );
                if (saved && mounted) {
                  await _runSearch(_searchCtrl.text.trim());
                }
              },
              onAutoTag: () => unawaited(
                _enqueueLibraryItem(
                  key: 'album:${album.id}',
                  label: album.name,
                  albumId: album.id,
                ),
              ),
            ),
          );
        }
      case _LibraryTagFilter.artists:
        for (final artist in result.artists) {
          final subtitle =
              '${artist.albumCount} ${artist.albumCount == 1 ? 'album' : 'albums'}';
          rows.add(
            _buildLibraryResultRow(
              context: context,
              icon: LucideIcons.user,
              title: artist.name,
              subtitle: subtitle,
              enqueueKey: 'artist:${artist.id}',
              onEditTags: () async {
                final saved = await showArtistTagEditorDialog(
                  context,
                  ref,
                  artistId: artist.id,
                  initialName: artist.name,
                );
                if (saved && mounted) {
                  await _runSearch(_searchCtrl.text.trim());
                }
              },
              onAutoTag: () => unawaited(
                _enqueueLibraryItem(
                  key: 'artist:${artist.id}',
                  label: artist.name,
                  artistId: artist.id,
                ),
              ),
            ),
          );
        }
    }

    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Text(
          'No matching ${_filter.label.toLowerCase()} found for "${_searchQuery.trim()}".',
          style: TextStyle(color: c.dim, fontSize: 12.5),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SettingsHairline(),
          rows[i],
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final hPad = SettingsLayoutScope.rowHorizontalPadding(context);
    final srv = ref.watch(activeServerProvider);
    final uploadSupported =
        ref.watch(uploadSupportedProvider).asData?.value ?? false;

    if (srv != null && srv.id != _loadedServerId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_loadTagger());
      });
    }

    final (statusLabel, statusColor) = _beetsStatusBadge(context);
    final notInstalled =
        !_loadingTagger &&
        _status != null &&
        !_status!.installed &&
        !_status!.installing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsEditorialList(
          subheading: 'Import Tagging & Uploads',
          topPadding: 12,
          children: [
            if (uploadSupported)
              SettingsActionRow(
                icon: LucideIcons.upload,
                title: 'Upload music',
                subtitle: 'Send audio files or archives to import and tag',
                onTap: () => unawaited(_openUploadDialog()),
              ),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Beets Tagging Queue',
                              style: TextStyle(
                                color: c.text,
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            _buildPill(
                              key: const Key('tagging-beets-status-badge'),
                              label: statusLabel,
                              color: statusColor,
                              showDot: true,
                            ),
                            Text(
                              '${_queue.length} ${_queue.length == 1 ? 'item' : 'items'}',
                              style: TextStyle(color: c.dim, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (_queue.any((q) => _isFinishedStatus(q.status))) ...[
                        Tooltip(
                          message:
                              'Remove all applied, skipped, and errored items from queue (keeps files on disk)',
                          child: TextButton.icon(
                            key: const Key(
                              'tagging-queue-clear-finished-button',
                            ),
                            onPressed: _clearingFinished || _loadingTagger
                                ? null
                                : () => unawaited(_clearFinishedQueueItems()),
                            icon: _clearingFinished
                                ? const SizedBox(
                                    width: 13,
                                    height: 13,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Icon(
                                    LucideIcons.eraser,
                                    size: 14,
                                    color: c.dim,
                                  ),
                            label: Text(
                              'Clear finished',
                              style: TextStyle(color: c.dim, fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      IconButton(
                        key: const Key('tagging-queue-refresh-button'),
                        tooltip: 'Refresh tagging queue',
                        visualDensity: VisualDensity.compact,
                        onPressed: _loadingTagger
                            ? null
                            : () => unawaited(_loadTagger()),
                        icon: _loadingTagger
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Icon(
                                LucideIcons.refreshCw,
                                size: 15,
                                color: c.dim,
                              ),
                      ),
                    ],
                  ),
                  if (_taggerError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.err.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(
                          color: c.err.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _taggerError!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                    ),
                  ],
                  if (_actionError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: c.err.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                        border: Border.all(
                          color: c.err.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        _actionError!,
                        style: TextStyle(color: c.err, fontSize: 12.5),
                      ),
                    ),
                  ],
                  if (notInstalled) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: c.bg,
                        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Beets is not installed on this server yet. '
                            'You can still edit tags manually below, or install Beets for automatic matching.',
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                          ),
                          if (srv?.canOpenAdmin == true) ...[
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: () => context.push('/admin'),
                              icon: const Icon(LucideIcons.shield, size: 14),
                              label: const Text('Open Server Admin'),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (_browserIntegrationSupported) ...[
                    const SizedBox(height: 10),
                    _buildMusicBrainzBrowserIntegrationBar(context),
                    const SizedBox(height: 10),
                    _buildMusicBrainzAccountBar(context),
                  ],
                  const SizedBox(height: 12),
                  if (_loadingTagger && _queue.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_queue.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        'No items in the tagging queue.',
                        style: TextStyle(color: c.dim, fontSize: 12.5),
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var i = 0; i < _queue.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _buildQueueItemCard(context, _queue[i]),
                        ],
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
        SettingsEditorialList(
          subheading: 'Existing Library Tagging',
          topPadding: 24,
          children: [
            Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('tagging-library-search-field'),
                    controller: _searchCtrl,
                    onChanged: _onSearchChanged,
                    onSubmitted: (v) => unawaited(_runSearch(v.trim())),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'Search songs, albums, or artists…',
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: c.dim,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchCtrl.clear();
                                _onSearchChanged('');
                              },
                              icon: Icon(
                                LucideIcons.x,
                                size: 15,
                                color: c.dim,
                              ),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<_LibraryTagFilter>(
                    segments: [
                      for (final f in _LibraryTagFilter.values)
                        ButtonSegment<_LibraryTagFilter>(
                          value: f,
                          label: Text(_filterLabel(f)),
                        ),
                    ],
                    selected: {_filter},
                    onSelectionChanged: (selection) {
                      if (selection.isNotEmpty) {
                        setState(() => _filter = selection.first);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  _buildSearchResults(context),
                ],
              ),
            ),
          ],
        ),
        if (srv?.canOpenAdmin == true)
          SettingsEditorialList(
            subheading: 'Server Tagger Settings',
            topPadding: 24,
            children: [
              SettingsActionRow(
                icon: LucideIcons.shield,
                iconColor: c.accent,
                title: 'Beets setup & path templates',
                subtitle:
                    'Manage Beets installation, auto-tag config, and path templates',
                onTap: () => context.push('/admin'),
              ),
            ],
          ),
      ],
    );
  }

  String _filterLabel(_LibraryTagFilter f) {
    final res = _searchResult;
    if (res == null) return f.label;
    final count = switch (f) {
      _LibraryTagFilter.songs => res.songs.length,
      _LibraryTagFilter.albums => res.albums.length,
      _LibraryTagFilter.artists => res.artists.length,
    };
    return '${f.label} ($count)';
  }

  Widget _buildMusicBrainzBrowserIntegrationBar(BuildContext context) {
    final c = context.colors;
    final target = _mbListenerActive ? _effectiveTargetQueueItem() : null;

    return Container(
      key: const Key('tagger-mb-browser-integration'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _mbListenerActive
            ? c.accent.withValues(alpha: 0.08)
            : c.elevated.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(
          color: _mbListenerActive
              ? c.accent.withValues(alpha: 0.35)
              : c.line.withValues(alpha: 0.75),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.radio,
                size: 15,
                color: _mbListenerActive ? c.accent : c.dim,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'MusicBrainz Browser Integration',
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    _buildPill(
                      key: const Key('tagger-mb-listener-status'),
                      label: _mbListenerStarting
                          ? 'Starting…'
                          : (_mbListenerActive
                                ? 'Listening :$_mbListenerPort'
                                : 'Off'),
                      color: _mbListenerActive ? c.ok : c.dim,
                      showDot: _mbListenerActive,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 78,
                child: TextField(
                  key: const Key('tagger-mb-port-field'),
                  controller: _mbPortCtrl,
                  enabled: !_mbListenerActive && !_mbListenerStarting,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(5),
                  ],
                  style: TextStyle(
                    fontSize: 12,
                    color: _mbListenerActive ? c.dim : c.text,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Port',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                key: const Key('tagger-mb-listener-switch'),
                value: _mbListenerActive,
                onChanged: _mbListenerStarting
                    ? null
                    : (v) => unawaited(_toggleMusicBrainzListener(v)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _mbListenerActive
                ? 'Listening on 127.0.0.1:$_mbListenerPort (Picard-compatible tport). '
                      'Click the green [Tagger] button on musicbrainz.org to attach releases directly here.'
                : 'Enable to receive releases directly from musicbrainz.org\'s green [Tagger] button while in this menu (stops automatically when you leave).',
            style: TextStyle(color: c.dim, fontSize: 11.5, height: 1.35),
          ),
          if (_mbListenerActive) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  target != null
                      ? 'Target: ${_queueItemTitle(target)}'
                      : 'No reviewable queue item targeted',
                  style: TextStyle(
                    color: target != null ? c.text : c.warn,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('tagger-mb-open-browser'),
                  onPressed: () => unawaited(
                    _openMusicBrainzSearchInBrowser(item: target),
                  ),
                  icon: const Icon(LucideIcons.externalLink, size: 13),
                  label: const Text('Open MusicBrainz'),
                ),
              ],
            ),
          ],
          if (_mbLastReceivedSummary != null) ...[
            const SizedBox(height: 6),
            Text(
              _mbLastReceivedSummary!,
              key: const Key('tagger-mb-last-received'),
              style: TextStyle(
                color: c.accent,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
          if (_mbListenerError != null) ...[
            const SizedBox(height: 6),
            Text(
              _mbListenerError!,
              key: const Key('tagger-mb-listener-error'),
              style: TextStyle(color: c.err, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMusicBrainzAccountBar(BuildContext context) {
    final c = context.colors;
    final st = _mbOAuthState;

    return Container(
      key: const Key('tagger-mb-account-card'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: st.isLoggedIn
            ? c.ok.withValues(alpha: 0.08)
            : c.elevated.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(
          color: st.isLoggedIn
              ? c.ok.withValues(alpha: 0.35)
              : c.line.withValues(alpha: 0.75),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                LucideIcons.userCheck,
                size: 15,
                color: st.isLoggedIn ? c.ok : c.dim,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'MusicBrainz Account',
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    _buildPill(
                      key: const Key('tagger-mb-account-status'),
                      label: st.isLoggedIn
                          ? 'Logged in as ${st.username}'
                          : (st.isLoggingIn
                                ? 'Waiting for browser…'
                                : 'Signed out'),
                      color: st.isLoggedIn
                          ? c.ok
                          : (st.isLoggingIn ? c.accent : c.dim),
                      showDot: st.isLoggedIn || st.isLoggingIn,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (st.isLoggedIn)
                OutlinedButton.icon(
                  key: const Key('tagger-mb-oauth-logout'),
                  onPressed: st.isLoggingOut
                      ? null
                      : () => unawaited(_logoutMusicBrainzOAuth()),
                  icon: const Icon(LucideIcons.logOut, size: 13),
                  label: Text(st.isLoggingOut ? 'Logging out…' : 'Log out'),
                )
              else if (st.isLoggingIn)
                OutlinedButton.icon(
                  key: const Key('tagger-mb-oauth-cancel'),
                  onPressed: () => unawaited(_cancelMusicBrainzOAuthLogin()),
                  icon: const Icon(LucideIcons.x, size: 13),
                  label: const Text('Cancel'),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Tooltip(
                      message: 'Configure MetaBrainz OAuth Client ID',
                      child: OutlinedButton.icon(
                        key: const Key('tagger-mb-oauth-config-toggle'),
                        onPressed: () => setState(
                          () => _mbOAuthConfigExpanded =
                              !_mbOAuthConfigExpanded,
                        ),
                        icon: const Icon(LucideIcons.keyRound, size: 13),
                        label: const Text('App ID'),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      key: const Key('tagger-mb-oauth-login'),
                      onPressed: () => unawaited(_startMusicBrainzOAuthLogin()),
                      icon: const Icon(LucideIcons.logIn, size: 13),
                      label: const Text('Log in…'),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            st.isLoggedIn
                ? 'Authorized via MetaBrainz OAuth2 (PKCE). Tokens are stored in Kikite\'s encrypted credential store.'
                : 'Sign in with your MusicBrainz account via browser OAuth2 (PKCE + loopback redirect, matching Picard).',
            style: TextStyle(color: c.dim, fontSize: 11.5, height: 1.35),
          ),
          if (_mbOAuthConfigExpanded && !st.isLoggedIn) ...[
            const SizedBox(height: 10),
            Text(
              'Register an application on MetaBrainz with Redirect URIs http://127.0.0.1:8000/auth (plus 8001–8004 as fallbacks), then paste its Client ID & Secret below.',
              style: TextStyle(color: c.dim, fontSize: 11.5, height: 1.35),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('tagger-mb-oauth-client-id'),
                    controller: _mbOAuthClientIdCtrl,
                    style: TextStyle(fontSize: 12, color: c.text),
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'MetaBrainz OAuth Client ID',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('tagger-mb-oauth-client-secret'),
                    controller: _mbOAuthClientSecretCtrl,
                    obscureText: true,
                    style: TextStyle(fontSize: 12, color: c.text),
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Client Secret',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.tonalIcon(
                  key: const Key('tagger-mb-oauth-save-client'),
                  onPressed: () =>
                      unawaited(_saveMusicBrainzOAuthClientCredentials()),
                  icon: const Icon(LucideIcons.save, size: 13),
                  label: const Text('Save App ID'),
                ),
                OutlinedButton.icon(
                  key: const Key('tagger-mb-oauth-register-link'),
                  onPressed: () => unawaited(
                    _launchExternalUri(Uri.parse(kMetaBrainzApplicationsUrl)),
                  ),
                  icon: const Icon(LucideIcons.externalLink, size: 13),
                  label: const Text('Register on MetaBrainz'),
                ),
              ],
            ),
          ],
          if (st.lastError != null && st.lastError!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              st.lastError!,
              key: const Key('tagger-mb-oauth-error'),
              style: TextStyle(color: c.err, fontSize: 11.5),
            ),
          ],
        ],
      ),
    );
  }
}

// =============================================================================
// Picard-Style Candidate Helpers & Thumbnail
// =============================================================================

String _candidateDisplayTitle(
  TaggerCandidate? cand, {
  int fallbackIndex = 0,
}) {
  if (cand == null) return '';
  if (cand.album.trim().isNotEmpty) return cand.album.trim();
  for (final t in cand.tracks) {
    if (t.after.title.trim().isNotEmpty) return t.after.title.trim();
  }
  return 'Match ${fallbackIndex + 1}';
}

List<String> _candidateMetaDetails(TaggerCandidate cand) => <String>[
  if (cand.dataSource.trim().isNotEmpty) cand.dataSource.trim(),
  if (cand.trackCount > 0)
    '${cand.trackCount} ${cand.trackCount == 1 ? 'track' : 'tracks'}',
  if (cand.country.trim().isNotEmpty) cand.country.trim(),
  if (cand.media.trim().isNotEmpty) cand.media.trim(),
  if (cand.label.trim().isNotEmpty) cand.label.trim(),
];

Color _confidenceBadgeColor(AppColors c, int percent) {
  if (percent >= 85) return c.ok;
  if (percent >= 55) return c.warn;
  return c.err;
}

final RegExp _audioExtPattern = RegExp(
  r'\.(flac|mp3|m4a|aac|ogg|opus|wav|aiff|aif|alac|wma|wv|ape|dsf|dff)$',
  caseSensitive: false,
);
final RegExp _leadingTrackNumPattern = RegExp(
  r'^(?:d?\d+[-.\s_]+)?\d{1,3}\s*[-._)]\s*',
  caseSensitive: false,
);

String _stripFilenameNoise(String rawPath) {
  final base = rawPath.split('/').last.split(r'\').last.trim();
  final noExt = base.replaceFirst(_audioExtPattern, '').trim();
  final noNum = noExt.replaceFirst(_leadingTrackNumPattern, '').trim();
  return noNum.replaceAll('_', ' ').trim();
}

({String artist, String album, String title}) _extractSearchHints(
  TaggerQueueItem item,
) {
  var artist = '';
  var album = '';
  var title = '';

  for (final tag in item.currentTags) {
    if (artist.isEmpty) {
      if (tag.albumArtist.trim().isNotEmpty) {
        artist = tag.albumArtist.trim();
      } else if (tag.artist.trim().isNotEmpty) {
        artist = tag.artist.trim();
      }
    }
    if (album.isEmpty && tag.album.trim().isNotEmpty) {
      album = tag.album.trim();
    }
    if (title.isEmpty && tag.title.trim().isNotEmpty) {
      title = tag.title.trim();
    }
  }

  // Only populate title from tags if single-track or album is blank so album
  // searches aren't over-constrained by the first track's title.
  if (item.files.length > 1 && album.isNotEmpty) {
    title = '';
  }

  // Fallback to filename / folder hints when tags are blank.
  if (artist.isEmpty && album.isEmpty && title.isEmpty) {
    final folderHint = item.label.trim().isNotEmpty
        ? item.label.trim()
        : (item.sourceDir.isNotEmpty
              ? item.sourceDir
                    .split('/')
                    .where((s) => s.isNotEmpty)
                    .lastOrNull ??
                    ''
              : '');
    if (folderHint.isNotEmpty) {
      final cleanFolder = folderHint
          .replaceAll(RegExp(r'\s*[\[\(][^\]\)]*[\]\)]\s*'), ' ')
          .replaceAll('_', ' ')
          .trim();
      final parts = cleanFolder.split(RegExp(r'\s+[-–—]\s+'));
      if (parts.length >= 2) {
        artist = parts.first.trim();
        album = parts.sublist(1).join(' - ').trim();
      } else if (item.files.length > 1) {
        album = cleanFolder;
      }
    }

    if (item.files.isNotEmpty) {
      final cleanFile = _stripFilenameNoise(item.files.first);
      if (cleanFile.isNotEmpty) {
        final parts = cleanFile.split(RegExp(r'\s+[-–—]\s+'));
        if (parts.length >= 2) {
          if (artist.isEmpty) artist = parts.first.trim();
          if (title.isEmpty) title = parts.sublist(1).join(' - ').trim();
        } else if (title.isEmpty && album.isEmpty) {
          title = cleanFile;
        }
      }
    }
  }

  return (artist: artist, album: album, title: title);
}

class _CandidateCoverThumbnail extends StatelessWidget {
  const _CandidateCoverThumbnail({
    required this.coverUrl,
    this.size = 40,
  });

  final String coverUrl;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget fallback() => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.line.withValues(alpha: 0.7)),
      ),
      alignment: Alignment.center,
      child: Icon(LucideIcons.disc3, size: size * 0.46, color: c.dim),
    );

    final url = coverUrl.trim();
    if (url.isEmpty) return fallback();

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTokens.radiusSm),
      child: SizedBox(
        width: size,
        height: size,
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => fallback(),
        ),
      ),
    );
  }
}

// =============================================================================
// Interactive MusicBrainz Search & MBID/URL Lookup Dialog
// =============================================================================

enum _ManualLookupMode {
  search('Search MusicBrainz'),
  mbid('MusicBrainz ID / URL');

  const _ManualLookupMode(this.label);
  final String label;
}

enum _MbidKind {
  auto('Auto'),
  release('Release'),
  recording('Recording');

  const _MbidKind(this.label);
  final String label;
}

class _TaggerManualSearchDialog extends ConsumerStatefulWidget {
  const _TaggerManualSearchDialog({
    required this.item,
    this.activeTaggerPort,
    this.onAddToMusicBrainz,
    this.onOpenInBrowser,
  });

  final TaggerQueueItem item;
  final int? activeTaggerPort;
  final Future<void> Function({String? overrideAlbum, String? overrideArtist})?
  onAddToMusicBrainz;
  final Future<void> Function({
    String? artist,
    String? album,
    String? title,
    String? query,
  })?
  onOpenInBrowser;

  @override
  ConsumerState<_TaggerManualSearchDialog> createState() =>
      _TaggerManualSearchDialogState();
}

class _TaggerManualSearchDialogState
    extends ConsumerState<_TaggerManualSearchDialog> {
  late final TextEditingController _artistCtrl;
  late final TextEditingController _albumCtrl;
  late final TextEditingController _titleCtrl;
  final TextEditingController _queryCtrl = TextEditingController();
  final TextEditingController _mbidCtrl = TextEditingController();

  _ManualLookupMode _mode = _ManualLookupMode.search;
  _MbidKind _mbidKind = _MbidKind.auto;
  ({String? kind, String id})? _parsedMbid;

  bool _searching = false;
  String? _attachingCandidateId;
  bool _attachingDirectMbid = false;
  bool _hasSearched = false;
  String? _error;
  List<TaggerCandidate> _results = const [];

  @override
  void initState() {
    super.initState();
    final hints = _extractSearchHints(widget.item);
    _artistCtrl = TextEditingController(text: hints.artist);
    _albumCtrl = TextEditingController(text: hints.album);
    _titleCtrl = TextEditingController(text: hints.title);
  }

  @override
  void dispose() {
    _artistCtrl.dispose();
    _albumCtrl.dispose();
    _titleCtrl.dispose();
    _queryCtrl.dispose();
    _mbidCtrl.dispose();
    super.dispose();
  }

  bool get _canRunSearch =>
      !_searching &&
      !_isAttaching &&
      (_artistCtrl.text.trim().isNotEmpty ||
          _albumCtrl.text.trim().isNotEmpty ||
          _titleCtrl.text.trim().isNotEmpty ||
          _queryCtrl.text.trim().isNotEmpty);

  bool get _isAttaching =>
      _attachingCandidateId != null || _attachingDirectMbid;

  void _onMbidInputChanged(String raw) {
    final parsed = extractMusicBrainzId(raw);
    setState(() {
      _parsedMbid = parsed;
      _error = null;
      if (parsed?.kind == 'release') {
        _mbidKind = _MbidKind.release;
      } else if (parsed?.kind == 'recording') {
        _mbidKind = _MbidKind.recording;
      }
    });
  }

  ({String? releaseId, String? recordingId})? _resolvedMbidParams() {
    final parsed = _parsedMbid ?? extractMusicBrainzId(_mbidCtrl.text);
    if (parsed == null) return null;
    final effectiveKind = switch (_mbidKind) {
      _MbidKind.release => 'release',
      _MbidKind.recording => 'recording',
      _MbidKind.auto => parsed.kind ?? 'release',
    };
    if (effectiveKind == 'recording') {
      return (releaseId: null, recordingId: parsed.id);
    }
    return (releaseId: parsed.id, recordingId: null);
  }

  Future<void> _runSearch() async {
    if (!_canRunSearch) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await client.searchTaggerCandidates(
        queueId: widget.item.id,
        artist: _artistCtrl.text.trim(),
        album: _albumCtrl.text.trim(),
        title: _titleCtrl.text.trim(),
        query: _queryCtrl.text.trim(),
        limit: 15,
      );
      if (!mounted) return;
      setState(() {
        _results = results;
        _hasSearched = true;
        _searching = false;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = '$e';
      });
    }
  }

  Future<void> _runMbidPreview() async {
    if (_searching || _isAttaching) return;
    final resolved = _resolvedMbidParams();
    if (resolved == null) {
      setState(
        () => _error =
            'Enter a valid MusicBrainz UUID or musicbrainz.org release/recording URL.',
      );
      return;
    }
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    setState(() {
      _searching = true;
      _error = null;
    });
    try {
      final results = await client.searchTaggerCandidates(
        queueId: widget.item.id,
        releaseId: resolved.releaseId,
        recordingId: resolved.recordingId,
        limit: 15,
      );
      if (!mounted) return;
      setState(() {
        _results = results;
        _hasSearched = true;
        _searching = false;
      });
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searching = false;
        _error = '$e';
      });
    }
  }

  Future<void> _lookupAndAttachMbid() async {
    if (_searching || _isAttaching) return;
    final resolved = _resolvedMbidParams();
    if (resolved == null) {
      setState(
        () => _error =
            'Enter a valid MusicBrainz UUID or musicbrainz.org release/recording URL.',
      );
      return;
    }
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    setState(() {
      _attachingDirectMbid = true;
      _error = null;
    });
    try {
      final attached = await client.attachTaggerCandidate(
        queueId: widget.item.id,
        releaseId: resolved.releaseId,
        recordingId: resolved.recordingId,
      );
      if (!mounted) return;
      Navigator.of(context).pop(attached);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _attachingDirectMbid = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _attachingDirectMbid = false;
        _error = '$e';
      });
    }
  }

  Future<void> _selectCandidate(TaggerCandidate cand) async {
    if (_isAttaching) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    setState(() {
      _attachingCandidateId = cand.id;
      _error = null;
    });
    try {
      final attached = await client.attachTaggerCandidate(
        queueId: widget.item.id,
        candidate: cand,
      );
      if (!mounted) return;
      Navigator.of(context).pop(attached);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _attachingCandidateId = null;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _attachingCandidateId = null;
        _error = '$e';
      });
    }
  }

  Widget _buildResultCard(BuildContext context, TaggerCandidate cand, int idx) {
    final c = context.colors;
    final confidencePct = cand.confidencePercent;
    final confidenceColor = _confidenceBadgeColor(c, confidencePct);
    final titleText = _candidateDisplayTitle(cand, fallbackIndex: idx);
    final subtitleParts = <String>[
      if (cand.artist.isNotEmpty) cand.artist,
      if (cand.year > 0) '${cand.year}',
    ];
    final metaDetails = _candidateMetaDetails(cand);
    final selectingThis = _attachingCandidateId == cand.id;

    return Container(
      key: Key('mb-search-result-${cand.id}'),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: c.elevated.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        border: Border.all(color: c.line.withValues(alpha: 0.7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _CandidateCoverThumbnail(coverUrl: cand.coverUrl, size: 44),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titleText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (subtitleParts.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.dim, fontSize: 12),
                  ),
                ],
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: confidenceColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: confidenceColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              color: confidenceColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$confidencePct%',
                            style: TextStyle(
                              color: confidenceColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (metaDetails.isNotEmpty)
                      Text(
                        metaDetails.join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: c.dim, fontSize: 11.5),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.tonal(
            key: Key('mb-search-select-${cand.id}'),
            onPressed: _isAttaching
                ? null
                : () => unawaited(_selectCandidate(cand)),
            child: selectingThis
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Select'),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchForm(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 420;
            final artistField = TextField(
              key: const Key('mb-search-artist'),
              controller: _artistCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(_runSearch()),
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Artist',
                hintText: 'e.g. Daft Punk',
              ),
            );
            final albumField = TextField(
              key: const Key('mb-search-album'),
              controller: _albumCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(_runSearch()),
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Album',
                hintText: 'e.g. Discovery',
              ),
            );
            final titleField = TextField(
              key: const Key('mb-search-title'),
              controller: _titleCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(_runSearch()),
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Title',
                hintText: 'Optional track title',
              ),
            );
            final queryField = TextField(
              key: const Key('mb-search-query'),
              controller: _queryCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(_runSearch()),
              decoration: const InputDecoration(
                isDense: true,
                labelText: 'Freeform Query',
                hintText: 'Any MusicBrainz query or catalog #',
              ),
            );

            if (narrow) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  artistField,
                  const SizedBox(height: 8),
                  albumField,
                  const SizedBox(height: 8),
                  titleField,
                  const SizedBox(height: 8),
                  queryField,
                ],
              );
            }
            return Column(
              children: [
                Row(
                  children: [
                    Expanded(child: artistField),
                    const SizedBox(width: 10),
                    Expanded(child: albumField),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: titleField),
                    const SizedBox(width: 10),
                    Expanded(child: queryField),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton.icon(
            key: const Key('mb-search-submit'),
            onPressed: _canRunSearch ? () => unawaited(_runSearch()) : null,
            icon: _searching
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(LucideIcons.search, size: 15),
            label: const Text('Search'),
          ),
        ),
      ],
    );
  }

  Widget _buildMbidForm(BuildContext context) {
    final c = context.colors;
    final raw = _mbidCtrl.text.trim();
    final parsed = _parsedMbid;
    final hasValidMbid = parsed != null;

    String? helperText;
    Color helperColor = c.dim;
    if (raw.isNotEmpty) {
      if (parsed == null) {
        helperText =
            'Enter a valid UUID or https://musicbrainz.org/release/... or /recording/... URL';
        helperColor = c.err;
      } else if (parsed.kind == 'release') {
        helperText = 'Detected Release MBID: ${parsed.id}';
        helperColor = c.ok;
      } else if (parsed.kind == 'recording') {
        helperText = 'Detected Recording MBID: ${parsed.id}';
        helperColor = c.ok;
      } else {
        final effective = _mbidKind == _MbidKind.recording
            ? 'Recording'
            : 'Release';
        helperText = 'Valid MBID (${parsed.id}) — will look up as $effective';
        helperColor = c.ok;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          key: const Key('mb-mbid-input'),
          controller: _mbidCtrl,
          onChanged: _onMbidInputChanged,
          onSubmitted: (_) => unawaited(_runMbidPreview()),
          decoration: const InputDecoration(
            isDense: true,
            labelText: 'MusicBrainz Release / Recording ID or URL',
            hintText:
                'https://musicbrainz.org/release/<uuid> or bare UUID',
            prefixIcon: Icon(LucideIcons.link, size: 15),
          ),
        ),
        if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(
            helperText,
            style: TextStyle(color: helperColor, fontSize: 11.5),
          ),
        ],
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SegmentedButton<_MbidKind>(
              key: const Key('mb-mbid-kind-selector'),
              segments: [
                for (final k in _MbidKind.values)
                  ButtonSegment<_MbidKind>(value: k, label: Text(k.label)),
              ],
              selected: {_mbidKind},
              onSelectionChanged: (sel) {
                if (sel.isNotEmpty) {
                  setState(() => _mbidKind = sel.first);
                }
              },
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('mb-mbid-preview'),
                  onPressed: (!hasValidMbid || _searching || _isAttaching)
                      ? null
                      : () => unawaited(_runMbidPreview()),
                  icon: _searching
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.search, size: 14),
                  label: const Text('Preview'),
                ),
                FilledButton.icon(
                  key: const Key('mb-mbid-attach'),
                  onPressed: (!hasValidMbid || _searching || _isAttaching)
                      ? null
                      : () => unawaited(_lookupAndAttachMbid()),
                  icon: _attachingDirectMbid
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(LucideIcons.check, size: 15),
                  label: const Text('Lookup & Attach'),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final itemLabel = widget.item.label.trim().isNotEmpty
        ? widget.item.label.trim()
        : (widget.item.files.isNotEmpty
              ? widget.item.files.first.split('/').last
              : widget.item.id);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680, maxHeight: 720),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.search, size: 18, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Search MusicBrainz / MBID',
                          style: TextStyle(
                            color: c.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '$itemLabel · ${widget.item.files.length} ${widget.item.files.length == 1 ? 'file' : 'files'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _isAttaching
                        ? null
                        : () => Navigator.of(context).pop(),
                    icon: Icon(LucideIcons.x, size: 16, color: c.dim),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              SegmentedButton<_ManualLookupMode>(
                key: const Key('mb-lookup-mode-selector'),
                segments: const [
                  ButtonSegment<_ManualLookupMode>(
                    value: _ManualLookupMode.search,
                    icon: Icon(LucideIcons.search, size: 14),
                    label: Text('Search MusicBrainz'),
                  ),
                  ButtonSegment<_ManualLookupMode>(
                    value: _ManualLookupMode.mbid,
                    icon: Icon(LucideIcons.link, size: 14),
                    label: Text('MusicBrainz ID / URL'),
                  ),
                ],
                selected: {_mode},
                onSelectionChanged: (sel) {
                  if (sel.isNotEmpty) {
                    setState(() {
                      _mode = sel.first;
                      _error = null;
                    });
                  }
                },
              ),
              const SizedBox(height: 12),
              if (_mode == _ManualLookupMode.search)
                _buildSearchForm(context)
              else
                _buildMbidForm(context),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.err.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.err.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: c.err, fontSize: 12),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Flexible(
                child: _searching
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    : _results.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          _hasSearched
                              ? 'No MusicBrainz matches found. Try adjusting your search terms or pasting an MBID / URL.'
                              : _mode == _ManualLookupMode.search
                              ? 'Adjust Artist, Album, Title, or Freeform Query and press Enter or click Search.'
                              : 'Paste a MusicBrainz release or recording URL / UUID, then click Preview or Lookup & Attach.',
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Results (${_results.length})',
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Flexible(
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: _results.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, idx) =>
                                  _buildResultCard(context, _results[idx], idx),
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (widget.onAddToMusicBrainz != null)
                        OutlinedButton.icon(
                          key: const Key('mb-dialog-add-release'),
                          onPressed: _isAttaching
                              ? null
                              : () => unawaited(
                                    widget.onAddToMusicBrainz!(
                                      overrideAlbum:
                                          _albumCtrl.text.trim().isNotEmpty
                                          ? _albumCtrl.text.trim()
                                          : null,
                                      overrideArtist:
                                          _artistCtrl.text.trim().isNotEmpty
                                          ? _artistCtrl.text.trim()
                                          : null,
                                    ),
                                  ),
                          icon: const Icon(LucideIcons.filePlus2, size: 14),
                          label: const Text('Add to MusicBrainz…'),
                        ),
                      if (widget.onOpenInBrowser != null)
                        OutlinedButton.icon(
                          key: const Key('mb-dialog-open-browser'),
                          onPressed: _isAttaching
                              ? null
                              : () => unawaited(
                                    widget.onOpenInBrowser!(
                                      artist: _artistCtrl.text.trim(),
                                      album: _albumCtrl.text.trim(),
                                      title: _titleCtrl.text.trim(),
                                      query: _queryCtrl.text.trim(),
                                    ),
                                  ),
                          icon: const Icon(LucideIcons.globe, size: 14),
                          label: Text(
                            widget.activeTaggerPort != null
                                ? 'Open in Browser (Tagger :${widget.activeTaggerPort})'
                                : 'Open in Browser',
                          ),
                        ),
                    ],
                  ),
                  TextButton(
                    onPressed: _isAttaching
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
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

// =============================================================================
// Inline Manual Tag Override Dialog
// =============================================================================

class _ManualTagEditDialog extends ConsumerStatefulWidget {
  const _ManualTagEditDialog({
    required this.item,
    this.activeCandidate,
  });

  final TaggerQueueItem item;
  final TaggerCandidate? activeCandidate;

  @override
  ConsumerState<_ManualTagEditDialog> createState() =>
      _ManualTagEditDialogState();
}

class _ManualTagEditDialogState extends ConsumerState<_ManualTagEditDialog> {
  late List<TaggerTrackTags> _tracks;
  int _selectedTrackIndex = 0;

  final _titleCtrl = TextEditingController();
  final _artistCtrl = TextEditingController();
  final _albumCtrl = TextEditingController();
  final _albumArtistCtrl = TextEditingController();
  final _yearCtrl = TextEditingController();
  final _trackCtrl = TextEditingController();
  final _trackTotalCtrl = TextEditingController();
  final _discCtrl = TextEditingController();
  final _discTotalCtrl = TextEditingController();
  final _genreCtrl = TextEditingController();
  final _mbRecordingCtrl = TextEditingController();
  final _mbReleaseCtrl = TextEditingController();

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tracks = _buildInitialTracks();
    _loadControllersFromTrack(_tracks[0]);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _artistCtrl.dispose();
    _albumCtrl.dispose();
    _albumArtistCtrl.dispose();
    _yearCtrl.dispose();
    _trackCtrl.dispose();
    _trackTotalCtrl.dispose();
    _discCtrl.dispose();
    _discTotalCtrl.dispose();
    _genreCtrl.dispose();
    _mbRecordingCtrl.dispose();
    _mbReleaseCtrl.dispose();
    super.dispose();
  }

  List<TaggerTrackTags> _buildInitialTracks() {
    final cand = widget.activeCandidate;
    if (cand != null && cand.tracks.isNotEmpty) {
      return [
        for (final m in cand.tracks)
          m.after.copyWith(
            path: m.after.path.isNotEmpty
                ? m.after.path
                : (m.sourcePath.isNotEmpty ? m.sourcePath : m.before.path),
            filename: m.after.filename.isNotEmpty
                ? m.after.filename
                : (m.before.filename.isNotEmpty
                      ? m.before.filename
                      : m.sourcePath.split('/').last),
            duration: m.after.duration > 0
                ? m.after.duration
                : m.before.duration,
            format: m.after.format.isNotEmpty ? m.after.format : m.before.format,
          ),
      ];
    }

    if (widget.item.currentTags.isNotEmpty) {
      return [
        for (var i = 0; i < widget.item.currentTags.length; i++)
          widget.item.currentTags[i].copyWith(
            path: widget.item.currentTags[i].path.isNotEmpty
                ? widget.item.currentTags[i].path
                : (i < widget.item.files.length ? widget.item.files[i] : ''),
            filename: widget.item.currentTags[i].filename.isNotEmpty
                ? widget.item.currentTags[i].filename
                : (i < widget.item.files.length
                      ? widget.item.files[i].split('/').last
                      : ''),
          ),
      ];
    }

    if (widget.item.files.isNotEmpty) {
      return [
        for (var i = 0; i < widget.item.files.length; i++)
          TaggerTrackTags(
            path: widget.item.files[i],
            filename: widget.item.files[i].split('/').last,
            title: _stripFilenameNoise(widget.item.files[i]),
            track: i + 1,
            trackTotal: widget.item.files.length,
          ),
      ];
    }

    return [const TaggerTrackTags()];
  }

  void _loadControllersFromTrack(TaggerTrackTags t) {
    _titleCtrl.text = t.title;
    _artistCtrl.text = t.artist;
    _albumCtrl.text = t.album;
    _albumArtistCtrl.text = t.albumArtist;
    _yearCtrl.text = t.year > 0 ? '${t.year}' : '';
    _trackCtrl.text = t.track > 0 ? '${t.track}' : '';
    _trackTotalCtrl.text = t.trackTotal > 0 ? '${t.trackTotal}' : '';
    _discCtrl.text = t.disc > 0 ? '${t.disc}' : '';
    _discTotalCtrl.text = t.discTotal > 0 ? '${t.discTotal}' : '';
    _genreCtrl.text = t.genre;
    _mbRecordingCtrl.text = t.mbRecordingId;
    _mbReleaseCtrl.text = t.mbReleaseId;
  }

  int _parseIntField(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 0;
    return int.tryParse(trimmed) ?? 0;
  }

  void _saveActiveTrackFromControllers() {
    final base = _tracks[_selectedTrackIndex];
    _tracks[_selectedTrackIndex] = base.copyWith(
      title: _titleCtrl.text.trim(),
      artist: _artistCtrl.text.trim(),
      album: _albumCtrl.text.trim(),
      albumArtist: _albumArtistCtrl.text.trim(),
      year: _parseIntField(_yearCtrl.text),
      track: _parseIntField(_trackCtrl.text),
      trackTotal: _parseIntField(_trackTotalCtrl.text),
      disc: _parseIntField(_discCtrl.text),
      discTotal: _parseIntField(_discTotalCtrl.text),
      genre: _genreCtrl.text.trim(),
      mbRecordingId: _mbRecordingCtrl.text.trim(),
      mbReleaseId: _mbReleaseCtrl.text.trim(),
    );
  }

  void _switchTrack(int newIndex) {
    if (newIndex == _selectedTrackIndex ||
        newIndex < 0 ||
        newIndex >= _tracks.length) {
      return;
    }
    _saveActiveTrackFromControllers();
    setState(() {
      _selectedTrackIndex = newIndex;
      _loadControllersFromTrack(_tracks[newIndex]);
    });
  }

  void _copyAlbumFieldsToAllTracks() {
    _saveActiveTrackFromControllers();
    final src = _tracks[_selectedTrackIndex];
    setState(() {
      _tracks = [
        for (final t in _tracks)
          t.copyWith(
            artist: src.artist,
            album: src.album,
            albumArtist: src.albumArtist,
            year: src.year,
            genre: src.genre,
            trackTotal: src.trackTotal,
            disc: src.disc,
            discTotal: src.discTotal,
            mbReleaseId: src.mbReleaseId,
          ),
      ];
    });
  }

  Future<void> _applyOverrides() async {
    if (_saving) return;
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    _saveActiveTrackFromControllers();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await client.applyTagger(
        queueId: widget.item.id,
        candidateId: widget.activeCandidate?.id,
        overrides: _tracks,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '$e';
      });
    }
  }

  String _trackDropdownLabel(int index) {
    final t = _tracks[index];
    final numLabel = t.track > 0
        ? t.track.toString().padLeft(2, '0')
        : (index + 1).toString().padLeft(2, '0');
    final name = t.title.isNotEmpty
        ? t.title
        : (t.filename.isNotEmpty
              ? t.filename
              : (t.path.isNotEmpty
                    ? t.path.split('/').last
                    : 'Track ${index + 1}'));
    return '$numLabel · $name';
  }

  Widget _numField({
    required Key key,
    required TextEditingController controller,
    required String label,
  }) {
    return TextField(
      key: key,
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(isDense: true, labelText: label),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final activeTrack = _tracks[_selectedTrackIndex];
    final fileCaption = activeTrack.filename.isNotEmpty
        ? activeTrack.filename
        : activeTrack.path.split('/').last;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 740),
        child: Padding(
          padding: const EdgeInsets.all(AppTokens.spaceLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.pencil, size: 17, color: c.accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Tags Manually',
                          style: TextStyle(
                            color: c.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (fileCaption.isNotEmpty)
                          Text(
                            fileCaption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.dim,
                              fontSize: 11.5,
                              fontFamily: 'monospace',
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: Icon(LucideIcons.x, size: 16, color: c.dim),
                  ),
                ],
              ),
              if (_tracks.length > 1) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        key: const Key('manual-tag-track-selector'),
                        initialValue: _selectedTrackIndex,
                        isExpanded: true,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText:
                              'Track (${_selectedTrackIndex + 1} of ${_tracks.length})',
                        ),
                        items: [
                          for (var i = 0; i < _tracks.length; i++)
                            DropdownMenuItem<int>(
                              value: i,
                              child: Text(
                                _trackDropdownLabel(i),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _saving
                            ? null
                            : (v) {
                                if (v != null) _switchTrack(v);
                              },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message:
                          'Copy Artist, Album, Album Artist, Year, Genre, Disc & Release ID to all tracks',
                      child: OutlinedButton(
                        key: const Key('manual-tag-copy-album'),
                        onPressed: _saving ? null : _copyAlbumFieldsToAllTracks,
                        child: const Text('Copy album to all'),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('manual-tag-title'),
                        controller: _titleCtrl,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Title',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-artist'),
                              controller: _artistCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'Artist',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-album-artist'),
                              controller: _albumArtistCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'Album Artist',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('manual-tag-album'),
                        controller: _albumCtrl,
                        decoration: const InputDecoration(
                          isDense: true,
                          labelText: 'Album',
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          SizedBox(
                            width: 110,
                            child: _numField(
                              key: const Key('manual-tag-year'),
                              controller: _yearCtrl,
                              label: 'Year',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-genre'),
                              controller: _genreCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'Genre',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _numField(
                              key: const Key('manual-tag-track'),
                              controller: _trackCtrl,
                              label: 'Track',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _numField(
                              key: const Key('manual-tag-track-total'),
                              controller: _trackTotalCtrl,
                              label: 'Track Total',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _numField(
                              key: const Key('manual-tag-disc'),
                              controller: _discCtrl,
                              label: 'Disc',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _numField(
                              key: const Key('manual-tag-disc-total'),
                              controller: _discTotalCtrl,
                              label: 'Disc Total',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-mb-recording-id'),
                              controller: _mbRecordingCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'MB Recording ID',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-mb-release-id'),
                              controller: _mbReleaseCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                labelText: 'MB Release ID',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: c.err.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(AppTokens.radiusSm),
                    border: Border.all(color: c.err.withValues(alpha: 0.35)),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(color: c.err, fontSize: 12),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => Navigator.of(context).pop(false),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.icon(
                    key: const Key('manual-tag-apply'),
                    onPressed: _saving
                        ? null
                        : () => unawaited(_applyOverrides()),
                    icon: _saving
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(LucideIcons.check, size: 15),
                    label: const Text('Apply Tags'),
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
