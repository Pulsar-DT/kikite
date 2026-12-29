import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:kikite/l10n/l10n.dart';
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
import '../../../shared/widgets/star_rating.dart';
import '../../library/tag_editor_dialog.dart';
import '../../upload/upload_sheet.dart';
import '../settings_widgets.dart';
import 'explicit_tagger_section.dart';

enum _LibraryTagFilter {
  songs,
  albums,
  artists;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    _LibraryTagFilter.songs => l10n.librarySongs,
    _LibraryTagFilter.albums => l10n.libraryAlbums,
    _LibraryTagFilter.artists => l10n.libraryArtists,
  };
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
  bool _bulkApplying = false;
  int _bulkAppliedCount = 0;
  int _bulkTotalCount = 0;
  Timer? _identifyingPollTimer;
  bool _silentPollInFlight = false;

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
    _identifyingPollTimer?.cancel();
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
    final l10n = context.l10n;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(l10n.setATagOAuthCredentialsSaved),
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
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(l10n.setATagMbSignedInAs(result.username)),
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
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.setATagMbLoggedOut)),
      );
    } on MusicBrainzOAuthException catch (e) {
      if (!mounted) return;
      final forceClear = await showDialog<bool>(
        context: context,
        builder: (ctx) {
          final l10n = ctx.l10n;
          return AlertDialog(
            title: Text(l10n.setATagMbLogoutErrorTitle),
            content: Text(l10n.setATagMbLogoutErrorBody(e.message)),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(l10n.commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(l10n.setATagRemoveLocally),
              ),
            ],
          );
        },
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
      _syncIdentifyingPoll();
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

  void _syncIdentifyingPoll() {
    final hasIdentifying = _queue.any((q) => q.status == 'identifying');
    if (hasIdentifying && _identifyingPollTimer == null) {
      _identifyingPollTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) => unawaited(_silentRefreshQueue()),
      );
    } else if (!hasIdentifying && _identifyingPollTimer != null) {
      _identifyingPollTimer?.cancel();
      _identifyingPollTimer = null;
    }
  }

  Future<void> _silentRefreshQueue() async {
    if (_silentPollInFlight || !mounted) return;
    final srv = ref.read(activeServerProvider);
    final client = ref.read(subsonicClientProvider);
    if (srv == null || !srv.isOnzoku || client == null) {
      _identifyingPollTimer?.cancel();
      _identifyingPollTimer = null;
      return;
    }
    _silentPollInFlight = true;
    try {
      final results = await Future.wait<Object>([
        client.getTaggerStatus(),
        client.getTaggerQueue(),
      ]);
      if (!mounted) return;
      setState(() {
        _status = results[0] as TaggerStatus;
        _queue = results[1] as List<TaggerQueueItem>;
      });
      _syncIdentifyingPoll();
    } catch (_) {
      // Silent background poll; errors surface on explicit refresh.
    } finally {
      _silentPollInFlight = false;
    }
  }

  TaggerCandidate? _activeCandidateFor(TaggerQueueItem item) {
    final selectedId =
        _selectedCandidates[item.id] ?? item.bestCandidate?.id ?? '';
    for (final cand in item.candidates) {
      if (cand.id == selectedId) return cand;
    }
    return item.bestCandidate;
  }

  List<TaggerQueueItem> _strongPendingReviewItems() => _queue
      .where((q) {
        if (q.status != 'pending_review') return false;
        final cand = _activeCandidateFor(q);
        return cand != null && cand.confidencePercent >= 85;
      })
      .toList(growable: false);

  Future<void> _applyAllStrongMatches() async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || _bulkApplying) return;
    final strongItems = _strongPendingReviewItems();
    if (strongItems.isEmpty) return;

    setState(() {
      _bulkApplying = true;
      _bulkAppliedCount = 0;
      _bulkTotalCount = strongItems.length;
      _actionError = null;
    });

    String? firstError;
    var applied = 0;
    try {
      for (final item in strongItems) {
        if (!mounted) return;
        final cand = _activeCandidateFor(item);
        if (cand == null) continue;
        setState(() => _busyQueueItems.add(item.id));
        try {
          await client.applyTagger(queueId: item.id, candidateId: cand.id);
          applied++;
          if (mounted) {
            setState(() => _bulkAppliedCount = applied);
          }
        } on SubsonicException catch (e) {
          firstError ??= e.message;
        } catch (e) {
          firstError ??= '$e';
        } finally {
          if (mounted) {
            setState(() => _busyQueueItems.remove(item.id));
          }
        }
      }
      if (!mounted) return;
      if (applied > 0) {
        invalidateTagCaches(ref);
      }
      if (firstError != null) {
        setState(() => _actionError = firstError);
      } else if (applied > 0) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text(context.l10n.setATagAppliedSuccess)),
        );
      }
      await _loadTagger();
    } finally {
      if (mounted) {
        setState(() {
          _bulkApplying = false;
          _bulkAppliedCount = 0;
          _bulkTotalCount = 0;
        });
      }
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
      final l10n = context.l10n;
      invalidateTagCaches(ref);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.setATagAppliedSuccess)),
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
        final l10n = context.l10n;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(
            content: Text(l10n.setATagRemovedFinishedItems(removed)),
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

    final l10n = context.l10n;
    final parsedPort = int.tryParse(_mbPortCtrl.text.trim());
    if (parsedPort == null || parsedPort < 1024 || parsedPort > 65535) {
      setState(() {
        _mbListenerError = l10n.setATagInvalidPort;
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
            ? l10n.setATagPortInUse(
                parsedPort,
                parsedPort < 65535 ? parsedPort + 1 : 8001,
              )
            : l10n.setATagListenerStartError(parsedPort, '$e');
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

    final l10n = context.l10n;
    final chosen = candidate ?? updatedItem.bestCandidate;
    final label = _candidateDisplayTitle(chosen, l10n);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Text(
          label.isNotEmpty
              ? l10n.setATagAttachedReviewLabel(sourceLabel, label)
              : l10n.setATagAttachedReviewCandidate(sourceLabel),
        ),
      ),
    );
  }

  Future<void> _handleMusicBrainzTaggerEvent(
    MusicBrainzTaggerEvent event,
  ) async {
    if (!mounted) return;
    final l10n = context.l10n;
    unawaited(DesktopWindow.raise());

    final target = _effectiveTargetQueueItem();
    final client = ref.read(subsonicClientProvider);
    if (client == null) return;

    if (target == null) {
      setState(() {
        _mbLastReceivedSummary = l10n.setATagMbReceivedNoTargetSummary(
          event.kindLabel,
          event.id,
        );
      });
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            l10n.setATagMbReceivedNoTargetSnack(event.kindLabel, event.id),
          ),
        ),
      );
      return;
    }

    if (_busyQueueItems.contains(target.id)) return;
    setState(() {
      _busyQueueItems.add(target.id);
      _actionError = null;
      _mbLastReceivedSummary = l10n.setATagMbLoadingIntoTarget(
        event.kindLabel,
        event.id,
        _queueItemTitle(target),
      );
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
      final chosenLabel = _candidateDisplayTitle(chosen, l10n);
      setState(() {
        _mbLastReceivedSummary = chosenLabel.isNotEmpty
            ? l10n.setATagMbAttachedQuotedToTarget(
                chosenLabel,
                _queueItemTitle(target),
              )
            : l10n.setATagMbAttachedIdToTarget(
                event.id,
                _queueItemTitle(target),
              );
      });
      _applyAttachedQueueResult(
        attached.item,
        attached.candidate,
        sourceLabel: l10n.setATagSourceReceivedFromMb,
      );
    } on SubsonicException catch (e) {
      if (!mounted) return;
      setState(() {
        _actionError = e.message;
        _mbLastReceivedSummary = l10n.setATagMbFailedLoad(event.id, e.message);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _actionError = '$e';
        _mbLastReceivedSummary = l10n.setATagMbFailedLoad(event.id, '$e');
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
    final l10n = context.l10n;
    final editorLabel = standaloneRecording
        ? l10n.setATagMbRecordingEditor
        : l10n.setATagMbReleaseEditor;
    if (opened) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _mbListenerActive
                ? l10n.setATagOpenedEditorWithListener(
                    editorLabel,
                    _queueItemTitle(item),
                  )
                : l10n.setATagOpenedEditor(editorLabel, _queueItemTitle(item)),
          ),
        ),
      );
    } else {
      setState(
        () => _actionError = l10n.setATagCouldNotOpenEditor(editorLabel),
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
      final l10n = context.l10n;
      setState(
        () => _actionError = l10n.setATagCouldNotOpenMbSearch,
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
    final l10n = context.l10n;

    _applyAttachedQueueResult(
      result.item,
      result.candidate,
      sourceLabel: l10n.setATagSourceAttached,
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
    final l10n = context.l10n;
    invalidateTagCaches(ref);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(l10n.setATagAppliedSuccess)),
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
      final l10n = context.l10n;
      _selectedCandidates.remove(item.id);
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            splitSingles
                ? l10n.setATagSplitAndReidentified(
                    updated.isNotEmpty ? updated.length : item.files.length,
                  )
                : l10n.setATagReidentified(_queueItemTitle(item)),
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
      final l10n = context.l10n;
      final count = res.count > 0 ? res.count : 1;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(l10n.setATagQueuedForBeets(count, label)),
        ),
      );
      await _loadTagger();
    } on SubsonicException catch (e) {
      if (!mounted) return;
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.setATagAutoTagFailed(e.message))),
      );
    } catch (e) {
      if (!mounted) return;
      final l10n = context.l10n;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(l10n.setATagAutoTagFailed('$e'))),
      );
    } finally {
      if (mounted) setState(() => _enqueuingKeys.remove(key));
    }
  }

  (String, Color) _beetsStatusBadge(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    if (_loadingTagger && _status == null) {
      return (l10n.setATagStatusChecking, c.dim);
    }
    final status = _status;
    if (status == null) {
      return (l10n.setAStatusNotInstalled, c.dim);
    }
    if (status.installing) {
      return (l10n.setAStatusInstalling, c.warn);
    }
    if (!status.installed) {
      return (l10n.setAStatusNotInstalled, c.dim);
    }
    if (!status.config.enabled) {
      return (l10n.setAStatusDisabled, c.warn);
    }
    return (l10n.setAStatusReady, c.ok);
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

  String _queueItemSubtitle(TaggerQueueItem item, AppLocalizations l10n) {
    final parts = <String>[
      l10n.setATagFileCount(item.files.length),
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

  String _queueStatusLabel(String status, AppLocalizations l10n) =>
      switch (status) {
        'pending_review' => l10n.setATagQueueStatusPendingReview,
        'needs_review' => l10n.setATagQueueStatusNeedsReview,
        'applied' => l10n.setATagQueueStatusApplied,
        'skipped' => l10n.setATagQueueStatusSkipped,
        'error' => l10n.setATagQueueStatusError,
        'pending' => l10n.setATagQueueStatusPending,
        'identifying' => l10n.setATagQueueStatusIdentifying,
        _ => status.replaceAll('_', ' ').toUpperCase(),
      };

  Widget _buildQueueItemCard(BuildContext context, TaggerQueueItem item) {
    final c = context.colors;
    final l10n = context.l10n;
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
                          label: item.isLibraryItem
                              ? l10n.libraryTitle
                              : l10n.playlistImport,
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
                                  ? l10n.setATagTaggerTarget
                                  : l10n.setATagSetAsTarget,
                              color: isBrowserTaggerTarget ? c.accent : c.dim,
                              showDot: isBrowserTaggerTarget,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _queueItemSubtitle(item, l10n),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.dim, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (item.status == 'identifying') ...[
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 6),
                  ],
                  _buildPill(
                    label: _queueStatusLabel(item.status, l10n),
                    color: statusColor,
                  ),
                ],
              ),
            ],
          ),
          if (item.status == 'identifying') ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(2),
              child: const LinearProgressIndicator(minHeight: 2),
            ),
          ],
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
                l10n.setATagNoAutoMatchesHint,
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
                message: l10n.setATagRemoveFromQueueTooltip,
                child: TextButton.icon(
                  key: Key('tagger-remove-${item.id}'),
                  onPressed: busy ? null : () => unawaited(_deleteQueueItem(item)),
                  icon: Icon(LucideIcons.trash2, size: 14, color: c.err),
                  label: Text(l10n.commonRemove, style: TextStyle(color: c.err)),
                ),
              ),
              if (_canManualReview(item.status))
                OutlinedButton.icon(
                  key: Key('tagger-search-mbid-${item.id}'),
                  onPressed: busy
                      ? null
                      : () => unawaited(_openManualSearchDialog(item)),
                  icon: const Icon(LucideIcons.search, size: 14),
                  label: Text(l10n.setATagSearchMbidButton),
                ),
              if (_canManualReview(item.status))
                Tooltip(
                  message: l10n.setATagAddToMbTooltip,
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
                    label: Text(l10n.setATagAddToMbButton),
                  ),
                ),
              if (_canManualReview(item.status) && _isSingleTrackItem(item))
                Tooltip(
                  message: l10n.setATagAddRecordingTooltip,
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
                    label: Text(l10n.setATagAddRecordingButton),
                  ),
                ),
              if (_mbListenerActive && _canManualReview(item.status))
                Tooltip(
                  message: l10n.setATagBrowseMbTooltip,
                  child: OutlinedButton.icon(
                    key: Key('tagger-browse-mb-${item.id}'),
                    onPressed: busy
                        ? null
                        : () => unawaited(
                              _openMusicBrainzSearchInBrowser(item: item),
                            ),
                    icon: const Icon(LucideIcons.globe, size: 14),
                    label: Text(l10n.setATagBrowseMbButton),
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
                  label: Text(l10n.setATagEditTagsButton),
                ),
              if (item.status != 'applied')
                OutlinedButton.icon(
                  key: Key('tagger-reidentify-${item.id}'),
                  onPressed: busy
                      ? null
                      : () => unawaited(_reidentifyQueueItem(item)),
                  icon: const Icon(LucideIcons.refreshCw, size: 14),
                  label: Text(l10n.setATagReidentifyButton),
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
                  label: Text(l10n.setATagSplitToSinglesButton),
                ),
              if (item.status == 'pending_review')
                OutlinedButton.icon(
                  key: Key('tagger-skip-${item.id}'),
                  onPressed: busy ? null : () => unawaited(_skipQueueItem(item)),
                  icon: const Icon(LucideIcons.skipForward, size: 14),
                  label: Text(l10n.setATagSkipButton),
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
                  label: Text(l10n.commonApply),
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
    final l10n = context.l10n;
    final candidates = item.candidates;

    Widget buildRow(int index) {
      final cand = candidates[index];
      final isSelected = activeCandidate?.id == cand.id;
      final confidencePct = cand.confidencePercent;
      final confidenceColor = _confidenceColor(c, confidencePct);
      final titleText = _candidateDisplayTitle(
        cand,
        l10n,
        fallbackIndex: index,
      );
      final headline = [
        titleText,
        if (cand.artist.isNotEmpty) cand.artist,
        if (cand.year > 0) '${cand.year}',
      ].join(' · ');
      final metaDetails = _candidateMetaDetails(cand, l10n);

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
                ? l10n.setATagMatchCandidate
                : l10n.setATagMatchCandidatesCount(candidates.length),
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
  _computeTrackTagDiffs(TaggerTrackMatch match, AppLocalizations l10n) {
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
      (l10n.librarySortTitle, b.title.trim(), a.title.trim()),
      (l10n.librarySortArtist, b.artist.trim(), a.artist.trim()),
      (l10n.librarySortAlbum, b.album.trim(), a.album.trim()),
      (l10n.setATagFieldAlbumArtist, b.albumArtist.trim(), a.albumArtist.trim()),
      (l10n.librarySortYear, fmtYear(b.year), fmtYear(a.year)),
      (l10n.tagEditorTrack, fmtNumPair(b.track, b.trackTotal), fmtNumPair(a.track, a.trackTotal)),
      (l10n.tagEditorDisc, fmtNumPair(b.disc, b.discTotal), fmtNumPair(a.disc, a.discTotal)),
      (l10n.tagEditorGenre, b.genre.trim(), a.genre.trim()),
      (
        l10n.setATagFieldMbTrackId,
        shortId(b.mbRecordingId.trim()),
        shortId(a.mbRecordingId.trim()),
      ),
      (
        l10n.setATagFieldMbReleaseId,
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
    final l10n = context.l10n;
    final tracks = candidate.tracks;
    final trackDiffs = [
      for (final t in tracks) _computeTrackTagDiffs(t, l10n),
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
      if (candidate.trackCount > 0) l10n.trackCountLabel(candidate.trackCount),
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
                          label: l10n.setATagMatchPercent(confidencePct),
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
                      ? l10n.setATagChangesSummary(
                          totalChangedFields,
                          tracksWithChanges,
                          tracks.length,
                        )
                      : l10n.setATagNoTagChanges,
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
                              ? l10n.setATagHideTrackChanges(tracks.length)
                              : l10n.setATagShowTrackChanges(tracks.length),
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
                        showAllFields
                            ? l10n.setATagChangesOnly
                            : l10n.setATagShowAllTags,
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
    final l10n = context.l10n;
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
                  ? l10n.setATagTrackUnchangedPct(trackMatchPct)
                  : l10n.setATagTrackChangedTagsPct(
                      changedDiffs.length,
                      trackMatchPct,
                    ),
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
                                      ? l10n.setATagDiffEmpty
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
                                  text: d.after.isEmpty
                                      ? l10n.setATagDiffClear
                                      : d.after,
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
            l10n.setATagAllTagsMatch,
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
    bool isExplicit = false,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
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
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: c.text,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (isExplicit) ...[
                      const SizedBox(width: 6),
                      const ExplicitBadge(compact: true),
                    ],
                  ],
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
                label: Text(l10n.actionEditTags),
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
                label: Text(l10n.setATagAutoTagButton),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSearchResults(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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
          l10n.setATagSearchEmptyHint,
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
              isExplicit: track.isExplicit,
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
            if (album.songCount > 0) l10n.trackCountLabel(album.songCount),
          ].join(' · ');
          rows.add(
            _buildLibraryResultRow(
              context: context,
              icon: LucideIcons.disc3,
              title: album.name,
              subtitle: subtitle,
              enqueueKey: 'album:${album.id}',
              isExplicit: album.isExplicit,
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
          final subtitle = l10n.albumCountLabel(artist.albumCount);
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
          l10n.setATagNoMatchingFilterFound(
            _filter.localizedLabel(l10n).toLowerCase(),
            _searchQuery.trim(),
          ),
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
    final l10n = context.l10n;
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
          subheading: l10n.setATagImportHeading,
          topPadding: 12,
          children: [
            if (uploadSupported)
              SettingsActionRow(
                icon: LucideIcons.upload,
                title: l10n.settingsUploadMusic,
                subtitle: l10n.setATagUploadSubtitle,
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
                              l10n.setATagBeetsQueueTitle,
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
                              l10n.setATagItemCount(_queue.length),
                              style: TextStyle(color: c.dim, fontSize: 12.5),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Builder(
                        builder: (context) {
                          final strongCount =
                              _strongPendingReviewItems().length;
                          if (strongCount == 0 && !_bulkApplying) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: FilledButton.tonalIcon(
                              key: const Key(
                                'tagging-queue-apply-all-strong-button',
                              ),
                              onPressed: _bulkApplying || _loadingTagger
                                  ? null
                                  : () => unawaited(_applyAllStrongMatches()),
                              style: FilledButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: _bulkApplying
                                  ? const SizedBox(
                                      width: 13,
                                      height: 13,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(LucideIcons.checkCheck, size: 14),
                              label: Text(
                                _bulkApplying
                                    ? 'Applying $_bulkAppliedCount/$_bulkTotalCount…'
                                    : 'Apply All Strong ($strongCount)',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                          );
                        },
                      ),
                      if (_queue.any((q) => _isFinishedStatus(q.status))) ...[
                        Tooltip(
                          message: l10n.setATagClearFinishedTooltip,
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
                              l10n.setATagClearFinishedButton,
                              style: TextStyle(color: c.dim, fontSize: 12),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      IconButton(
                        key: const Key('tagging-queue-refresh-button'),
                        tooltip: l10n.setATagRefreshQueueTooltip,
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
                            l10n.setATagBeetsNotInstalledHint,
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
                              label: Text(l10n.setATagOpenServerAdmin),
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
                        l10n.setATagQueueEmpty,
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
          subheading: l10n.setATagExistingLibraryHeading,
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
                      hintText: l10n.setATagLibrarySearchHint,
                      prefixIcon: Icon(
                        LucideIcons.search,
                        size: 16,
                        color: c.dim,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: l10n.setAClearSearch,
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
                          label: Text(_filterLabel(f, l10n)),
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
        if (srv?.canOpenAdmin == true) const ExplicitTaggerSection(),
        if (srv?.canOpenAdmin == true)
          SettingsEditorialList(
            subheading: l10n.setATagServerTaggerHeading,
            topPadding: 24,
            children: [
              SettingsActionRow(
                icon: LucideIcons.shield,
                iconColor: c.accent,
                title: l10n.setATagBeetsSetupTitle,
                subtitle: l10n.setATagBeetsSetupSubtitle,
                onTap: () => context.push('/admin'),
              ),
            ],
          ),
      ],
    );
  }

  String _filterLabel(_LibraryTagFilter f, AppLocalizations l10n) {
    final res = _searchResult;
    final label = f.localizedLabel(l10n);
    if (res == null) return label;
    final count = switch (f) {
      _LibraryTagFilter.songs => res.songs.length,
      _LibraryTagFilter.albums => res.albums.length,
      _LibraryTagFilter.artists => res.artists.length,
    };
    return '$label ($count)';
  }

  Widget _buildMusicBrainzBrowserIntegrationBar(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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
                      l10n.setATagMbBrowserIntegrationTitle,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    _buildPill(
                      key: const Key('tagger-mb-listener-status'),
                      label: _mbListenerStarting
                          ? l10n.setATagStarting
                          : (_mbListenerActive
                                ? l10n.setATagListeningPort(_mbListenerPort)
                                : l10n.ambienceOff),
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
                  decoration: InputDecoration(
                    isDense: true,
                    labelText: l10n.setATagPortLabel,
                    contentPadding: const EdgeInsets.symmetric(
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
                ? l10n.setATagMbListenerActiveDesc(_mbListenerPort)
                : l10n.setATagMbListenerInactiveDesc,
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
                      ? l10n.setATagMbTargetLabel(_queueItemTitle(target))
                      : l10n.setATagMbNoTarget,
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
                  label: Text(l10n.setATagOpenMusicBrainz),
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
    final l10n = context.l10n;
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
                      l10n.setATagMbAccountTitle,
                      style: TextStyle(
                        color: c.text,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    _buildPill(
                      key: const Key('tagger-mb-account-status'),
                      label: st.isLoggedIn
                          ? l10n.setATagMbLoggedInAs(st.username)
                          : (st.isLoggingIn
                                ? l10n.setATagMbWaitingForBrowser
                                : l10n.setATagMbSignedOut),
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
                  label: Text(
                    st.isLoggingOut
                        ? l10n.setATagLoggingOut
                        : l10n.setATagLogOut,
                  ),
                )
              else if (st.isLoggingIn)
                OutlinedButton.icon(
                  key: const Key('tagger-mb-oauth-cancel'),
                  onPressed: () => unawaited(_cancelMusicBrainzOAuthLogin()),
                  icon: const Icon(LucideIcons.x, size: 13),
                  label: Text(l10n.commonCancel),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Tooltip(
                      message: l10n.setATagMbOAuthConfigTooltip,
                      child: OutlinedButton.icon(
                        key: const Key('tagger-mb-oauth-config-toggle'),
                        onPressed: () => setState(
                          () => _mbOAuthConfigExpanded =
                              !_mbOAuthConfigExpanded,
                        ),
                        icon: const Icon(LucideIcons.keyRound, size: 13),
                        label: Text(l10n.setATagAppIdButton),
                      ),
                    ),
                    FilledButton.tonalIcon(
                      key: const Key('tagger-mb-oauth-login'),
                      onPressed: () => unawaited(_startMusicBrainzOAuthLogin()),
                      icon: const Icon(LucideIcons.logIn, size: 13),
                      label: Text(l10n.setATagLogInButton),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            st.isLoggedIn
                ? l10n.setATagMbOAuthAuthorizedDesc
                : l10n.setATagMbOAuthSignedOutDesc,
            style: TextStyle(color: c.dim, fontSize: 11.5, height: 1.35),
          ),
          if (_mbOAuthConfigExpanded && !st.isLoggedIn) ...[
            const SizedBox(height: 10),
            Text(
              l10n.setATagMbOAuthRegisterHint,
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
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: l10n.setATagMbOAuthClientIdLabel,
                      contentPadding: const EdgeInsets.symmetric(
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
                    decoration: InputDecoration(
                      isDense: true,
                      labelText: l10n.setATagClientSecretLabel,
                      contentPadding: const EdgeInsets.symmetric(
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
                  label: Text(l10n.setATagSaveAppIdButton),
                ),
                OutlinedButton.icon(
                  key: const Key('tagger-mb-oauth-register-link'),
                  onPressed: () => unawaited(
                    _launchExternalUri(Uri.parse(kMetaBrainzApplicationsUrl)),
                  ),
                  icon: const Icon(LucideIcons.externalLink, size: 13),
                  label: Text(l10n.setATagRegisterOnMetaBrainz),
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
  TaggerCandidate? cand,
  AppLocalizations l10n, {
  int fallbackIndex = 0,
}) {
  if (cand == null) return '';
  if (cand.album.trim().isNotEmpty) return cand.album.trim();
  for (final t in cand.tracks) {
    if (t.after.title.trim().isNotEmpty) return t.after.title.trim();
  }
  return l10n.setATagMatchNumber(fallbackIndex + 1);
}

List<String> _candidateMetaDetails(
  TaggerCandidate cand,
  AppLocalizations l10n,
) => <String>[
  if (cand.dataSource.trim().isNotEmpty) cand.dataSource.trim(),
  if (cand.trackCount > 0) l10n.trackCountLabel(cand.trackCount),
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
  search,
  mbid;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    _ManualLookupMode.search => l10n.setATagModeSearchMb,
    _ManualLookupMode.mbid => l10n.setATagModeMbidUrl,
  };
}

enum _MbidKind {
  auto,
  release,
  recording;

  String localizedLabel(AppLocalizations l10n) => switch (this) {
    _MbidKind.auto => l10n.commonAuto,
    _MbidKind.release => l10n.setATagKindRelease,
    _MbidKind.recording => l10n.setATagKindRecording,
  };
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
    final l10n = context.l10n;
    final resolved = _resolvedMbidParams();
    if (resolved == null) {
      setState(() => _error = l10n.setATagInvalidMbidError);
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
    final l10n = context.l10n;
    final resolved = _resolvedMbidParams();
    if (resolved == null) {
      setState(() => _error = l10n.setATagInvalidMbidError);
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
    final l10n = context.l10n;
    final confidencePct = cand.confidencePercent;
    final confidenceColor = _confidenceBadgeColor(c, confidencePct);
    final titleText = _candidateDisplayTitle(cand, l10n, fallbackIndex: idx);
    final subtitleParts = <String>[
      if (cand.artist.isNotEmpty) cand.artist,
      if (cand.year > 0) '${cand.year}',
    ];
    final metaDetails = _candidateMetaDetails(cand, l10n);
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
                : Text(l10n.setATagSelectButton),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchForm(BuildContext context) {
    final l10n = context.l10n;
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
              decoration: InputDecoration(
                isDense: true,
                labelText: l10n.librarySortArtist,
                hintText: l10n.setATagArtistHint,
              ),
            );
            final albumField = TextField(
              key: const Key('mb-search-album'),
              controller: _albumCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(_runSearch()),
              decoration: InputDecoration(
                isDense: true,
                labelText: l10n.librarySortAlbum,
                hintText: l10n.setATagAlbumHint,
              ),
            );
            final titleField = TextField(
              key: const Key('mb-search-title'),
              controller: _titleCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(_runSearch()),
              decoration: InputDecoration(
                isDense: true,
                labelText: l10n.librarySortTitle,
                hintText: l10n.setATagTitleHint,
              ),
            );
            final queryField = TextField(
              key: const Key('mb-search-query'),
              controller: _queryCtrl,
              textInputAction: TextInputAction.search,
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => unawaited(_runSearch()),
              decoration: InputDecoration(
                isDense: true,
                labelText: l10n.setATagFreeformQueryLabel,
                hintText: l10n.setATagFreeformQueryHint,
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
            label: Text(l10n.commonSearch),
          ),
        ),
      ],
    );
  }

  Widget _buildMbidForm(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final raw = _mbidCtrl.text.trim();
    final parsed = _parsedMbid;
    final hasValidMbid = parsed != null;

    String? helperText;
    Color helperColor = c.dim;
    if (raw.isNotEmpty) {
      if (parsed == null) {
        helperText = l10n.setATagMbidHelperInvalid;
        helperColor = c.err;
      } else if (parsed.kind == 'release') {
        helperText = l10n.setATagMbidDetectedRelease(parsed.id);
        helperColor = c.ok;
      } else if (parsed.kind == 'recording') {
        helperText = l10n.setATagMbidDetectedRecording(parsed.id);
        helperColor = c.ok;
      } else {
        final effective = _mbidKind == _MbidKind.recording
            ? l10n.setATagKindRecording
            : l10n.setATagKindRelease;
        helperText = l10n.setATagMbidValidAs(parsed.id, effective);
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
          decoration: InputDecoration(
            isDense: true,
            labelText: l10n.setATagMbidInputLabel,
            hintText: l10n.setATagMbidInputHint,
            prefixIcon: const Icon(LucideIcons.link, size: 15),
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
                  ButtonSegment<_MbidKind>(
                    value: k,
                    label: Text(k.localizedLabel(l10n)),
                  ),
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
                  label: Text(l10n.setATagPreviewButton),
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
                  label: Text(l10n.setATagLookupAttachButton),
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
    final l10n = context.l10n;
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
                          l10n.setATagSearchDialogTitle,
                          style: TextStyle(
                            color: c.text,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '$itemLabel · ${l10n.setATagFileCount(widget.item.files.length)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.dim, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l10n.commonClose,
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
                segments: [
                  ButtonSegment<_ManualLookupMode>(
                    value: _ManualLookupMode.search,
                    icon: const Icon(LucideIcons.search, size: 14),
                    label: Text(_ManualLookupMode.search.localizedLabel(l10n)),
                  ),
                  ButtonSegment<_ManualLookupMode>(
                    value: _ManualLookupMode.mbid,
                    icon: const Icon(LucideIcons.link, size: 14),
                    label: Text(_ManualLookupMode.mbid.localizedLabel(l10n)),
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
                              ? l10n.setATagNoMbMatchesFound
                              : _mode == _ManualLookupMode.search
                              ? l10n.setATagSearchModePrompt
                              : l10n.setATagMbidModePrompt,
                          style: TextStyle(color: c.dim, fontSize: 12.5),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            l10n.setATagResultsCount(_results.length),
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
                          label: Text(l10n.setATagAddToMbButton),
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
                                ? l10n.setATagOpenInBrowserPort(
                                    widget.activeTaggerPort!,
                                  )
                                : l10n.setATagOpenInBrowser,
                          ),
                        ),
                    ],
                  ),
                  TextButton(
                    onPressed: _isAttaching
                        ? null
                        : () => Navigator.of(context).pop(),
                    child: Text(l10n.commonCancel),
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

  String _trackDropdownLabel(int index, AppLocalizations l10n) {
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
                    : l10n.setATagTrackNumber(index + 1)));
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
    final l10n = context.l10n;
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
                          l10n.setATagEditManuallyTitle,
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
                    tooltip: l10n.commonClose,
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
                          labelText: l10n.setATagTrackOfTotal(
                            _selectedTrackIndex + 1,
                            _tracks.length,
                          ),
                        ),
                        items: [
                          for (var i = 0; i < _tracks.length; i++)
                            DropdownMenuItem<int>(
                              value: i,
                              child: Text(
                                _trackDropdownLabel(i, l10n),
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
                      message: l10n.setATagCopyAlbumTooltip,
                      child: OutlinedButton(
                        key: const Key('manual-tag-copy-album'),
                        onPressed: _saving ? null : _copyAlbumFieldsToAllTracks,
                        child: Text(l10n.setATagCopyAlbumButton),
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
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: l10n.librarySortTitle,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-artist'),
                              controller: _artistCtrl,
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: l10n.librarySortArtist,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-album-artist'),
                              controller: _albumArtistCtrl,
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: l10n.setATagFieldAlbumArtist,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('manual-tag-album'),
                        controller: _albumCtrl,
                        decoration: InputDecoration(
                          isDense: true,
                          labelText: l10n.librarySortAlbum,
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
                              label: l10n.librarySortYear,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-genre'),
                              controller: _genreCtrl,
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: l10n.tagEditorGenre,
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
                              label: l10n.tagEditorTrack,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _numField(
                              key: const Key('manual-tag-track-total'),
                              controller: _trackTotalCtrl,
                              label: l10n.tagEditorTrackTotal,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _numField(
                              key: const Key('manual-tag-disc'),
                              controller: _discCtrl,
                              label: l10n.tagEditorDisc,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _numField(
                              key: const Key('manual-tag-disc-total'),
                              controller: _discTotalCtrl,
                              label: l10n.tagEditorDiscTotal,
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
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: l10n.setATagFieldMbRecordingId,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextField(
                              key: const Key('manual-tag-mb-release-id'),
                              controller: _mbReleaseCtrl,
                              decoration: InputDecoration(
                                isDense: true,
                                labelText: l10n.setATagFieldMbReleaseId,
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
                    child: Text(l10n.commonCancel),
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
                    label: Text(l10n.setATagApplyTagsButton),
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
