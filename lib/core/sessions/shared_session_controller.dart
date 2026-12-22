import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';
import '../api/subsonic_auth.dart';
import '../api/subsonic_client.dart';
import '../api/subsonic_models.dart';
import '../audio/player_service.dart';
import '../logging/app_logger.dart';
import 'guest_session_client.dart';
import 'session_sse_client_io.dart' show SessionSseHttpException;
import 'shared_session_models.dart';

/// Generates a random RFC 4122 v4 UUID suitable for a persistent device ID.
String generateSessionDeviceId([Random? rng]) {
  final r = rng ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => r.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  String hex(int b) => b.toRadixString(16).padLeft(2, '0');
  final h = bytes.map(hex).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20, 32)}';
}

/// Platform identifier sent to Onzoku (`linux`, `macos`, `windows`, `android`, `ios`, `web`).
String defaultSessionPlatform() {
  if (kIsWeb) return 'web';
  if (Platform.isLinux) return 'linux';
  if (Platform.isMacOS) return 'macos';
  if (Platform.isWindows) return 'windows';
  if (Platform.isAndroid) return 'android';
  if (Platform.isIOS) return 'ios';
  return 'unknown';
}

const MethodChannel _deviceInfoChannel = MethodChannel('kikite/device_info');

String? _cachedNativeDeviceName;

String _fallbackPlatformDeviceName({
  bool? isWebOverride,
  bool? isLinuxOverride,
  bool? isMacOsOverride,
  bool? isWindowsOverride,
  bool? isAndroidOverride,
  bool? isIosOverride,
}) {
  final anyOverride =
      isWebOverride != null ||
      isLinuxOverride != null ||
      isMacOsOverride != null ||
      isWindowsOverride != null ||
      isAndroidOverride != null ||
      isIosOverride != null;
  if (isWebOverride ?? (anyOverride ? false : kIsWeb)) return 'Web';
  if (isLinuxOverride ?? (anyOverride ? false : Platform.isLinux)) {
    return 'Linux Desktop';
  }
  if (isMacOsOverride ?? (anyOverride ? false : Platform.isMacOS)) {
    return 'macOS';
  }
  if (isWindowsOverride ?? (anyOverride ? false : Platform.isWindows)) {
    return 'Windows';
  }
  if (isAndroidOverride ?? (anyOverride ? false : Platform.isAndroid)) {
    return 'Android';
  }
  if (isIosOverride ?? (anyOverride ? false : Platform.isIOS)) return 'iOS';
  return 'Kikite';
}

/// Normalizes a raw hostname / OS device name, returning `null` for generic
/// placeholders like `localhost` or `unknown`.
String? sanitizeDeviceHostname(String? raw) {
  if (raw == null) return null;
  var name = raw.trim();
  if (name.isEmpty) return null;
  if (name.toLowerCase().endsWith('.local') && name.length > 6) {
    name = name.substring(0, name.length - 6).trim();
  }
  final lower = name.toLowerCase();
  if (lower.isEmpty ||
      lower == 'localhost' ||
      lower == 'localhost.localdomain' ||
      lower == '127.0.0.1' ||
      lower == '::1' ||
      lower == 'unknown') {
    return null;
  }
  return name;
}

/// Sensible human-readable default device name for the current platform.
///
/// Prefers the machine's hostname on desktop (and any cached native device name
/// resolved on Android/iOS), falling back to a platform label when unavailable.
String defaultSessionDeviceName({
  String? hostnameOverride,
  bool? isWebOverride,
  bool? isLinuxOverride,
  bool? isMacOsOverride,
  bool? isWindowsOverride,
  bool? isAndroidOverride,
  bool? isIosOverride,
}) {
  final anyOverride =
      isWebOverride != null ||
      isLinuxOverride != null ||
      isMacOsOverride != null ||
      isWindowsOverride != null ||
      isAndroidOverride != null ||
      isIosOverride != null;
  final isWeb = isWebOverride ?? (anyOverride ? false : kIsWeb);
  if (isWeb) return 'Web';

  if (hostnameOverride == null && _cachedNativeDeviceName != null) {
    return _cachedNativeDeviceName!;
  }

  String? rawHost = hostnameOverride;
  if (rawHost == null) {
    try {
      rawHost = Platform.localHostname;
    } catch (_) {
      rawHost = null;
    }
  }
  final sanitized = sanitizeDeviceHostname(rawHost);
  if (sanitized != null) return sanitized;

  return _fallbackPlatformDeviceName(
    isWebOverride: isWebOverride,
    isLinuxOverride: isLinuxOverride,
    isMacOsOverride: isMacOsOverride,
    isWindowsOverride: isWindowsOverride,
    isAndroidOverride: isAndroidOverride,
    isIosOverride: isIosOverride,
  );
}

/// Asynchronously resolves the OS-configured device name on Android/iOS
/// (e.g. `Settings.Global.DEVICE_NAME` / `Build.MODEL` on Android,
/// `UIDevice.current.name` on iOS) and caches it for [defaultSessionDeviceName].
Future<String> resolvePlatformDeviceName() async {
  if (kIsWeb) return 'Web';
  if (_cachedNativeDeviceName != null) return _cachedNativeDeviceName!;
  if (Platform.isAndroid || Platform.isIOS) {
    try {
      final raw = await _deviceInfoChannel.invokeMethod<String>('getDeviceName');
      final sanitized = sanitizeDeviceHostname(raw);
      if (sanitized != null) {
        _cachedNativeDeviceName = sanitized;
        return sanitized;
      }
    } catch (_) {
      // MissingPluginException in tests or older builds: fall through.
    }
  }
  return defaultSessionDeviceName();
}

/// Maps generic fallback platform device names (`'Linux Desktop'`, `'Web'`) to
/// localized labels while leaving hostnames, OS names, and custom user names
/// untouched.
String localizedSessionDeviceName(AppLocalizations l10n, String rawName) =>
    switch (rawName) {
      'Linux Desktop' => l10n.coreBSessionLinuxDesktop,
      'Web' => l10n.coreBSessionWeb,
      _ => rawName,
    };

/// Converts local OS [AudioOutputDevice] descriptors into Onzoku wire models.
List<SessionAudioOutput> toSessionAudioOutputs(
  List<AudioOutputDevice> devices,
) {
  return [
    for (final d in devices)
      SessionAudioOutput(
        id: d.id,
        name: d.label,
        isDefault: d.isAuto,
      ),
  ];
}

/// Reactive state for Kikite Listening Sessions.
@immutable
class SharedSessionState {
  const SharedSessionState({
    this.supported = false,
    this.deviceId = '',
    this.deviceName = '',
    this.session,
    this.guestCredentials,
    this.availableSessions = const [],
    this.loadingSessions = false,
    this.sseConnected = false,
    this.serverClockOffsetMs = 0,
    this.lastError,
  });

  final bool supported;
  final String deviceId;
  final String deviceName;
  final SharedSession? session;
  final GuestSessionCredentials? guestCredentials;
  final List<SharedSession> availableSessions;
  final bool loadingSessions;
  final bool sseConnected;
  final int serverClockOffsetMs;
  final String? lastError;

  bool get isInSession => session != null;

  /// True when joined to a remote Onzoku Listen-Along via Temporary Guest Mode
  /// (using an ephemeral in-memory `guestToken` with no saved server required).
  bool get isGuestSession => guestCredentials != null && session != null;

  /// Human-readable host of the active guest session server, or `null`.
  String? get guestServerHost {
    final host = guestCredentials?.serverHost ?? '';
    return host.isEmpty ? null : host;
  }

  /// Builds the guest-authenticated stream URI for [trackId] when in Guest Mode.
  Uri? guestStreamUriForTrack(
    String trackId, {
    int? maxBitRate,
    String? format,
  }) {
    final creds = guestCredentials;
    if (creds == null || session == null || trackId.isEmpty) return null;
    return buildGuestSessionStreamUri(
      creds.serverUrl,
      sessionId: creds.sessionId,
      code: creds.joinCode,
      trackId: trackId,
      guestToken: creds.guestToken,
      maxBitRate: maxBitRate,
      format: format,
    );
  }

  /// Builds the guest-authenticated cover art URI for [trackId] when in Guest Mode.
  Uri? guestCoverArtUriForTrack(String trackId, {int? size}) {
    final creds = guestCredentials;
    if (creds == null || session == null || trackId.isEmpty) return null;
    return buildGuestSessionCoverArtUri(
      creds.serverUrl,
      sessionId: creds.sessionId,
      code: creds.joinCode,
      trackId: trackId,
      guestToken: creds.guestToken,
      size: size,
    );
  }

  SessionDevice? get myDevice =>
      session == null || deviceId.isEmpty ? null : session!.deviceById(deviceId);

  /// True when this device is actively outputting audio (always true when solo / not in a session).
  bool get isOutputActive => myDevice?.isOutputActive ?? true;

  /// True when joined to a session and controlling another device without local audio output.
  bool get isRemoteControlling => isInSession && !isOutputActive;

  /// True when 2 or more devices are participating in the active session.
  bool get isMultiDevice => (session?.devices.length ?? 0) > 1;

  /// True when this device's user owns the active session.
  bool get isOwner {
    final s = session;
    final me = myDevice;
    if (s == null || me == null || s.isFederated || isGuestSession) return false;
    return s.ownerUsername.isNotEmpty && s.ownerUsername == me.username;
  }

  /// True when this device is allowed to control playback (play/pause/seek/next/prev/shuffle/repeat).
  bool get canControlPlayback {
    final s = session;
    if (s == null) return true;
    if (isOwner) return true;
    return s.guestAccess == SessionGuestAccess.control ||
        s.guestAccess == SessionGuestAccess.fullQueue;
  }

  /// True when this device is allowed to mutate the session queue.
  bool get canEditQueue {
    final s = session;
    if (s == null) return true;
    if (isOwner) return true;
    return s.guestAccess == SessionGuestAccess.fullQueue;
  }

  /// True when this device is allowed to switch output state for [targetDeviceId].
  bool canSwitchOutputFor(String targetDeviceId) {
    final s = session;
    if (s == null) return true;
    if (isGuestSession) return targetDeviceId == deviceId;
    if (isOwner) return true;
    if (targetDeviceId == deviceId) return true;
    final me = myDevice;
    final target = s.deviceById(targetDeviceId);
    if (me != null &&
        target != null &&
        me.username.isNotEmpty &&
        me.username == target.username) {
      return true;
    }
    return false;
  }

  /// Primary remote device currently outputting audio (used for volume control and status strip).
  SessionDevice? get primaryRemoteOutputDevice {
    final s = session;
    if (s == null) return null;
    for (final d in s.devices) {
      if (d.isOutputActive && d.deviceId != deviceId) return d;
    }
    for (final d in s.devices) {
      if (d.deviceId != deviceId) return d;
    }
    return null;
  }

  double get remoteVolume => primaryRemoteOutputDevice?.volume ?? 1.0;

  /// True when the subtle attached session strip should be visible.
  bool get shouldShowStatusStrip =>
      isRemoteControlling ||
      isMultiDevice ||
      (session?.isFederated ?? false) ||
      isGuestSession;

  /// True when the player-bar session icon should be accent-tinted.
  bool get isHighlightActive =>
      isRemoteControlling ||
      isMultiDevice ||
      (session?.isFederated ?? false) ||
      isGuestSession;

  int estimatedServerNowMs([int? localNowMs]) =>
      (localNowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch) +
      serverClockOffsetMs;

  Duration livePosition([int? localNowMs]) {
    final s = session;
    if (s == null) return Duration.zero;
    return Duration(milliseconds: s.livePositionMs(estimatedServerNowMs(localNowMs)));
  }

  SharedSessionState copyWith({
    bool? supported,
    String? deviceId,
    String? deviceName,
    SharedSession? session,
    bool clearSession = false,
    GuestSessionCredentials? guestCredentials,
    bool clearGuestCredentials = false,
    List<SharedSession>? availableSessions,
    bool? loadingSessions,
    bool? sseConnected,
    int? serverClockOffsetMs,
    String? lastError,
    bool clearError = false,
  }) => SharedSessionState(
    supported: supported ?? this.supported,
    deviceId: deviceId ?? this.deviceId,
    deviceName: deviceName ?? this.deviceName,
    session: clearSession ? null : (session ?? this.session),
    guestCredentials: (clearSession || clearGuestCredentials)
        ? null
        : (guestCredentials ?? this.guestCredentials),
    availableSessions: availableSessions ?? this.availableSessions,
    loadingSessions: loadingSessions ?? this.loadingSessions,
    sseConnected: sseConnected ?? this.sseConnected,
    serverClockOffsetMs: serverClockOffsetMs ?? this.serverClockOffsetMs,
    lastError: clearError ? null : (lastError ?? this.lastError),
  );
}

typedef ApplyRemoteSessionCallback = Future<void> Function(
  SharedSession session,
  List<Track> resolvedTracks, {
  required int estimatedServerNowMs,
  required bool isOutputActive,
  SessionDevice? myDevice,
  SessionDevice? primaryRemoteOutput,
  bool isExplicitSeek,
  bool isInitialJoin,
});

typedef OpenSessionEventsFn = Stream<SessionSseEvent> Function(
  SubsonicClient client,
  String sessionId,
  String deviceId,
);

typedef OpenGuestSessionEventsFn = Stream<SessionSseEvent> Function(
  GuestSessionClient client,
  GuestSessionCredentials credentials,
  String deviceId,
);

/// Manages Onzoku Shared Listening Sessions: auto-start, SSE sync, clock-offset
/// estimation, heartbeat, track resolution, and bidirectional sync with playback.
class SharedSessionController {
  SharedSessionController({
    required ServerConfig? Function() getServer,
    required this._getClient,
    required this._isOnline,
    this._isDeviceOffline,
    required this._getAudioOutputs,
    required this._getActiveOutputId,
    this._getVolume,
    required String deviceId,
    required String deviceName,
    String? platform,
    OpenSessionEventsFn? openEvents,
    GuestSessionClient? guestClient,
    OpenGuestSessionEventsFn? openGuestEvents,
    int Function()? nowMs,
    this._heartbeatInterval = const Duration(seconds: 35),
    this._logger,
    AppLocalizations Function()? l10nProvider,
  }) : _getServer = getServer,
       _platform = platform ?? defaultSessionPlatform(),
       _openEvents = openEvents ?? _defaultOpenEvents,
       _guestClient = guestClient ?? GuestSessionClient(),
       _ownsGuestClient = guestClient == null,
       _openGuestEvents = openGuestEvents ?? _defaultOpenGuestEvents,
       _nowMs = nowMs ?? _defaultNowMs,
       // ignore: prefer_initializing_formals
       _l10nProvider = l10nProvider,
       _state = SharedSessionState(
         supported: getServer()?.supportsSharedSessions ?? false,
         deviceId: deviceId,
         deviceName: deviceName,
       );

  static Stream<SessionSseEvent> _defaultOpenEvents(
    SubsonicClient client,
    String sessionId,
    String deviceId,
  ) => client.openSharedSessionEvents(sessionId, deviceId: deviceId);

  static Stream<SessionSseEvent> _defaultOpenGuestEvents(
    GuestSessionClient client,
    GuestSessionCredentials credentials,
    String deviceId,
  ) => client.openGuestEvents(credentials: credentials, deviceId: deviceId);

  static int _defaultNowMs() => DateTime.now().toUtc().millisecondsSinceEpoch;

  static AppLocalizations _defaultL10n() =>
      lookupAppLocalizations(const Locale('en'));

  final ServerConfig? Function() _getServer;
  final SubsonicClient? Function() _getClient;
  final bool Function() _isOnline;
  final bool Function()? _isDeviceOffline;
  final List<SessionAudioOutput> Function() _getAudioOutputs;
  final String Function() _getActiveOutputId;
  final double Function()? _getVolume;
  final String _platform;
  final OpenSessionEventsFn _openEvents;
  final GuestSessionClient _guestClient;
  final bool _ownsGuestClient;
  final OpenGuestSessionEventsFn _openGuestEvents;
  final int Function() _nowMs;
  final Duration _heartbeatInterval;
  final AppLogger? _logger;
  final AppLocalizations Function()? _l10nProvider;
  String? _localeCode;

  /// Updates the active locale code used for error messages when no custom
  /// `l10nProvider` is supplied.
  void setLocaleCode(String? localeCode) {
    _localeCode = localeCode;
  }

  AppLocalizations get _l10n {
    final provider = _l10nProvider;
    if (provider != null) return provider();
    final parsed = parseAppLocaleCode(_localeCode);
    if (parsed != null) return lookupAppLocalizations(parsed);
    return _defaultL10n();
  }

  ApplyRemoteSessionCallback? _onApplyRemoteSession;
  VoidCallback? _onSessionLeft;
  Future<void> Function()? _onRecoverAutoSession;

  SharedSessionState _state;
  SharedSessionState get state => _state;

  final StreamController<SharedSessionState> _stateCtrl =
      StreamController<SharedSessionState>.broadcast();
  Stream<SharedSessionState> get stream => _stateCtrl.stream;

  final Map<String, Track> _trackCache = {};
  StreamSubscription<SessionSseEvent>? _sseSub;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  Timer? _sseInitialWatchdogTimer;
  Timer? _fallbackPollTimer;
  Timer? _clockCalibTimer1;
  Timer? _clockCalibTimer2;
  bool _sseLoggedConnected = false;
  int _reconnectAttempts = 0;
  final List<({int rttMs, int offsetMs})> _httpClockSamples = [];
  int _lastMeasuredRttMs = 0;
  bool _hasClockSample = false;

  /// Latest minimum measured HTTP RTT (ms) used for adaptive server pre-roll.
  int get lastMeasuredRttMs => _lastMeasuredRttMs;

  /// Current estimated server UTC wall-clock time (ms) using the controller's clock.
  int currentEstimatedServerNowMs() => _state.estimatedServerNowMs(_nowMs());

  /// True if a newer revision for [sessionId] is already pending or active.
  bool hasNewerPendingRevision(String sessionId, int revision) {
    final pending = _pendingApplySession;
    if (pending != null &&
        pending.id == sessionId &&
        pending.revision > revision) {
      return true;
    }
    final current = _state.session;
    if (current != null &&
        current.id == sessionId &&
        current.revision > revision) {
      return true;
    }
    return false;
  }
  int _lastAppliedRevision = -1;
  int? _lastAppliedSeekRevision;
  SharedSession? _lastAppliedSession;
  String? _lastAppliedSessionId;
  bool? _lastAppliedOutputActive;
  String? _lastAppliedPlaybackFingerprint;
  bool _hasUnresolvedTracks = false;

  String _playbackFingerprint(SharedSession s) {
    final trackId = s.currentTrackId ?? '';
    final myDev = _state.deviceId.isEmpty ? null : s.deviceById(_state.deviceId);
    final myVol = myDev == null ? '' : myDev.volume.toStringAsFixed(2);
    final myOut = myDev?.activeOutputId ?? '';
    return '${s.id}|$trackId|${s.queue.length}|${s.queue.join(",")}|'
        '${s.currentIndex}|${s.playing}|${s.shuffle}|${s.repeatMode}|'
        '${s.positionMs}|${s.positionUpdatedAtMs}|${s.startAtMs}|${s.seekRevision}|'
        '$myOut|$myVol';
  }
  bool _isApplyingSession = false;
  SharedSession? _pendingApplySession;
  bool _pendingApplyForce = false;
  bool _needsForceReconcile = false;
  bool _autoStartInFlight = false;
  bool _leavingSession = false;
  bool _rejoinInFlight = false;
  int _lastRejoinAttemptMs = 0;
  String? _lastRejoinSessionId;
  static const int _rejoinCooldownMs = 5000;
  String? _pendingDeviceId;
  bool _disposed = false;
  String? _boundServerKey;
  Future<void> _commandTail = Future<void>.value();

  static String? _serverIdentityKey(ServerConfig? server) {
    if (server == null) return null;
    return '${server.id}|${server.baseUrl}|${server.username}|'
        '${server.credential}|${server.authMode.id}';
  }

  /// Binds callbacks used to apply incoming session updates to `PlaybackController`.
  void bindPlaybackBridge({
    required ApplyRemoteSessionCallback onApplyRemoteSession,
    required VoidCallback onSessionLeft,
    Future<void> Function()? onRecoverAutoSession,
  }) {
    _onApplyRemoteSession = onApplyRemoteSession;
    _onSessionLeft = onSessionLeft;
    _onRecoverAutoSession = onRecoverAutoSession;
  }

  /// Unbinds playback callbacks (e.g. on dispose).
  void unbindPlaybackBridge() {
    _onApplyRemoteSession = null;
    _onSessionLeft = null;
    _onRecoverAutoSession = null;
  }

  String _consumePendingDeviceId() {
    final pending = _pendingDeviceId;
    _pendingDeviceId = null;
    return (pending != null && pending.isNotEmpty) ? pending : _state.deviceId;
  }

  /// Seeds the in-memory track metadata cache from locally known tracks.
  void cacheTracks(Iterable<Track> tracks) {
    for (final t in tracks) {
      if (t.id.isNotEmpty) {
        _trackCache[t.id] = t;
      }
    }
  }

  /// Looks up a cached track by ID.
  Track? cachedTrack(String trackId) => _trackCache[trackId];

  /// Called when the active server changes or server capabilities are refreshed.
  void syncServer(ServerConfig? server) {
    if (_disposed) return;
    final nextSupported = server?.supportsSharedSessions ?? false;
    final nextServerKey = _serverIdentityKey(server);
    if (_boundServerKey != null && _boundServerKey != nextServerKey) {
      _disconnectSse();
      _stopHeartbeat();
      _trackCache.clear();
      _httpClockSamples.clear();
      _lastMeasuredRttMs = 0;
      _hasClockSample = false;
      _lastAppliedRevision = -1;
      _lastAppliedSeekRevision = null;
      _lastAppliedSession = null;
      _lastAppliedSessionId = null;
      _lastAppliedOutputActive = null;
      _lastAppliedPlaybackFingerprint = null;
      _pendingApplySession = null;
      _pendingApplyForce = false;
      _needsForceReconcile = false;
      _emit(
        _state.copyWith(
          supported: nextSupported,
          deviceId: _consumePendingDeviceId(),
          clearSession: true,
          availableSessions: const [],
          sseConnected: false,
          clearError: true,
        ),
      );
      _onSessionLeft?.call();
    } else if (_state.supported != nextSupported) {
      _emit(_state.copyWith(supported: nextSupported));
      if (nextSupported &&
          !_state.isInSession &&
          _canCommunicate &&
          !_leavingSession) {
        final recover = _onRecoverAutoSession;
        if (recover != null) {
          unawaited(recover());
        }
      }
    }
    _boundServerKey = nextServerKey;
  }

  /// Updates the persisted device identity (name and/or deviceId).
  ///
  /// When a session is currently active (or auto-starting), a `deviceId` change
  /// is deferred until the session ends so the active session's registered
  /// device is never orphaned mid-session (`state.myDevice` stays valid).
  void updateDeviceIdentity({String? deviceId, String? deviceName}) {
    if (_disposed) return;
    final requestedId = (deviceId != null && deviceId.trim().isNotEmpty)
        ? deviceId.trim()
        : null;
    final nextName = (deviceName != null && deviceName.trim().isNotEmpty)
        ? deviceName.trim()
        : _state.deviceName;

    var nextId = _state.deviceId;
    if (requestedId != null && requestedId != _state.deviceId) {
      if (_state.isInSession || _autoStartInFlight) {
        _pendingDeviceId = requestedId;
      } else {
        _pendingDeviceId = null;
        nextId = requestedId;
      }
    } else if (requestedId != null && requestedId == _state.deviceId) {
      _pendingDeviceId = null;
    }

    if (nextId == _state.deviceId && nextName == _state.deviceName) return;
    final nameChanged = nextName != _state.deviceName;
    _emit(_state.copyWith(deviceId: nextId, deviceName: nextName));
    if (_state.isInSession && nameChanged) {
      unawaited(sendHeartbeat());
    }
  }

  void clearError() {
    if (_state.lastError != null) {
      _emit(_state.copyWith(clearError: true));
    }
  }

  bool get _canCommunicate =>
      !_disposed &&
      (_getServer()?.supportsSharedSessions ?? false) &&
      _getClient() != null &&
      _isOnline();

  bool get _canCommunicateAsGuest =>
      !_disposed &&
      (_isDeviceOffline != null ? !_isDeviceOffline() : _isOnline());

  /// Refreshes the list of active sessions on the user's account.
  Future<List<SharedSession>> refreshSessions() async {
    final client = _getClient();
    if (!_canCommunicate || client == null) {
      return _state.availableSessions;
    }
    _emit(_state.copyWith(loadingSessions: true, clearError: true));
    try {
      final reqStartMs = _nowMs();
      final resp = await client.listSharedSessions();
      _recordClockSample(
        resp.serverNowMs,
        requestStartMs: reqStartMs,
        requestEndMs: _nowMs(),
      );
      // Pre-warm track metadata for each session's current track.
      final currentIds = <String>{
        for (final s in resp.sessions)
          if (s.currentTrackId != null) s.currentTrackId!,
      };
      if (currentIds.isNotEmpty) {
        unawaited(_resolveTracks(currentIds.toList(growable: false)));
      }
      _emit(
        _state.copyWith(
          availableSessions: resp.sessions,
          loadingSessions: false,
        ),
      );
      return resp.sessions;
    } catch (e) {
      _logger?.warn('[sessions] Failed to list sessions: $e');
      _emit(
        _state.copyWith(
          loadingSessions: false,
          lastError: _friendlyError(e),
        ),
      );
      return _state.availableSessions;
    }
  }

  /// Auto-starts a session when the user starts local playback while not in a
  /// session. Best-effort: swallows errors so local playback is never disrupted.
  Future<void> ensureAutoSessionStarted({
    required List<Track> queue,
    required int currentIndex,
    required bool playing,
    required Duration position,
    required bool shuffle,
    required String repeatMode,
    required double volume,
  }) async {
    if (_state.isInSession || _autoStartInFlight || !_canCommunicate) return;
    final client = _getClient();
    if (client == null || _state.deviceId.isEmpty) return;

    cacheTracks(queue);
    _autoStartInFlight = true;
    final startServerKey = _boundServerKey;
    try {
      final reqStartMs = _nowMs();
      final resp = await client.createSharedSession(
        deviceId: _state.deviceId,
        deviceName: _state.deviceName,
        platform: _platform,
        audioOutputs: _getAudioOutputs(),
        activeOutputId: _getActiveOutputId(),
        queue: [for (final t in queue) t.id],
        currentIndex: currentIndex.clamp(0, queue.isEmpty ? 0 : queue.length - 1),
        playing: playing,
        positionMs: position.inMilliseconds,
        shuffle: shuffle,
        repeatMode: repeatMode,
        volume: volume,
      );
      _recordClockSample(
        resp.serverNowMs,
        requestStartMs: reqStartMs,
        requestEndMs: _nowMs(),
      );
      if (_disposed || _state.isInSession || _boundServerKey != startServerKey) {
        if (!_disposed && _boundServerKey == startServerKey) {
          unawaited(
            client
                .leaveSharedSession(
                  sessionId: resp.session.id,
                  deviceId: _state.deviceId,
                )
                .then<void>((_) {}, onError: (_) {}),
          );
        }
        return;
      }
      _lastAppliedSessionId = resp.session.id;
      _lastAppliedRevision = resp.session.revision;
      _lastAppliedSeekRevision = resp.session.seekRevision;
      _lastAppliedSession = resp.session;
      _lastAppliedOutputActive = resp.session.deviceById(_state.deviceId)?.isOutputActive;
      _lastAppliedPlaybackFingerprint = _playbackFingerprint(resp.session);
      _emit(_state.copyWith(session: resp.session, clearError: true));
      _connectSse(resp.session.id);
      _startHeartbeat();
      _logger?.info(
        '[sessions] Auto-started session ${resp.session.id} (code=${resp.session.joinCode})',
      );
    } catch (e) {
      _logger?.warn('[sessions] Auto-start session failed (non-fatal): $e');
    } finally {
      _autoStartInFlight = false;
      if (!_disposed && !_state.isInSession && _pendingDeviceId != null) {
        _emit(_state.copyWith(deviceId: _consumePendingDeviceId()));
      }
    }
  }

  /// Convenience wrapper for joining a session by 6-char [code], optionally on
  /// a federated [remoteServer].
  Future<bool> joinByCode(String code, {String? remoteServer}) =>
      joinSession(joinCode: code, remoteServer: remoteServer);

  /// Joins an existing session by [sessionId] or 6-char [joinCode], optionally
  /// federating to a [remoteServer].
  Future<bool> joinSession({
    String? sessionId,
    String? joinCode,
    String? remoteServer,
  }) async {
    final client = _getClient();
    if (!_canCommunicate || client == null || _state.deviceId.isEmpty) {
      _emit(_state.copyWith(lastError: _l10n.coreBSessionErrUnsupportedOrOffline));
      return false;
    }
    final cleanCode = joinCode?.trim().toUpperCase();
    final cleanId = sessionId?.trim();
    final cleanRemote = remoteServer?.trim();
    final isFederatedJoin = cleanRemote != null && cleanRemote.isNotEmpty;
    if ((cleanId == null || cleanId.isEmpty) &&
        (cleanCode == null || cleanCode.isEmpty)) {
      _emit(_state.copyWith(lastError: _l10n.coreBSessionErrCodeRequired));
      return false;
    }

    final prevSession = _state.session;
    final prevId = prevSession?.id;
    final isSameByCode =
        !isFederatedJoin &&
        prevSession != null &&
        !prevSession.isFederated &&
        cleanCode != null &&
        cleanCode.isNotEmpty &&
        cleanCode == prevSession.joinCode;
    final isSameById =
        !isFederatedJoin &&
        prevId != null &&
        cleanId != null &&
        cleanId.isNotEmpty &&
        prevId == cleanId;

    _emit(_state.copyWith(clearError: true));
    try {
      final reqStartMs = _nowMs();
      final resp = await client.joinSharedSession(
        sessionId: cleanId,
        joinCode: cleanCode,
        remoteServer: isFederatedJoin ? cleanRemote : null,
        deviceId: _state.deviceId,
        deviceName: _state.deviceName,
        platform: _platform,
        audioOutputs: _getAudioOutputs(),
        activeOutputId: _getActiveOutputId(),
        volume: _getVolume?.call(),
        rttMs: _lastMeasuredRttMs > 0 ? _lastMeasuredRttMs : null,
      );
      _recordClockSample(
        resp.serverNowMs,
        requestStartMs: reqStartMs,
        requestEndMs: _nowMs(),
      );
      if (_disposed) return false;

      // Leave previous session only after the new join succeeds and targets a different session.
      final prevGuestCreds = _state.guestCredentials;
      if (prevId != null &&
          !isSameById &&
          !isSameByCode &&
          prevId != resp.session.id) {
        _disconnectSse();
        _stopHeartbeat();
        _lastAppliedRevision = -1;
        _lastAppliedSeekRevision = null;
        _lastAppliedSession = null;
        _lastAppliedSessionId = null;
        _lastAppliedOutputActive = null;
        _lastAppliedPlaybackFingerprint = null;
        if (prevGuestCreds != null) {
          _trackCache.clear();
        }
        try {
          if (prevGuestCreds != null) {
            await _guestClient.leaveGuestSession(
              credentials: prevGuestCreds,
              deviceId: _state.deviceId,
            );
          } else {
            await client.leaveSharedSession(
              sessionId: prevId,
              deviceId: _state.deviceId,
            );
          }
        } catch (e) {
          _logger?.warn('[sessions] Leave previous session failed (ignored): $e');
        }
        if (_disposed) return false;
      }

      _emit(
        _state.copyWith(
          session: resp.session,
          clearGuestCredentials: true,
          clearError: true,
        ),
      );
      await _applyIncomingSession(resp.session, force: true);
      _connectSse(resp.session.id);
      _startHeartbeat();
      _scheduleQuickClockCalibration(resp.session);
      _logger?.info('[sessions] Joined session ${resp.session.id}');
      return true;
    } catch (e) {
      _logger?.warn('[sessions] Join failed: $e');
      _emit(_state.copyWith(lastError: _friendlyError(e)));
      return false;
    }
  }

  /// Joins a remote Onzoku Listen-Along session in Temporary Guest Mode using
  /// an ephemeral, in-memory `guestToken` (no saved server required and nothing
  /// persisted to `AppDatabase`).
  Future<bool> joinGuestSession({
    required String serverUrl,
    required String joinCode,
    required String displayName,
    bool enableLocalOutput = true,
  }) async {
    if (_disposed) return false;
    if (!_canCommunicateAsGuest) {
      _emit(_state.copyWith(lastError: _l10n.coreBSessionErrDeviceOffline));
      return false;
    }
    var cleanServer = serverUrl.trim();
    if (cleanServer.isNotEmpty && !cleanServer.contains('://')) {
      cleanServer = 'https://$cleanServer';
    }
    cleanServer = normalizeServerUrl(cleanServer);
    final parsedServer = Uri.tryParse(cleanServer);
    if (cleanServer.isEmpty ||
        parsedServer == null ||
        (parsedServer.scheme != 'http' && parsedServer.scheme != 'https') ||
        parsedServer.host.isEmpty) {
      _emit(_state.copyWith(lastError: _l10n.coreBSessionErrInvalidServerUrl));
      return false;
    }
    final cleanCode = joinCode.trim().toUpperCase();
    if (cleanCode.isEmpty) {
      _emit(_state.copyWith(lastError: _l10n.coreBSessionErrCodeRequired));
      return false;
    }
    final effectiveDeviceId = _state.deviceId.isNotEmpty
        ? _state.deviceId
        : generateSessionDeviceId();
    if (_state.deviceId.isEmpty) {
      _emit(_state.copyWith(deviceId: effectiveDeviceId));
    }
    final cleanDisplayName = displayName.trim().isNotEmpty
        ? displayName.trim()
        : (_state.deviceName.isNotEmpty
            ? _state.deviceName
            : defaultSessionDeviceName());

    final prevSession = _state.session;
    final prevId = prevSession?.id;
    final prevGuestCreds = _state.guestCredentials;
    final reuseToken = (prevGuestCreds != null &&
            prevGuestCreds.serverUrl == cleanServer &&
            prevGuestCreds.joinCode == cleanCode)
        ? prevGuestCreds.guestToken
        : null;

    _emit(_state.copyWith(clearError: true));
    try {
      final reqStartMs = _nowMs();
      final resp = await _guestClient.joinGuestSession(
        serverUrl: cleanServer,
        code: cleanCode,
        deviceId: effectiveDeviceId,
        displayName: cleanDisplayName,
        platform: _platform,
        audioOutputs: _getAudioOutputs(),
        activeOutputId: _getActiveOutputId(),
        volume: _getVolume?.call(),
        rttMs: _lastMeasuredRttMs > 0 ? _lastMeasuredRttMs : null,
        guestToken: reuseToken,
      );
      _recordClockSample(
        resp.serverNowMs,
        requestStartMs: reqStartMs,
        requestEndMs: _nowMs(),
      );
      if (_disposed) return false;

      if (resp.guestToken.isEmpty || resp.session.id.isEmpty) {
        _emit(
          _state.copyWith(
            lastError: _l10n.coreBSessionErrInvalidGuestToken,
          ),
        );
        return false;
      }

      // Leave previous session only after the new guest join succeeds.
      if (prevId != null && prevId != resp.session.id) {
        _disconnectSse();
        _stopHeartbeat();
        _lastAppliedRevision = -1;
        _lastAppliedSeekRevision = null;
        _lastAppliedSession = null;
        _lastAppliedSessionId = null;
        _lastAppliedOutputActive = null;
        _lastAppliedPlaybackFingerprint = null;
        try {
          if (prevGuestCreds != null) {
            await _guestClient.leaveGuestSession(
              credentials: prevGuestCreds,
              deviceId: effectiveDeviceId,
            );
          } else {
            final authClient = _getClient();
            if (authClient != null) {
              await authClient.leaveSharedSession(
                sessionId: prevId,
                deviceId: effectiveDeviceId,
              );
            }
          }
        } catch (e) {
          _logger?.warn('[sessions] Leave previous session failed (ignored): $e');
        }
        if (_disposed) return false;
      }

      final creds = GuestSessionCredentials(
        serverUrl: cleanServer,
        sessionId: resp.session.id,
        joinCode: cleanCode,
        guestToken: resp.guestToken,
        displayName: cleanDisplayName,
      );
      _trackCache.clear();
      _emit(
        _state.copyWith(
          session: resp.session,
          guestCredentials: creds,
          clearError: true,
        ),
      );
      await _applyIncomingSession(resp.session, force: true);
      if (_disposed || _state.session?.id != resp.session.id) return false;
      _connectSse(resp.session.id);
      _startHeartbeat();

      final myDev = _state.session?.deviceById(effectiveDeviceId);
      if (enableLocalOutput && myDev != null && !myDev.isOutputActive) {
        await sendCommand(
          'setOutput',
          targetDeviceId: effectiveDeviceId,
          exclusive: false,
          active: true,
          applyResponse: true,
        );
      }
      _scheduleQuickClockCalibration(_state.session ?? resp.session);

      _logger?.info(
        '[sessions] Joined temporary guest session ${resp.session.id} on ${creds.serverHost}',
      );
      return true;
    } catch (e) {
      _logger?.warn('[sessions] Guest join failed: $e');
      _emit(_state.copyWith(lastError: _friendlyError(e)));
      return false;
    }
  }

  /// Fetches structured lyrics for [trackId] from the active temporary guest
  /// session server, or returns empty if not in Guest Mode.
  Future<List<StructuredLyrics>> fetchGuestLyrics(
    String trackId, {
    bool enhanced = true,
  }) async {
    final creds = _state.guestCredentials;
    if (_disposed || creds == null || _state.session == null || trackId.isEmpty) {
      return const [];
    }
    return _guestClient.getGuestLyrics(
      credentials: creds,
      trackId: trackId,
      enhanced: enhanced,
    );
  }

  /// Leaves the current session cleanly without stopping playback on other devices.
  Future<void> leaveSession() async {
    _leavingSession = true;
    try {
      final current = _state.session;
      final guestCreds = _state.guestCredentials;
      _disconnectSse();
      _stopHeartbeat();
      _lastAppliedRevision = -1;
      _lastAppliedSeekRevision = null;
      _lastAppliedSession = null;
      _lastAppliedSessionId = null;
      _lastAppliedOutputActive = null;
      _lastAppliedPlaybackFingerprint = null;
      _hasUnresolvedTracks = false;
      _pendingApplySession = null;
      _pendingApplyForce = false;
      _needsForceReconcile = false;

      if (current != null && _state.deviceId.isNotEmpty) {
        if (guestCreds != null) {
          _trackCache.clear();
          try {
            await _guestClient.leaveGuestSession(
              credentials: guestCreds,
              deviceId: _state.deviceId,
            );
          } catch (e) {
            _logger?.warn('[sessions] Guest leave request failed (ignored): $e');
          }
        } else {
          final client = _getClient();
          if (client != null) {
            try {
              await client.leaveSharedSession(
                sessionId: current.id,
                deviceId: _state.deviceId,
              );
            } catch (e) {
              _logger?.warn('[sessions] Leave request failed (ignored): $e');
            }
          }
        }
      }

      if (current != null) {
        _logger?.info('[sessions] Left session ${current.id}');
      }
      if (!_disposed) {
        _emit(
          _state.copyWith(
            deviceId: _consumePendingDeviceId(),
            clearSession: true,
            clearGuestCredentials: true,
            sseConnected: false,
            clearError: true,
          ),
        );
        _onSessionLeft?.call();
      }
    } finally {
      _leavingSession = false;
    }
  }

  /// Sends a raw command to the active session.
  ///
  /// Outgoing HTTP POSTs are serialized via [_commandTail] so rapid commands
  /// (e.g. `setQueue` followed by `pause`) always arrive on Onzoku in causal order.
  Future<SharedSession?> sendCommand(
    String command, {
    int? positionMs,
    int? index,
    int? fromIndex,
    int? toIndex,
    List<String>? trackIds,
    int? currentIndex,
    bool? playing,
    String? mode,
    bool? shuffle,
    String? repeatMode,
    String? targetDeviceId,
    bool? exclusive,
    bool? active,
    String? audioOutputId,
    double? volume,
    bool? allowOthers,
    bool? showInDiscordRpc,
    String? guestAccess,
    String? deviceId,
    String? deviceName,
    List<SessionAudioOutput>? audioOutputs,
    String? activeOutputId,
    int? rttMs,
    bool applyResponse = false,
  }) {
    final sess = _state.session;
    if (sess == null ||
        (!_state.isGuestSession && _getClient() == null) ||
        _disposed) {
      return Future<SharedSession?>.value(null);
    }
    final sessionId = sess.id;
    final completer = Completer<SharedSession?>();
    final prev = _commandTail;
    _commandTail = prev.catchError((Object _) {}).then((_) async {
      try {
        final result = await _sendCommandNow(
          sessionId,
          command,
          positionMs: positionMs,
          index: index,
          fromIndex: fromIndex,
          toIndex: toIndex,
          trackIds: trackIds,
          currentIndex: currentIndex,
          playing: playing,
          mode: mode,
          shuffle: shuffle,
          repeatMode: repeatMode,
          targetDeviceId: targetDeviceId,
          exclusive: exclusive,
          active: active,
          audioOutputId: audioOutputId,
          volume: volume,
          allowOthers: allowOthers,
          showInDiscordRpc: showInDiscordRpc,
          guestAccess: guestAccess,
          deviceId: deviceId,
          deviceName: deviceName,
          audioOutputs: audioOutputs,
          activeOutputId: activeOutputId,
          rttMs: rttMs,
          applyResponse: applyResponse,
        );
        if (!completer.isCompleted) completer.complete(result);
      } catch (e, st) {
        if (!completer.isCompleted) completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<SharedSession?> _sendCommandNow(
    String sessionId,
    String command, {
    int? positionMs,
    int? index,
    int? fromIndex,
    int? toIndex,
    List<String>? trackIds,
    int? currentIndex,
    bool? playing,
    String? mode,
    bool? shuffle,
    String? repeatMode,
    String? targetDeviceId,
    bool? exclusive,
    bool? active,
    String? audioOutputId,
    double? volume,
    bool? allowOthers,
    bool? showInDiscordRpc,
    String? guestAccess,
    String? deviceId,
    String? deviceName,
    List<SessionAudioOutput>? audioOutputs,
    String? activeOutputId,
    int? rttMs,
    bool applyResponse = false,
  }) async {
    final guestCreds = _state.guestCredentials;
    final client = _getClient();
    if (_disposed ||
        _state.session?.id != sessionId ||
        (guestCreds == null && client == null)) {
      return null;
    }
    final effectiveDeviceId =
        (deviceId != null && deviceId.isNotEmpty)
            ? deviceId
            : (_state.deviceId.isNotEmpty ? _state.deviceId : null);

    try {
      final reqStartMs = _nowMs();
      final SessionResponse resp;
      if (guestCreds != null) {
        if (effectiveDeviceId == null || effectiveDeviceId.isEmpty) {
          return null;
        }
        resp = await _guestClient.sendGuestCommand(
          credentials: guestCreds,
          deviceId: effectiveDeviceId,
          command: command,
          positionMs: positionMs,
          index: index,
          fromIndex: fromIndex,
          toIndex: toIndex,
          trackIds: trackIds,
          currentIndex: currentIndex,
          playing: playing,
          mode: mode,
          shuffle: shuffle,
          repeatMode: repeatMode,
          targetDeviceId: targetDeviceId,
          exclusive: exclusive,
          active: active,
          audioOutputId: audioOutputId,
          volume: volume,
          deviceName: deviceName,
          audioOutputs: audioOutputs,
          activeOutputId: activeOutputId,
          rttMs: rttMs,
        );
      } else {
        resp = await client!.sendSharedSessionCommand(
          sessionId: sessionId,
          command: command,
          positionMs: positionMs,
          index: index,
          fromIndex: fromIndex,
          toIndex: toIndex,
          trackIds: trackIds,
          currentIndex: currentIndex,
          playing: playing,
          mode: mode,
          shuffle: shuffle,
          repeatMode: repeatMode,
          targetDeviceId: targetDeviceId,
          exclusive: exclusive,
          active: active,
          audioOutputId: audioOutputId,
          volume: volume,
          allowOthers: allowOthers,
          showInDiscordRpc: showInDiscordRpc,
          guestAccess: guestAccess,
          deviceId: effectiveDeviceId,
          deviceName: deviceName,
          audioOutputs: audioOutputs,
          activeOutputId: activeOutputId,
          rttMs: rttMs,
        );
      }
      _recordClockSample(
        resp.serverNowMs,
        requestStartMs: reqStartMs,
        requestEndMs: _nowMs(),
      );
      if (_disposed || _state.session?.id != sessionId) return null;
      final current = _state.session;
      if (current != null &&
          resp.session.id == current.id &&
          resp.session.revision < current.revision) {
        return current;
      }
      _emit(_state.copyWith(session: resp.session, clearError: true));
      if (command != 'heartbeat' &&
          (resp.session.totalListenerCount > 1 || _state.isRemoteControlling)) {
        _logger?.info(
          '[sessions] Sent "$command" -> rev=${resp.session.revision} '
          '(playing=${resp.session.playing}, idx=${resp.session.currentIndex}, '
          'pos=${resp.session.positionMs}ms)',
        );
      }
      if (applyResponse) {
        await _applyIncomingSession(resp.session, force: true);
      } else {
        final isOwnPlaybackCommand =
            command != 'heartbeat' &&
            command != 'setDeviceVolume' &&
            command != 'setShareable' &&
            command != 'setDiscordRpc' &&
            (resp.session.lastCommandDeviceId.isEmpty ||
                resp.session.lastCommandDeviceId == _state.deviceId);
        if (isOwnPlaybackCommand) {
          // Track our own revision so the echoed SSE state does not cause a redundant seek.
          if (resp.session.revision > _lastAppliedRevision) {
            _lastAppliedRevision = resp.session.revision;
          }
          if (_lastAppliedSeekRevision == null ||
              resp.session.seekRevision > _lastAppliedSeekRevision!) {
            _lastAppliedSeekRevision = resp.session.seekRevision;
          }
          _lastAppliedSession = resp.session;
          _lastAppliedPlaybackFingerprint = _playbackFingerprint(resp.session);
        } else {
          // Heartbeat or non-playback command response may carry remote playback
          // changes (especially if SSE is delayed or proxy-buffered): apply them
          // instead of silently advancing _lastAppliedRevision and dropping them.
          await _applyIncomingSession(resp.session);
        }
      }
      return resp.session;
    } catch (e) {
      _logger?.warn('[sessions] Command "$command" failed: $e');
      if (e is SubsonicException && (e.code == 404 || e.code == 70)) {
        if (command == 'heartbeat' &&
            !_state.isGuestSession &&
            !_leavingSession &&
            _canCommunicate &&
            _state.session?.id == sessionId) {
          // Onzoku returns 404 for both errDeviceNotFound (device pruned during
          // Android Doze while session is still alive) and errSessionNotFound
          // (solo session deleted after Doze). Try re-joining once before
          // closing/recovering.
          final rejoined = await _rejoinCurrentSessionIfPruned(
            sessionId,
            bypassCooldown: true,
          );
          if (rejoined != null) {
            return rejoined;
          }
          return null;
        }
        // Session no longer exists on server.
        _handleSessionClosed(
          allowAutoSessionRecovery: !_state.isGuestSession && !_leavingSession,
        );
      } else if (e is SubsonicException && (e.code == 403 || e.code == 50)) {
        _emit(_state.copyWith(lastError: _friendlyError(e)));
        final current = _state.session;
        if (current != null) {
          unawaited(_applyIncomingSession(current, force: true));
        }
      }
      return null;
    }
  }

  /// Exclusively switches audio output to [targetDeviceId] (and optionally an
  /// OS [audioOutputId] on that device).
  Future<void> selectOutputDevice(
    String targetDeviceId, {
    String? audioOutputId,
  }) async {
    await sendCommand(
      'setOutput',
      targetDeviceId: targetDeviceId,
      exclusive: true,
      active: true,
      audioOutputId: audioOutputId,
      applyResponse: true,
    );
  }

  /// Toggles Listen-Along on this device (`exclusive: false`).
  Future<void> toggleListenHere() async {
    final me = _state.myDevice;
    if (me == null) return;
    final enabling = !me.isOutputActive;
    final updated = await sendCommand(
      'setOutput',
      targetDeviceId: me.deviceId,
      exclusive: false,
      active: enabling,
      applyResponse: true,
    );
    if (enabling && updated != null) {
      _scheduleQuickClockCalibration(updated);
    }
  }

  /// Sets volume (`0.0`..`1.0`) on a specific device in the session.
  Future<void> setDeviceVolume(String targetDeviceId, double volume) async {
    await sendCommand(
      'setDeviceVolume',
      targetDeviceId: targetDeviceId,
      volume: volume.clamp(0.0, 1.0),
      applyResponse: false,
    );
  }

  /// Toggles whether other users on the same server can join via join code (owner only),
  /// optionally configuring [guestAccess] permissions (`listen_only`, `control`, `full_queue`).
  Future<void> setShareable(
    bool allowOthers, {
    SessionGuestAccess? guestAccess,
  }) async {
    await sendCommand(
      'setShareable',
      allowOthers: allowOthers,
      guestAccess: guestAccess?.wireValue,
      applyResponse: false,
    );
  }

  /// Toggles whether this Listen-Along session is advertised in Discord Rich Presence (owner only).
  Future<void> setShowInDiscordRpc(bool enabled) async {
    await sendCommand(
      'setDiscordRpc',
      showInDiscordRpc: enabled,
      applyResponse: false,
    );
  }

  /// Sends a lightweight heartbeat with current device name and desktop OS audio outputs.
  Future<void> sendHeartbeat() async {
    if (!_state.isInSession || _state.deviceId.isEmpty) return;
    final guestName = _state.guestCredentials?.displayName ?? '';
    await sendCommand(
      'heartbeat',
      deviceId: _state.deviceId,
      deviceName: guestName.isNotEmpty ? guestName : _state.deviceName,
      audioOutputs: _getAudioOutputs(),
      activeOutputId: _getActiveOutputId(),
      rttMs: _lastMeasuredRttMs > 0 ? _lastMeasuredRttMs : null,
      applyResponse: false,
    );
  }

  bool _isSoloLocalSession(SharedSession session) =>
      session.devices.length <= 1 &&
      !session.isFederated &&
      session.remoteDeviceCount == 0 &&
      (session.devices.isEmpty ||
          session.devices.first.deviceId == _state.deviceId) &&
      (session.lastCommandDeviceId.isEmpty ||
          session.lastCommandDeviceId == _state.deviceId);

  void _maybeRejoinIfSelfDevicePruned(SharedSession sess) {
    if (_disposed || _leavingSession || _state.isGuestSession) return;
    if (!_canCommunicate || _state.deviceId.isEmpty) return;
    if (_state.session?.id != sess.id) return;
    if (sess.devices.isEmpty) return;
    if (sess.deviceById(_state.deviceId) != null) return;
    unawaited(_rejoinCurrentSessionIfPruned(sess.id));
  }

  Future<SharedSession?> _rejoinCurrentSessionIfPruned(
    String sessionId, {
    bool bypassCooldown = false,
  }) async {
    if (_disposed || _leavingSession || _state.isGuestSession) return null;
    if (_state.session?.id != sessionId) return null;
    if (!_canCommunicate || _state.deviceId.isEmpty) return null;
    if (_rejoinInFlight) return null;

    final nowMs = _nowMs();
    if (!bypassCooldown &&
        _lastRejoinSessionId == sessionId &&
        nowMs - _lastRejoinAttemptMs < _rejoinCooldownMs) {
      return null;
    }

    final client = _getClient();
    if (client == null) return null;

    _rejoinInFlight = true;
    _lastRejoinSessionId = sessionId;
    _lastRejoinAttemptMs = nowMs;
    final startServerKey = _boundServerKey;
    try {
      _logger?.info(
        '[sessions] Device ${_state.deviceId} missing from session $sessionId; re-joining',
      );
      final reqStartMs = _nowMs();
      final resp = await client.joinSharedSession(
        sessionId: sessionId,
        deviceId: _state.deviceId,
        deviceName: _state.deviceName,
        platform: _platform,
        audioOutputs: _getAudioOutputs(),
        activeOutputId: _getActiveOutputId(),
        volume: _getVolume?.call(),
        rttMs: _lastMeasuredRttMs > 0 ? _lastMeasuredRttMs : null,
      );
      _recordClockSample(
        resp.serverNowMs,
        requestStartMs: reqStartMs,
        requestEndMs: _nowMs(),
      );
      if (_disposed ||
          _leavingSession ||
          _boundServerKey != startServerKey ||
          _state.session?.id != sessionId) {
        return null;
      }
      _emit(_state.copyWith(session: resp.session, clearError: true));
      await _applyIncomingSession(resp.session, force: true);
      if (_disposed || _state.session?.id != resp.session.id) return null;
      if (_sseSub == null) {
        _connectSse(resp.session.id);
      }
      if (_heartbeatTimer == null) {
        _startHeartbeat();
      }
      _logger?.info(
        '[sessions] Re-joined pruned device into session ${resp.session.id}',
      );
      return resp.session;
    } catch (e) {
      _logger?.warn('[sessions] Re-join after prune failed: $e');
      if (e is SubsonicException && (e.code == 404 || e.code == 70)) {
        if (!_disposed && _state.session?.id == sessionId) {
          _handleSessionClosed(allowAutoSessionRecovery: true);
        }
      }
      return null;
    } finally {
      _rejoinInFlight = false;
    }
  }

  /// Processes a single incoming SSE event (exposed for unit testing).
  @visibleForTesting
  Future<void> handleSseEvent(SessionSseEvent event) async {
    if (_disposed) return;
    _sseInitialWatchdogTimer?.cancel();
    _sseInitialWatchdogTimer = null;
    _stopFallbackPolling();
    if (!_sseLoggedConnected) {
      _sseLoggedConnected = true;
      _logger?.info('[sessions] SSE connected');
    }
    if (event.serverNowMs > 0) {
      _recordClockSample(event.serverNowMs);
    }
    switch (event.type) {
      case SessionSseEventType.snapshot:
        final sess = event.session;
        if (sess != null) {
          final current = _state.session;
          if (current != null &&
              sess.id == current.id &&
              sess.revision < current.revision) {
            return;
          }
          final forceReconcile = _needsForceReconcile;
          _needsForceReconcile = false;
          _emit(_state.copyWith(session: sess, sseConnected: true, clearError: true));
          final alreadyApplied =
              sess.id == _lastAppliedSessionId &&
              sess.revision <= _lastAppliedRevision;
          final isSoloLocal = _isSoloLocalSession(sess);
          await _applyIncomingSession(
            sess,
            force: isSoloLocal ? false : (forceReconcile || !alreadyApplied),
          );
          _maybeRejoinIfSelfDevicePruned(sess);
        }
      case SessionSseEventType.state:
        final sess = event.session;
        if (sess != null) {
          final current = _state.session;
          if (current != null &&
              sess.id == current.id &&
              sess.revision < current.revision) {
            return;
          }
          final forceReconcile = _needsForceReconcile;
          _needsForceReconcile = false;
          _emit(_state.copyWith(session: sess, sseConnected: true, clearError: true));
          final isSoloLocal = _isSoloLocalSession(sess);
          await _applyIncomingSession(
            sess,
            force: isSoloLocal ? false : forceReconcile,
          );
          _maybeRejoinIfSelfDevicePruned(sess);
        }
      case SessionSseEventType.ping:
        if (!_state.sseConnected) {
          _emit(_state.copyWith(sseConnected: true));
        }
      case SessionSseEventType.closed:
        _handleSessionClosed();
    }
  }

  /// Immediately reconnects the SSE stream and reconciles session state if
  /// disconnected, or unconditionally when [forceReconnect] is true (e.g., on
  /// mobile network interface change or app foreground resume where a TCP
  /// socket may be silently half-open).
  void ensureConnected({bool forceReconnect = false}) {
    if (_disposed) return;
    final sessionId = _state.session?.id;
    if (sessionId == null) {
      if (_canCommunicate && !_leavingSession) {
        final recover = _onRecoverAutoSession;
        if (recover != null) {
          unawaited(recover());
        }
      }
      return;
    }
    if (!forceReconnect && _state.sseConnected && _sseSub != null) return;
    final guestCreds = _state.guestCredentials;
    if (guestCreds != null) {
      if (!_canCommunicateAsGuest) return;
      _disconnectSse();
      _reconnectAttempts = 0;
      _needsForceReconcile = true;
      _openGuestSseAttempt(guestCreds, sessionId);
      unawaited(sendHeartbeat());
      return;
    }
    final client = _getClient();
    if (client == null || !_isOnline()) return;
    _disconnectSse();
    _reconnectAttempts = 0;
    _needsForceReconcile = true;
    _openSseAttempt(client, sessionId);
    unawaited(sendHeartbeat());
  }

  void _connectSse(String sessionId) {
    _disconnectSse();
    if (_disposed) return;
    final guestCreds = _state.guestCredentials;
    if (guestCreds != null) {
      _reconnectAttempts = 0;
      _needsForceReconcile = false;
      _openGuestSseAttempt(guestCreds, sessionId);
      return;
    }
    final client = _getClient();
    if (client == null) return;

    _reconnectAttempts = 0;
    _needsForceReconcile = false;
    _openSseAttempt(client, sessionId);
  }

  void _openGuestSseAttempt(
    GuestSessionCredentials credentials,
    String sessionId,
  ) {
    if (_disposed ||
        _state.session?.id != sessionId ||
        _state.guestCredentials?.guestToken != credentials.guestToken) {
      return;
    }
    unawaited(_sseSub?.cancel().catchError((Object _) {}));
    _sseSub = null;
    _sseLoggedConnected = false;
    _armSseInitialWatchdog(sessionId);
    _sseSub = _openGuestEvents(_guestClient, credentials, _state.deviceId)
        .listen(
          (event) {
            _reconnectAttempts = 0;
            unawaited(handleSseEvent(event));
          },
          onError: (Object err) {
            _logger?.warn('[sessions] Guest SSE error: $err');
            if ((err is SessionSseHttpException &&
                    (err.statusCode == 404 || err.statusCode == 403)) ||
                (err is SubsonicException &&
                    (err.code == 404 ||
                        err.code == 403 ||
                        err.code == 70 ||
                        err.code == 50))) {
              _handleSessionClosed();
              return;
            }
            _scheduleSseReconnect(sessionId);
          },
          onDone: () {
            if (!_disposed && _state.session?.id == sessionId) {
              _scheduleSseReconnect(sessionId);
            }
          },
          cancelOnError: true,
        );
  }

  void _openSseAttempt(SubsonicClient client, String sessionId) {
    if (_disposed || _state.session?.id != sessionId) return;
    unawaited(_sseSub?.cancel().catchError((Object _) {}));
    _sseSub = null;
    _sseLoggedConnected = false;
    _armSseInitialWatchdog(sessionId);
    _sseSub = _openEvents(client, sessionId, _state.deviceId).listen(
      (event) {
        _reconnectAttempts = 0;
        unawaited(handleSseEvent(event));
      },
      onError: (Object err) {
        _logger?.warn('[sessions] SSE error: $err');
        final isNotFound =
            (err is SessionSseHttpException && err.statusCode == 404) ||
            (err is SubsonicException && (err.code == 404 || err.code == 70));
        final isForbidden =
            (err is SessionSseHttpException && err.statusCode == 403) ||
            (err is SubsonicException && (err.code == 403 || err.code == 50));
        if (isNotFound || isForbidden) {
          _handleSessionClosed(allowAutoSessionRecovery: isNotFound);
          return;
        }
        _scheduleSseReconnect(sessionId);
      },
      onDone: () {
        if (!_disposed && _state.session?.id == sessionId) {
          _scheduleSseReconnect(sessionId);
        }
      },
      cancelOnError: true,
    );
  }

  void _scheduleSseReconnect(String sessionId) {
    if (_disposed || _state.session?.id != sessionId) return;
    _needsForceReconcile = true;
    final attempt = _reconnectAttempts;
    _reconnectAttempts++;
    // Only surface a disconnected state after an actual reconnect attempt has
    // failed, so transient proxy/mobile SSE drops heal invisibly.
    if (attempt >= 1 && _state.sseConnected) {
      _emit(_state.copyWith(sseConnected: false));
    }
    _reconnectTimer?.cancel();
    final delayMs = attempt == 0 ? 400 : min(10, 1 << min(attempt, 4)) * 1000;
    _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
      if (_disposed || _state.session?.id != sessionId) return;
      final guestCreds = _state.guestCredentials;
      if (guestCreds != null) {
        if (_canCommunicateAsGuest) {
          _openGuestSseAttempt(guestCreds, sessionId);
        } else {
          _scheduleSseReconnect(sessionId);
        }
        return;
      }
      final client = _getClient();
      if (client != null && _isOnline()) {
        _openSseAttempt(client, sessionId);
      } else {
        _scheduleSseReconnect(sessionId);
      }
    });
  }

  void _armSseInitialWatchdog(String sessionId) {
    _sseInitialWatchdogTimer?.cancel();
    _sseInitialWatchdogTimer = Timer(const Duration(seconds: 6), () {
      if (_disposed || _state.session?.id != sessionId) return;
      if (_sseLoggedConnected) return;
      _logger?.warn(
        '[sessions] SSE snapshot not received within 6s — enabling fallback polling',
      );
      _startFallbackPolling(sessionId);
    });
  }

  void _startFallbackPolling(String sessionId) {
    if (_fallbackPollTimer != null) return;
    _fallbackPollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      if (_disposed || _state.session?.id != sessionId) {
        _stopFallbackPolling();
        return;
      }
      if (_sseLoggedConnected) {
        _stopFallbackPolling();
        return;
      }
      final sess = _state.session;
      if (sess != null &&
          (sess.totalListenerCount > 1 ||
              _state.isRemoteControlling ||
              sess.isFederated ||
              _state.isGuestSession)) {
        unawaited(sendHeartbeat());
      }
    });
  }

  void _stopFallbackPolling() {
    _fallbackPollTimer?.cancel();
    _fallbackPollTimer = null;
  }

  void _disconnectSse() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _sseInitialWatchdogTimer?.cancel();
    _sseInitialWatchdogTimer = null;
    _stopFallbackPolling();
    _sseLoggedConnected = false;
    unawaited(_sseSub?.cancel().catchError((Object _) {}));
    _sseSub = null;
  }

  void _startHeartbeat() {
    _stopHeartbeat();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      unawaited(sendHeartbeat());
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _cancelQuickClockCalibration();
  }

  void _cancelQuickClockCalibration() {
    _clockCalibTimer1?.cancel();
    _clockCalibTimer1 = null;
    _clockCalibTimer2?.cancel();
    _clockCalibTimer2 = null;
  }

  /// Fires two quick warm-connection heartbeats right after joining or enabling
  /// Listen Here in a multi-device session so `serverClockOffsetMs` locks onto
  /// a low-RTT sample (<15ms) instead of a cold TCP/TLS handshake spike.
  void _scheduleQuickClockCalibration(SharedSession session) {
    _cancelQuickClockCalibration();
    if (_disposed) return;
    final isMulti =
        session.activeOutputDevices.length > 1 ||
        session.isFederated ||
        session.remoteDeviceCount > 0;
    if (!isMulti) return;
    final sessionId = session.id;
    _clockCalibTimer1 = Timer(const Duration(milliseconds: 400), () {
      _clockCalibTimer1 = null;
      if (_disposed || _state.session?.id != sessionId) return;
      unawaited(sendHeartbeat());
    });
    _clockCalibTimer2 = Timer(const Duration(milliseconds: 1200), () {
      _clockCalibTimer2 = null;
      if (_disposed || _state.session?.id != sessionId) return;
      unawaited(sendHeartbeat());
    });
  }

  void _handleSessionClosed({bool allowAutoSessionRecovery = false}) {
    final wasGuest = _state.isGuestSession;
    final wasOutputActive = _state.isOutputActive;
    _disconnectSse();
    _stopHeartbeat();
    _lastAppliedRevision = -1;
    _lastAppliedSeekRevision = null;
    _lastAppliedSession = null;
    _lastAppliedSessionId = null;
    _lastAppliedOutputActive = null;
    _lastAppliedPlaybackFingerprint = null;
    _hasUnresolvedTracks = false;
    _pendingApplySession = null;
    _pendingApplyForce = false;
    _needsForceReconcile = false;
    if (wasGuest) {
      _trackCache.clear();
    }
    if (!_disposed) {
      _emit(
        _state.copyWith(
          deviceId: _consumePendingDeviceId(),
          clearSession: true,
          clearGuestCredentials: true,
          sseConnected: false,
        ),
      );
      _onSessionLeft?.call();
      if (allowAutoSessionRecovery &&
          !wasGuest &&
          wasOutputActive &&
          !_leavingSession &&
          _canCommunicate) {
        final recover = _onRecoverAutoSession;
        if (recover != null) {
          unawaited(recover());
        }
      }
    }
  }

  void _recordClockSample(
    int serverNowMs, {
    int? requestStartMs,
    int? requestEndMs,
  }) {
    if (serverNowMs <= 0) return;
    if (requestStartMs != null) {
      final endMs = requestEndMs ?? _nowMs();
      final rttMs = max(0, endMs - requestStartMs);
      final sampleOffset = serverNowMs - (requestStartMs + rttMs ~/ 2);
      _httpClockSamples.add((rttMs: rttMs, offsetMs: sampleOffset));
      if (_httpClockSamples.length > 8) {
        _httpClockSamples.removeAt(0);
      }
      var best = _httpClockSamples.first;
      for (final sample in _httpClockSamples) {
        if (sample.rttMs < best.rttMs) {
          best = sample;
        }
      }
      if (best.rttMs > 0) {
        _lastMeasuredRttMs = best.rttMs;
      } else if (rttMs > 0) {
        _lastMeasuredRttMs = rttMs;
      }
      _hasClockSample = true;
      if (best.offsetMs != _state.serverClockOffsetMs) {
        _emit(_state.copyWith(serverClockOffsetMs: best.offsetMs));
      }
      return;
    }

    // SSE events have no RTT measurement: only seed when no HTTP sample exists,
    // or blend with a very small weight if we only have SSE samples so far.
    if (_httpClockSamples.isNotEmpty) return;
    final sampleOffset = serverNowMs - _nowMs();
    final nextOffset = !_hasClockSample
        ? sampleOffset
        : (_state.serverClockOffsetMs * 0.9 + sampleOffset * 0.1).round();
    _hasClockSample = true;
    if (nextOffset != _state.serverClockOffsetMs) {
      _emit(_state.copyWith(serverClockOffsetMs: nextOffset));
    }
  }

  Future<void> _applyIncomingSession(
    SharedSession session, {
    bool force = false,
  }) async {
    if (_disposed) return;
    if (_isApplyingSession) {
      final pending = _pendingApplySession;
      if (pending == null ||
          pending.id != session.id ||
          session.revision >= pending.revision) {
        _pendingApplySession = session;
      }
      _pendingApplyForce = _pendingApplyForce || force;
      return;
    }

    _isApplyingSession = true;
    SharedSession? current = session;
    bool currentForce = force;
    try {
      while (current != null && !_disposed) {
        final target = current;
        final targetForce = currentForce;
        current = null;
        currentForce = false;

        await _applySessionOnce(target, force: targetForce);

        if (_pendingApplySession != null && !_disposed) {
          current = _pendingApplySession;
          currentForce = _pendingApplyForce;
          _pendingApplySession = null;
          _pendingApplyForce = false;
        }
      }
    } finally {
      _isApplyingSession = false;
    }
  }

  Future<void> _applySessionOnce(
    SharedSession session, {
    required bool force,
  }) async {
    if (_disposed || _state.session?.id != session.id) return;
    final myDev = session.deviceById(_state.deviceId);
    final isOutputActive = myDev?.isOutputActive ?? true;
    final outputModeChanged =
        _lastAppliedOutputActive != null &&
        _lastAppliedOutputActive != isOutputActive;
    final sessionChanged = _lastAppliedSessionId != session.id;

    if (!force &&
        !sessionChanged &&
        !outputModeChanged &&
        session.revision <= _lastAppliedRevision) {
      return;
    }

    if (!force &&
        !sessionChanged &&
        !outputModeChanged &&
        session.lastCommandDeviceId.isNotEmpty &&
        session.lastCommandDeviceId == _state.deviceId) {
      if (session.revision > _lastAppliedRevision) {
        _lastAppliedRevision = session.revision;
      }
      if (_lastAppliedSeekRevision == null ||
          session.seekRevision > _lastAppliedSeekRevision!) {
        _lastAppliedSeekRevision = session.seekRevision;
      }
      _lastAppliedSession = session;
      _lastAppliedPlaybackFingerprint = _playbackFingerprint(session);
      return;
    }

    final fingerprint = _playbackFingerprint(session);
    if (!force &&
        !sessionChanged &&
        !outputModeChanged &&
        !_hasUnresolvedTracks &&
        _lastAppliedPlaybackFingerprint == fingerprint) {
      if (session.revision > _lastAppliedRevision) {
        _lastAppliedRevision = session.revision;
      }
      return;
    }

    final resolvedTracks = await _resolveTracks(
      session.queue,
      priorityIndex: session.currentIndex,
      sessionIdForBgRefresh: session.id,
    );
    if (_disposed || _state.session?.id != session.id) return;

    // If a newer revision for the same session arrived while resolving tracks,
    // skip applying this stale snapshot so the outer loop applies the latest.
    final pending = _pendingApplySession;
    if (pending != null &&
        pending.id == session.id &&
        pending.revision > session.revision) {
      return;
    }

    final serverNowMs = _state.estimatedServerNowMs(_nowMs());
    final isInitialJoin =
        sessionChanged || (outputModeChanged && isOutputActive);
    var isExplicitSeek =
        !sessionChanged &&
        _lastAppliedSeekRevision != null &&
        session.seekRevision > _lastAppliedSeekRevision!;
    if (!isExplicitSeek &&
        !sessionChanged &&
        _lastAppliedSession != null &&
        _lastAppliedSession!.id == session.id &&
        _lastAppliedSession!.currentIndex == session.currentIndex &&
        _lastAppliedSession!.currentTrackId == session.currentTrackId &&
        _lastAppliedSession!.playing &&
        session.playing &&
        session.lastCommandDeviceId != _state.deviceId) {
      final prevServerPos = _lastAppliedSession!.livePositionMs(serverNowMs);
      final nextServerPos = session.livePositionMs(serverNowMs);
      final isLegacyServer =
          session.seekRevision == 0 && (_lastAppliedSeekRevision ?? 0) == 0;
      // Same-track restart (e.g. Repeat-One/Repeat-All loop or jump/next/prev
      // to same index on an older server that did not bump seekRevision).
      final jumpedBackToTrackStart =
          nextServerPos <= 2500 && prevServerPos - nextServerPos > 3000;
      if (jumpedBackToTrackStart ||
          (isLegacyServer &&
              session.lastCommandDeviceId.isNotEmpty &&
              (nextServerPos - prevServerPos).abs() > 1500)) {
        isExplicitSeek = true;
      }
    }

    _lastAppliedSessionId = session.id;
    _lastAppliedRevision = session.revision;
    _lastAppliedSeekRevision = session.seekRevision;
    _lastAppliedSession = session;
    _lastAppliedOutputActive = isOutputActive;
    _lastAppliedPlaybackFingerprint = fingerprint;

    final cb = _onApplyRemoteSession;
    if (cb != null) {
      if (session.totalListenerCount > 1 || !isOutputActive) {
        final actor = session.lastCommandDeviceId.isEmpty
            ? 'server'
            : session.lastCommandDeviceId.substring(
                0,
                min(8, session.lastCommandDeviceId.length),
              );
        _logger?.info(
          '[sessions] Applied rev=${session.revision} '
          '(playing=${session.playing}, idx=${session.currentIndex}, '
          'pos=${session.positionMs}ms, outputActive=$isOutputActive, by=$actor)',
        );
      }
      await cb(
        session,
        resolvedTracks,
        estimatedServerNowMs: serverNowMs,
        isOutputActive: isOutputActive,
        myDevice: myDev,
        primaryRemoteOutput: _state.primaryRemoteOutputDevice,
        isExplicitSeek: isExplicitSeek,
        isInitialJoin: isInitialJoin,
      );
    }
  }

  Future<List<Track>> _resolveTracks(
    List<String> trackIds, {
    int? priorityIndex,
    String? sessionIdForBgRefresh,
  }) async {
    if (trackIds.isEmpty) {
      _hasUnresolvedTracks = false;
      return const [];
    }
    final missing = <String>[];
    final seenMissing = <String>{};
    if (priorityIndex != null &&
        priorityIndex >= 0 &&
        priorityIndex < trackIds.length) {
      final curId = trackIds[priorityIndex];
      if (!_trackCache.containsKey(curId) && seenMissing.add(curId)) {
        missing.add(curId);
      }
      for (var delta = 1; delta <= 4; delta++) {
        final nextIdx = priorityIndex + delta;
        if (nextIdx < trackIds.length) {
          final id = trackIds[nextIdx];
          if (!_trackCache.containsKey(id) && seenMissing.add(id)) {
            missing.add(id);
          }
        }
      }
    }
    for (final id in trackIds) {
      if (!_trackCache.containsKey(id) && seenMissing.add(id)) {
        missing.add(id);
      }
    }

    final guestCreds = _state.guestCredentials;
    final client = _getClient();
    const batchSize = 6;
    if (missing.isNotEmpty && (guestCreds != null || client != null)) {
      if (priorityIndex != null && missing.length > batchSize) {
        // Fast-start: resolve the active track + immediate up-next tracks in a
        // single batch so Join / Listen Here starts immediately, then resolve
        // the rest of a long queue in the background.
        final immediate = missing.sublist(0, batchSize);
        final deferred = missing.sublist(batchSize);
        await _fetchTrackBatch(immediate, guestCreds: guestCreds, client: client);
        unawaited(
          _resolveDeferredTracksInBackground(
            deferred,
            sessionId: sessionIdForBgRefresh,
            guestCreds: guestCreds,
            client: client,
          ),
        );
      } else {
        for (var i = 0; i < missing.length; i += batchSize) {
          final end = min(i + batchSize, missing.length);
          await _fetchTrackBatch(
            missing.sublist(i, end),
            guestCreds: guestCreds,
            client: client,
          );
        }
      }
    }

    var anyUnresolved = false;
    final out = <Track>[
      for (final id in trackIds)
        if (_trackCache.containsKey(id))
          _trackCache[id]!
        else
          () {
            anyUnresolved = true;
            return Track(id: id, title: 'Unknown Track');
          }(),
    ];
    _hasUnresolvedTracks = anyUnresolved;
    return out;
  }

  Future<void> _fetchTrackBatch(
    List<String> batch, {
    required GuestSessionCredentials? guestCreds,
    required SubsonicClient? client,
  }) async {
    await Future.wait(
      batch.map((id) async {
        try {
          final track = guestCreds != null
              ? await _guestClient.getGuestTrack(
                  credentials: guestCreds,
                  trackId: id,
                )
              : await client!.getSong(id);
          _trackCache[id] = track;
        } catch (_) {
          // Keep placeholder fallback below.
        }
      }),
    );
  }

  Future<void> _resolveDeferredTracksInBackground(
    List<String> deferred, {
    required String? sessionId,
    required GuestSessionCredentials? guestCreds,
    required SubsonicClient? client,
  }) async {
    const batchSize = 6;
    var resolvedAny = false;
    for (var i = 0; i < deferred.length; i += batchSize) {
      if (_disposed) return;
      if (sessionId != null && _state.session?.id != sessionId) return;
      final end = min(i + batchSize, deferred.length);
      final batch = [
        for (final id in deferred.sublist(i, end))
          if (!_trackCache.containsKey(id)) id,
      ];
      if (batch.isEmpty) continue;
      await _fetchTrackBatch(batch, guestCreds: guestCreds, client: client);
      for (final id in batch) {
        if (_trackCache.containsKey(id)) {
          resolvedAny = true;
        }
      }
    }
    if (_disposed || !resolvedAny || sessionId == null) return;
    final live = _state.session;
    if (live != null && live.id == sessionId && _hasUnresolvedTracks) {
      await _applyIncomingSession(live, force: true);
    }
  }

  String _friendlyError(Object err) {
    if (err is SubsonicException) {
      if (err.code == 404 || err.code == 70) return _l10n.coreBSessionErrNotFound;
      if (err.code == 403 || err.code == 50) {
        if (err.message.trim().isNotEmpty) return err.message.trim();
        return _state.isInSession
            ? _l10n.coreBSessionErrNoControlPermission
            : _l10n.coreBSessionErrPrivateOrUnavailable;
      }
      return err.message;
    }
    return err.toString();
  }

  void _emit(SharedSessionState next) {
    if (_disposed) return;
    _state = next;
    if (!_stateCtrl.isClosed) {
      _stateCtrl.add(next);
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _disconnectSse();
    _stopHeartbeat();
    if (_ownsGuestClient) {
      _guestClient.close();
    }
    _pendingApplySession = null;
    _pendingApplyForce = false;
    _onApplyRemoteSession = null;
    _onSessionLeft = null;
    _onRecoverAutoSession = null;
    unawaited(_stateCtrl.close());
  }
}
