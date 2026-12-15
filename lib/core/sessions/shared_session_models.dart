import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Audio output endpoint reported by a device in a shared listening session.
@immutable
class SessionAudioOutput {
  const SessionAudioOutput({
    required this.id,
    required this.name,
    this.isDefault = false,
  });

  final String id;
  final String name;
  final bool isDefault;

  factory SessionAudioOutput.fromJson(Map<String, dynamic> json) =>
      SessionAudioOutput(
        id: _asString(json['id']),
        name: _asString(json['name']),
        isDefault: json['isDefault'] == true,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'isDefault': isDefault,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SessionAudioOutput &&
          other.id == id &&
          other.name == name &&
          other.isDefault == isDefault;

  @override
  int get hashCode => Object.hash(id, name, isDefault);
}

/// Device participating in an Onzoku shared listening session.
@immutable
class SessionDevice {
  const SessionDevice({
    required this.deviceId,
    required this.name,
    this.platform = '',
    this.username = '',
    this.isGuest = false,
    this.audioOutputs = const [],
    this.activeOutputId = '',
    this.isOutputActive = false,
    this.volume = 1.0,
    this.lastSeenMs = 0,
  });

  final String deviceId;
  final String name;
  final String platform;
  final String username;
  final bool isGuest;
  final List<SessionAudioOutput> audioOutputs;
  final String activeOutputId;
  final bool isOutputActive;
  final double volume;
  final int lastSeenMs;

  factory SessionDevice.fromJson(Map<String, dynamic> json) {
    final rawOutputs = json['audioOutputs'] as List<dynamic>? ?? const [];
    return SessionDevice(
      deviceId: _asString(json['deviceId']),
      name: _asString(json['name']),
      platform: _asString(json['platform']),
      username: _asString(json['username']),
      isGuest: json['isGuest'] == true,
      audioOutputs: rawOutputs
          .whereType<Map<String, dynamic>>()
          .map(SessionAudioOutput.fromJson)
          .toList(growable: false),
      activeOutputId: _asString(json['activeOutputId']),
      isOutputActive: json['isOutputActive'] == true,
      volume: _asDouble(json['volume'], fallback: 1.0).clamp(0.0, 1.0),
      lastSeenMs: _asInt(json['lastSeenMs']),
    );
  }

  Map<String, dynamic> toJson() => {
    'deviceId': deviceId,
    'name': name,
    'platform': platform,
    'username': username,
    'isGuest': isGuest,
    'audioOutputs': [for (final o in audioOutputs) o.toJson()],
    'activeOutputId': activeOutputId,
    'isOutputActive': isOutputActive,
    'volume': volume,
    'lastSeenMs': lastSeenMs,
  };

  SessionDevice copyWith({
    String? deviceId,
    String? name,
    String? platform,
    String? username,
    bool? isGuest,
    List<SessionAudioOutput>? audioOutputs,
    String? activeOutputId,
    bool? isOutputActive,
    double? volume,
    int? lastSeenMs,
  }) => SessionDevice(
    deviceId: deviceId ?? this.deviceId,
    name: name ?? this.name,
    platform: platform ?? this.platform,
    username: username ?? this.username,
    isGuest: isGuest ?? this.isGuest,
    audioOutputs: audioOutputs ?? this.audioOutputs,
    activeOutputId: activeOutputId ?? this.activeOutputId,
    isOutputActive: isOutputActive ?? this.isOutputActive,
    volume: volume ?? this.volume,
    lastSeenMs: lastSeenMs ?? this.lastSeenMs,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SessionDevice) return false;
    return other.deviceId == deviceId &&
        other.name == name &&
        other.platform == platform &&
        other.username == username &&
        other.isGuest == isGuest &&
        other.activeOutputId == activeOutputId &&
        other.isOutputActive == isOutputActive &&
        other.volume == volume &&
        other.lastSeenMs == lastSeenMs &&
        listEquals(other.audioOutputs, audioOutputs);
  }

  @override
  int get hashCode => Object.hash(
    deviceId,
    name,
    platform,
    username,
    isGuest,
    Object.hashAll(audioOutputs),
    activeOutputId,
    isOutputActive,
    volume,
    lastSeenMs,
  );
}

/// Permission level granted to other users who join a shared listening session.
enum SessionGuestAccess {
  listenOnly('listen', 'Listen only'),
  control('control', 'Control'),
  fullQueue('queue', 'Full queue');

  const SessionGuestAccess(this.wireValue, this.label);
  final String wireValue;
  final String label;

  static SessionGuestAccess fromWire(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'control':
        return SessionGuestAccess.control;
      case 'queue':
      case 'full':
      case 'full_queue':
      case 'fullqueue':
        return SessionGuestAccess.fullQueue;
      case 'listen':
      case 'listen_only':
      case 'listenonly':
      default:
        return SessionGuestAccess.listenOnly;
    }
  }
}

/// Parses a user-entered session join input into a normalized `(code, remoteServer)` pair.
///
/// Accepts either a plain join code (`"K7M9P2"`) or a federated code with a
/// remote server (`"K7M9P2@https://music.friend.com"` or `"K7M9P2@music.friend.com"`).
({String code, String? remoteServer}) parseJoinCodeInput(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) {
    return (code: '', remoteServer: null);
  }
  final atIdx = trimmed.indexOf('@');
  if (atIdx < 0) {
    return (code: trimmed.toUpperCase(), remoteServer: null);
  }
  final code = trimmed.substring(0, atIdx).trim().toUpperCase();
  var server = trimmed.substring(atIdx + 1).trim();
  if (server.isEmpty) {
    return (code: code, remoteServer: null);
  }
  if (!server.contains('://')) {
    server = 'https://$server';
  }
  while (server.endsWith('/')) {
    server = server.substring(0, server.length - 1);
  }
  return (code: code, remoteServer: server);
}

/// Synchronized playback, queue, and device state for an Onzoku listening session.
@immutable
class SharedSession {
  const SharedSession({
    required this.id,
    required this.name,
    required this.ownerUsername,
    required this.joinCode,
    this.allowOthers = false,
    this.showInDiscordRpc = false,
    this.guestAccess = SessionGuestAccess.listenOnly,
    this.revision = 0,
    this.queue = const [],
    this.currentIndex = 0,
    this.playing = false,
    this.positionMs = 0,
    this.positionUpdatedAtMs = 0,
    this.startAtMs = 0,
    this.seekRevision = 0,
    this.shuffle = false,
    this.repeatMode = 'off',
    this.devices = const [],
    this.createdAtMs = 0,
    this.updatedAtMs = 0,
    this.remoteServer = '',
    this.isFederated = false,
    this.remoteDeviceCount = 0,
    this.lastCommandDeviceId = '',
    this.publicUrl = '',
  });

  final String id;
  final String name;
  final String ownerUsername;
  final String joinCode;
  final bool allowOthers;
  final bool showInDiscordRpc;
  final SessionGuestAccess guestAccess;
  final int revision;
  final List<String> queue;
  final int currentIndex;
  final bool playing;
  final int positionMs;
  final int positionUpdatedAtMs;
  final int startAtMs;
  final int seekRevision;
  final bool shuffle;
  final String repeatMode;
  final List<SessionDevice> devices;
  final int createdAtMs;
  final int updatedAtMs;
  final String remoteServer;
  final bool isFederated;
  final int remoteDeviceCount;
  final String lastCommandDeviceId;
  final String publicUrl;

  /// Total active listeners across local devices and (when federated) remote host devices.
  int get totalListenerCount =>
      devices.length + (isFederated ? remoteDeviceCount : 0);

  /// Parsed host (and non-default port) of [remoteServer], or `null` when absent.
  String? get remoteServerHost {
    final host = remoteHost;
    return host.isEmpty ? null : host;
  }

  /// Human-readable host (and non-default port) of [remoteServer] for UI subtitles.
  String get remoteHost {
    final trimmed = remoteServer.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
    }
    return trimmed;
  }

  String? get currentTrackId =>
      currentIndex >= 0 && currentIndex < queue.length
          ? queue[currentIndex]
          : null;

  SessionDevice? deviceById(String deviceId) {
    for (final d in devices) {
      if (d.deviceId == deviceId) return d;
    }
    return null;
  }

  List<SessionDevice> get activeOutputDevices =>
      devices.where((d) => d.isOutputActive).toList(growable: false);

  /// Computes the effective playback position at [estimatedServerNowMs] (UTC unix ms),
  /// matching Onzoku's `SharedSession.LivePositionMs`.
  int livePositionMs(int estimatedServerNowMs) {
    if (!playing) {
      return positionMs < 0 ? 0 : positionMs;
    }
    if (startAtMs > 0 && estimatedServerNowMs < startAtMs) {
      return positionMs < 0 ? 0 : positionMs;
    }
    final anchor = startAtMs > 0 ? startAtMs : positionUpdatedAtMs;
    if (anchor <= 0) {
      return positionMs < 0 ? 0 : positionMs;
    }
    final elapsed = estimatedServerNowMs - anchor;
    final clampedElapsed = elapsed < 0 ? 0 : elapsed;
    final pos = positionMs + clampedElapsed;
    return pos < 0 ? 0 : pos;
  }

  /// Computes the projected playback position at [nowMs] (UTC unix ms, defaults to now).
  int projectedPositionMs({int? nowMs}) =>
      livePositionMs(nowMs ?? DateTime.now().toUtc().millisecondsSinceEpoch);

  factory SharedSession.fromJson(Map<String, dynamic> json) {
    final rawQueue = json['queue'] as List<dynamic>? ?? const [];
    final rawDevices = json['devices'] as List<dynamic>? ?? const [];
    return SharedSession(
      id: _asString(json['id']),
      name: _asString(json['name']),
      ownerUsername: _asString(json['ownerUsername']),
      joinCode: _asString(json['joinCode']),
      allowOthers: json['allowOthers'] == true,
      showInDiscordRpc: json['showInDiscordRpc'] == true,
      guestAccess: SessionGuestAccess.fromWire(_asString(json['guestAccess'])),
      revision: _asInt(json['revision']),
      queue: rawQueue
          .map(_asString)
          .where((id) => id.isNotEmpty)
          .toList(growable: false),
      currentIndex: _asInt(json['currentIndex']),
      playing: json['playing'] == true,
      positionMs: _asInt(json['positionMs']),
      positionUpdatedAtMs: _asInt(json['positionUpdatedAtMs']),
      startAtMs: _asInt(json['startAtMs']),
      seekRevision: _asInt(json['seekRevision']),
      shuffle: json['shuffle'] == true,
      repeatMode: _asString(json['repeatMode']).isEmpty
          ? 'off'
          : _asString(json['repeatMode']),
      devices: rawDevices
          .whereType<Map<String, dynamic>>()
          .map(SessionDevice.fromJson)
          .toList(growable: false),
      createdAtMs: _asInt(json['createdAtMs']),
      updatedAtMs: _asInt(json['updatedAtMs']),
      remoteServer: _asString(json['remoteServer']),
      isFederated: json['isFederated'] == true,
      remoteDeviceCount: _asInt(json['remoteDeviceCount']),
      lastCommandDeviceId: _asString(json['lastCommandDeviceId']),
      publicUrl: json['publicUrl'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'ownerUsername': ownerUsername,
    'joinCode': joinCode,
    'allowOthers': allowOthers,
    'showInDiscordRpc': showInDiscordRpc,
    'guestAccess': guestAccess.wireValue,
    'revision': revision,
    'queue': queue,
    'currentIndex': currentIndex,
    'playing': playing,
    'positionMs': positionMs,
    'positionUpdatedAtMs': positionUpdatedAtMs,
    'startAtMs': startAtMs,
    'seekRevision': seekRevision,
    'shuffle': shuffle,
    'repeatMode': repeatMode,
    'devices': [for (final d in devices) d.toJson()],
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
    'remoteServer': remoteServer,
    'isFederated': isFederated,
    'remoteDeviceCount': remoteDeviceCount,
    'lastCommandDeviceId': lastCommandDeviceId,
    'publicUrl': publicUrl,
  };

  SharedSession copyWith({
    String? id,
    String? name,
    String? ownerUsername,
    String? joinCode,
    bool? allowOthers,
    bool? showInDiscordRpc,
    SessionGuestAccess? guestAccess,
    int? revision,
    List<String>? queue,
    int? currentIndex,
    bool? playing,
    int? positionMs,
    int? positionUpdatedAtMs,
    int? startAtMs,
    int? seekRevision,
    bool? shuffle,
    String? repeatMode,
    List<SessionDevice>? devices,
    int? createdAtMs,
    int? updatedAtMs,
    String? remoteServer,
    bool? isFederated,
    int? remoteDeviceCount,
    String? lastCommandDeviceId,
    String? publicUrl,
  }) => SharedSession(
    id: id ?? this.id,
    name: name ?? this.name,
    ownerUsername: ownerUsername ?? this.ownerUsername,
    joinCode: joinCode ?? this.joinCode,
    allowOthers: allowOthers ?? this.allowOthers,
    showInDiscordRpc: showInDiscordRpc ?? this.showInDiscordRpc,
    guestAccess: guestAccess ?? this.guestAccess,
    revision: revision ?? this.revision,
    queue: queue ?? this.queue,
    currentIndex: currentIndex ?? this.currentIndex,
    playing: playing ?? this.playing,
    positionMs: positionMs ?? this.positionMs,
    positionUpdatedAtMs: positionUpdatedAtMs ?? this.positionUpdatedAtMs,
    startAtMs: startAtMs ?? this.startAtMs,
    seekRevision: seekRevision ?? this.seekRevision,
    shuffle: shuffle ?? this.shuffle,
    repeatMode: repeatMode ?? this.repeatMode,
    devices: devices ?? this.devices,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    remoteServer: remoteServer ?? this.remoteServer,
    isFederated: isFederated ?? this.isFederated,
    remoteDeviceCount: remoteDeviceCount ?? this.remoteDeviceCount,
    lastCommandDeviceId: lastCommandDeviceId ?? this.lastCommandDeviceId,
    publicUrl: publicUrl ?? this.publicUrl,
  );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! SharedSession) return false;
    return other.id == id &&
        other.name == name &&
        other.ownerUsername == ownerUsername &&
        other.joinCode == joinCode &&
        other.allowOthers == allowOthers &&
        other.showInDiscordRpc == showInDiscordRpc &&
        other.guestAccess == guestAccess &&
        other.revision == revision &&
        other.currentIndex == currentIndex &&
        other.playing == playing &&
        other.positionMs == positionMs &&
        other.positionUpdatedAtMs == positionUpdatedAtMs &&
        other.startAtMs == startAtMs &&
        other.seekRevision == seekRevision &&
        other.shuffle == shuffle &&
        other.repeatMode == repeatMode &&
        other.createdAtMs == createdAtMs &&
        other.updatedAtMs == updatedAtMs &&
        other.remoteServer == remoteServer &&
        other.isFederated == isFederated &&
        other.remoteDeviceCount == remoteDeviceCount &&
        other.lastCommandDeviceId == lastCommandDeviceId &&
        other.publicUrl == publicUrl &&
        listEquals(other.queue, queue) &&
        listEquals(other.devices, devices);
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    name,
    ownerUsername,
    joinCode,
    allowOthers,
    showInDiscordRpc,
    guestAccess,
    revision,
    Object.hashAll(queue),
    currentIndex,
    playing,
    positionMs,
    positionUpdatedAtMs,
    startAtMs,
    seekRevision,
    shuffle,
    repeatMode,
    Object.hashAll(devices),
    createdAtMs,
    updatedAtMs,
    remoteServer,
    isFederated,
    remoteDeviceCount,
    lastCommandDeviceId,
    publicUrl,
  ]);
}

/// Response from `GET /rest/onzoku/sessions`.
@immutable
class SessionListResponse {
  const SessionListResponse({
    required this.sessions,
    required this.serverNowMs,
  });

  final List<SharedSession> sessions;
  final int serverNowMs;

  factory SessionListResponse.fromJson(Map<String, dynamic> json) {
    final raw = json['sessions'] as List<dynamic>? ?? const [];
    return SessionListResponse(
      sessions: raw
          .whereType<Map<String, dynamic>>()
          .map(SharedSession.fromJson)
          .toList(growable: false),
      serverNowMs: _asInt(json['serverNowMs']),
    );
  }
}

/// Response from create / join / command endpoints.
@immutable
class SessionResponse {
  const SessionResponse({
    required this.session,
    required this.serverNowMs,
  });

  final SharedSession session;
  final int serverNowMs;

  factory SessionResponse.fromJson(Map<String, dynamic> json) {
    final sessMap = json['session'] as Map<String, dynamic>? ?? const {};
    return SessionResponse(
      session: SharedSession.fromJson(sessMap),
      serverNowMs: _asInt(json['serverNowMs']),
    );
  }
}

/// Ephemeral in-memory credentials for Temporary Guest Listen-Along Mode.
/// Never persisted as a permanent server in `AppDatabase`.
@immutable
class GuestSessionCredentials {
  const GuestSessionCredentials({
    required this.serverUrl,
    required this.sessionId,
    required this.joinCode,
    required this.guestToken,
    this.displayName = '',
  });

  final String serverUrl;
  final String sessionId;
  final String joinCode;
  final String guestToken;
  final String displayName;

  /// Human-readable host (and non-default port) of [serverUrl].
  String get serverHost {
    final trimmed = serverUrl.trim();
    if (trimmed.isEmpty) return '';
    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.host.isNotEmpty) {
      return uri.hasPort ? '${uri.host}:${uri.port}' : uri.host;
    }
    return trimmed;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GuestSessionCredentials &&
          other.serverUrl == serverUrl &&
          other.sessionId == sessionId &&
          other.joinCode == joinCode &&
          other.guestToken == guestToken &&
          other.displayName == displayName;

  @override
  int get hashCode =>
      Object.hash(serverUrl, sessionId, joinCode, guestToken, displayName);
}

/// Response from `POST /rest/onzoku/sessions/guest/join`.
@immutable
class GuestSessionJoinResponse {
  const GuestSessionJoinResponse({
    required this.session,
    required this.guestToken,
    required this.serverNowMs,
  });

  final SharedSession session;
  final String guestToken;
  final int serverNowMs;

  factory GuestSessionJoinResponse.fromJson(Map<String, dynamic> json) {
    final sessMap = json['session'] as Map<String, dynamic>? ?? const {};
    return GuestSessionJoinResponse(
      session: SharedSession.fromJson(sessMap),
      guestToken: _asString(json['guestToken']),
      serverNowMs: _asInt(json['serverNowMs']),
    );
  }
}

/// Response from `POST /rest/onzoku/sessions/leave`.
@immutable
class SessionLeaveResponse {
  const SessionLeaveResponse({
    required this.ok,
    required this.deleted,
    required this.serverNowMs,
    this.session,
  });

  final bool ok;
  final bool deleted;
  final int serverNowMs;
  final SharedSession? session;

  factory SessionLeaveResponse.fromJson(Map<String, dynamic> json) {
    final sessMap = json['session'] as Map<String, dynamic>?;
    return SessionLeaveResponse(
      ok: json['ok'] != false,
      deleted: json['deleted'] == true,
      serverNowMs: _asInt(json['serverNowMs']),
      session: sessMap == null ? null : SharedSession.fromJson(sessMap),
    );
  }
}

/// Event types emitted by `GET /rest/onzoku/sessions/events`.
enum SessionSseEventType { snapshot, state, ping, closed }

/// Parsed SSE frame from `/rest/onzoku/sessions/events`.
@immutable
class SessionSseEvent {
  const SessionSseEvent({
    required this.type,
    required this.serverNowMs,
    this.session,
    this.sessionId,
  });

  final SessionSseEventType type;
  final int serverNowMs;
  final SharedSession? session;
  final String? sessionId;

  /// Parses an SSE event name + JSON data payload into a [SessionSseEvent], or
  /// returns `null` for unknown/malformed frames.
  static SessionSseEvent? parse(String eventName, String rawData) {
    final trimmedEvent = eventName.trim().toLowerCase();
    final trimmedData = rawData.trim();
    if (trimmedEvent.isEmpty || trimmedData.isEmpty) return null;

    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(trimmedData);
      if (decoded is! Map<String, dynamic>) return null;
      payload = decoded;
    } on FormatException {
      return null;
    }

    final serverNowMs = _asInt(payload['serverNowMs']);
    switch (trimmedEvent) {
      case 'snapshot':
        final sess = payload['session'];
        if (sess is! Map<String, dynamic>) return null;
        return SessionSseEvent(
          type: SessionSseEventType.snapshot,
          serverNowMs: serverNowMs,
          session: SharedSession.fromJson(sess),
        );
      case 'state':
        final sess = payload['session'];
        if (sess is! Map<String, dynamic>) return null;
        return SessionSseEvent(
          type: SessionSseEventType.state,
          serverNowMs: serverNowMs,
          session: SharedSession.fromJson(sess),
        );
      case 'ping':
        return SessionSseEvent(
          type: SessionSseEventType.ping,
          serverNowMs: serverNowMs,
        );
      case 'closed':
        return SessionSseEvent(
          type: SessionSseEventType.closed,
          serverNowMs: serverNowMs,
          sessionId: _asString(payload['sessionId']),
        );
      default:
        return null;
    }
  }
}

/// Transforms a stream of UTF-8 text lines from an SSE response into parsed
/// [SessionSseEvent] frames.
Stream<SessionSseEvent> parseSessionSseLineStream(Stream<String> lines) async* {
  var currentEvent = '';
  final dataLines = <String>[];

  await for (final rawLine in lines) {
    final line = rawLine.endsWith('\r')
        ? rawLine.substring(0, rawLine.length - 1)
        : rawLine;
    if (line.isEmpty) {
      if (currentEvent.isNotEmpty && dataLines.isNotEmpty) {
        final parsed = SessionSseEvent.parse(
          currentEvent,
          dataLines.join('\n'),
        );
        if (parsed != null) yield parsed;
      }
      currentEvent = '';
      dataLines.clear();
      continue;
    }
    if (line.startsWith(':')) {
      // SSE comment line
      continue;
    }
    if (line.startsWith('event:')) {
      currentEvent = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      final value = line.substring(5);
      dataLines.add(value.startsWith(' ') ? value.substring(1) : value);
    }
  }

  // Flush trailing frame if stream closed without trailing blank line.
  if (currentEvent.isNotEmpty && dataLines.isNotEmpty) {
    final parsed = SessionSseEvent.parse(currentEvent, dataLines.join('\n'));
    if (parsed != null) yield parsed;
  }
}

String _asString(Object? v) => v == null ? '' : v.toString();

int _asInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? 0;
  return 0;
}

double _asDouble(Object? v, {double fallback = 0.0}) {
  if (v is double) return v;
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? fallback;
  return fallback;
}
