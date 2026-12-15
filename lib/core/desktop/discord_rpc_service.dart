import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:kikite/core/logging/app_logger.dart';

import '../api/subsonic_models.dart';
import 'discord_pipe_stub.dart'
    if (dart.library.ffi) 'discord_pipe_windows.dart';

void _logDiscordDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[discord-rpc] $message'));
  }
}

void _logDiscordWarn(String message) {
  debugPrint(AppLogger.redactText('[discord-rpc] WARN $message'));
}

/// Preferred cover art source priority for Discord Rich Presence.
enum DiscordImagePriority {
  server('server', 'Public server cover'),
  musicbrainz('musicbrainz', 'MBZ + CAA'),
  none('none', 'Off');

  const DiscordImagePriority(this.id, this.label);

  final String id;
  final String label;

  static DiscordImagePriority fromId(String? id) {
    for (final v in values) {
      if (v.id == id) return v;
    }
    return DiscordImagePriority.server;
  }
}

/// User configuration for Discord Rich Presence.
@immutable
class DiscordRpcConfig {
  const DiscordRpcConfig({
    this.enabled = false,
    this.showWhenPaused = true,
    this.displayType = 0,
    this.clientId = defaultClientId,
    this.activityType = 2,
    this.showTimestamps = true,
    this.imagePriority = DiscordImagePriority.server,
  });

  static const String defaultClientId = '797506661857099858';

  final bool enabled;
  final bool showWhenPaused;
  final int displayType;
  final String clientId;
  final int activityType;
  final bool showTimestamps;
  final DiscordImagePriority imagePriority;

  String get effectiveClientId =>
      clientId.trim().isEmpty ? defaultClientId : clientId.trim();

  @override
  bool operator ==(Object other) =>
      other is DiscordRpcConfig &&
      other.enabled == enabled &&
      other.showWhenPaused == showWhenPaused &&
      other.displayType == displayType &&
      other.clientId == clientId &&
      other.activityType == activityType &&
      other.showTimestamps == showTimestamps &&
      other.imagePriority == imagePriority;

  @override
  int get hashCode => Object.hash(
    enabled,
    showWhenPaused,
    displayType,
    clientId,
    activityType,
    showTimestamps,
    imagePriority,
  );
}

/// Active listening session metadata attached to Discord Rich Presence.
@immutable
class DiscordSessionInfo {
  const DiscordSessionInfo({
    required this.sessionId,
    required this.listenerCount,
    this.isFederated = false,
    this.showInDiscordRpc = false,
    this.inviteUrl,
    this.remoteServerHost,
  });

  final String sessionId;
  final int listenerCount;
  final bool isFederated;
  final bool showInDiscordRpc;
  final String? inviteUrl;
  final String? remoteServerHost;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DiscordSessionInfo &&
          other.sessionId == sessionId &&
          other.listenerCount == listenerCount &&
          other.isFederated == isFederated &&
          other.showInDiscordRpc == showInDiscordRpc &&
          other.inviteUrl == inviteUrl &&
          other.remoteServerHost == remoteServerHost;

  @override
  int get hashCode => Object.hash(
    sessionId,
    listenerCount,
    isFederated,
    showInDiscordRpc,
    inviteUrl,
    remoteServerHost,
  );
}

/// Decoded Discord IPC packet `(op, payload)`.
@immutable
class DiscordIpcPacket {
  const DiscordIpcPacket({required this.op, required this.payload});

  final int op;
  final Map<String, dynamic> payload;
}

/// Encodes a single Discord IPC binary frame: `[u32le op][u32le len][utf8 json]`.
Uint8List encodeDiscordIpcPacket(int op, Map<String, dynamic> payload) {
  final bodyBytes = utf8.encode(jsonEncode(payload));
  final header = ByteData(8)
    ..setUint32(0, op, Endian.little)
    ..setUint32(4, bodyBytes.length, Endian.little);
  final out = Uint8List(8 + bodyBytes.length);
  out.setRange(0, 8, header.buffer.asUint8List());
  out.setRange(8, out.length, bodyBytes);
  return out;
}

({List<DiscordIpcPacket> packets, Uint8List remainder}) decodeDiscordIpcPackets(
  Uint8List buffer,
) {
  final packets = <DiscordIpcPacket>[];
  var offset = 0;
  while (buffer.length - offset >= 8) {
    final header = ByteData.sublistView(buffer, offset, offset + 8);
    final op = header.getUint32(0, Endian.little);
    final len = header.getUint32(4, Endian.little);
    if (len > 1024 * 1024 || buffer.length - offset < 8 + len) {
      break;
    }
    final jsonBytes = buffer.sublist(offset + 8, offset + 8 + len);
    try {
      final decoded = jsonDecode(utf8.decode(jsonBytes));
      if (decoded is Map<String, dynamic>) {
        packets.add(DiscordIpcPacket(op: op, payload: decoded));
      }
    } catch (e) {
      _logDiscordWarn('Failed to decode Discord IPC packet (op=$op): $e');
    }
    offset += 8 + len;
  }
  return (
    packets: packets,
    remainder: Uint8List.fromList(buffer.sublist(offset)),
  );
}

/// Transport abstraction for local Discord IPC (Unix socket or Windows named pipe).
abstract class DiscordIpcTransport {
  Stream<Uint8List> get stream;
  Future<void> write(Uint8List bytes);
  Future<void> close();
}

class _UnixSocketTransport implements DiscordIpcTransport {
  _UnixSocketTransport(this._socket);

  final Socket _socket;

  @override
  Stream<Uint8List> get stream => _socket;

  @override
  Future<void> write(Uint8List bytes) async {
    _socket.add(bytes);
    await _socket.flush();
  }

  @override
  Future<void> close() => _socket.close();
}

class _WindowsPipeTransport implements DiscordIpcTransport {
  _WindowsPipeTransport(this._pipe) {
    _pollTimer = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => _poll(),
    );
  }

  final WindowsDiscordPipe _pipe;
  final StreamController<Uint8List> _controller = StreamController<Uint8List>();
  Timer? _pollTimer;
  bool _closed = false;

  @override
  Stream<Uint8List> get stream => _controller.stream;

  void _poll() {
    if (_closed) return;
    final data = _pipe.readAvailable();
    if (data == null) {
      unawaited(close());
      return;
    }
    if (data.isNotEmpty && !_controller.isClosed) {
      _controller.add(data);
    }
  }

  @override
  Future<void> write(Uint8List bytes) async {
    if (_closed) {
      throw const SocketException('Discord named pipe is closed');
    }
    if (!_pipe.writeAll(bytes)) {
      await close();
      throw const SocketException('Failed to write to Discord named pipe');
    }
    // Check immediately for a synchronous reply (e.g. READY handshake).
    _poll();
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _pollTimer?.cancel();
    _pollTimer = null;
    _pipe.close();
    if (!_controller.isClosed) {
      await _controller.close();
    }
  }
}

/// Pure-Dart Discord Rich Presence client talking to local `discord-ipc-N`
/// Unix domain sockets (Linux/macOS) or Win32 named pipes (Windows).
class DiscordRpcService {
  DiscordRpcService({
    List<String> Function()? socketCandidatesResolver,
    Future<DiscordIpcTransport?> Function(String path)? transportOpener,
    this.isWindowsOverride,
    this.reconnectCooldown = const Duration(seconds: 10),
    DateTime Function()? now,
  }) : _customCandidatesResolver = socketCandidatesResolver,
       _customTransportOpener = transportOpener,
       _now = now ?? DateTime.now;

  static const int _opHandshake = 0;
  static const int _opFrame = 1;
  static const int _opClose = 2;

  final List<String> Function()? _customCandidatesResolver;
  final Future<DiscordIpcTransport?> Function(String path)?
      _customTransportOpener;
  final bool? isWindowsOverride;
  final Duration reconnectCooldown;
  final DateTime Function() _now;

  DiscordIpcTransport? _transport;
  // ignore: cancel_subscriptions - cancelled cleanly in disconnect()
  StreamSubscription<Uint8List>? _transportSub;
  Uint8List _rxBuffer = Uint8List(0);
  Completer<bool>? _readyCompleter;
  String? _connectedClientId;
  DateTime? _lastConnectAttempt;
  bool _connecting = false;
  bool _disposed = false;
  int _nonceSeq = 0;
  int _updateGeneration = 0;
  _PendingDiscordUpdate? _pendingUpdate;
  String? _lastSentSignature;

  bool get _isWindows => !kIsWeb && (isWindowsOverride ?? Platform.isWindows);

  /// Enumerates standard Windows Discord IPC named pipe paths.
  static List<String> defaultWindowsPipeCandidates() =>
      WindowsDiscordPipe.defaultPipeCandidates();

  List<String> _resolveCandidates() {
    if (_customCandidatesResolver != null) {
      return _customCandidatesResolver();
    }
    return _isWindows
        ? defaultWindowsPipeCandidates()
        : defaultUnixSocketCandidates();
  }

  /// Enumerates standard Linux/macOS Discord IPC socket paths in priority order.
  static List<String> defaultUnixSocketCandidates() {
    if (kIsWeb || Platform.isWindows) return const [];
    final dirs = <String>[
      if ((Platform.environment['XDG_RUNTIME_DIR'] ?? '').isNotEmpty)
        Platform.environment['XDG_RUNTIME_DIR']!,
      if ((Platform.environment['TMPDIR'] ?? '').isNotEmpty)
        Platform.environment['TMPDIR']!,
      if ((Platform.environment['TMP'] ?? '').isNotEmpty)
        Platform.environment['TMP']!,
      '/tmp',
      if ((Platform.environment['XDG_RUNTIME_DIR'] ?? '').isEmpty)
        '/run/user/1000',
    ];
    final seen = <String>{};
    final out = <String>[];
    for (final rawDir in dirs) {
      final dir = rawDir.endsWith('/')
          ? rawDir.substring(0, rawDir.length - 1)
          : rawDir;
      if (dir.isEmpty || !seen.add(dir)) continue;
      for (var i = 0; i < 10; i++) {
        out.add('$dir/discord-ipc-$i');
        out.add('$dir/app/com.discordapp.Discord/discord-ipc-$i');
        out.add('$dir/snap.discord/discord-ipc-$i');
      }
    }
    return out;
  }

  /// Synchronizes Discord Rich Presence for the active playback state.
  Future<void> update({
    required DiscordRpcConfig config,
    required Track? track,
    required bool playing,
    required Duration position,
    required Duration duration,
    String? artUrl,
    DiscordSessionInfo? session,
  }) async {
    if (_disposed || kIsWeb) return;
    final gen = ++_updateGeneration;
    if (!config.enabled) {
      _pendingUpdate = null;
      await clearPresence();
      await disconnect();
      return;
    }

    _pendingUpdate = _PendingDiscordUpdate(
      config: config,
      track: track,
      playing: playing,
      position: position,
      duration: duration,
      artUrl: artUrl,
      session: session,
    );

    if (_connecting) {
      return;
    }

    if (_connectedClientId != null &&
        _connectedClientId != config.effectiveClientId) {
      await disconnect();
      if (_disposed || gen != _updateGeneration) return;
    }

    if (_transport == null) {
      final ok = await _ensureConnected(config.effectiveClientId);
      if (!ok || _disposed) return;
    }

    final latest = _pendingUpdate;
    if (latest == null || _disposed) return;
    _pendingUpdate = null;

    if (!latest.config.enabled) {
      await clearPresence();
      await disconnect();
      return;
    }

    if (_connectedClientId != null &&
        _connectedClientId != latest.config.effectiveClientId) {
      await disconnect();
      if (_disposed) return;
      final ok = await _ensureConnected(latest.config.effectiveClientId);
      if (!ok || _disposed) return;
    }

    final shouldClear =
        latest.track == null || (!latest.playing && !latest.config.showWhenPaused);
    if (shouldClear) {
      await clearPresence();
      return;
    }

    final activity = _buildActivityPayload(
      config: latest.config,
      track: latest.track!,
      playing: latest.playing,
      position: latest.position,
      duration: latest.duration,
      artUrl: latest.artUrl,
      session: latest.session,
    );
    final sig = _buildSignature(activity);
    if (sig == _lastSentSignature) return;
    _lastSentSignature = sig;

    await _sendFrame({
      'cmd': 'SET_ACTIVITY',
      'args': {'pid': pid, 'activity': activity},
      'nonce': _nextNonce(),
    });
  }

  static String _buildSignature(Map<String, dynamic> activity) {
    final ts = activity['timestamps'];
    if (ts is! Map<String, dynamic>) {
      return jsonEncode(activity);
    }
    final normalized = Map<String, dynamic>.from(activity);
    final normTs = Map<String, dynamic>.from(ts);
    final start = normTs['start'];
    if (start is int) {
      normTs['start'] = (start / 2000).round();
    }
    final end = normTs['end'];
    if (end is int) {
      normTs['end'] = (end / 2000).round();
    }
    normalized['timestamps'] = normTs;
    return jsonEncode(normalized);
  }

  /// Exposed for unit tests to verify the Discord `SET_ACTIVITY` payload.
  @visibleForTesting
  Map<String, dynamic> buildActivityPayload({
    required DiscordRpcConfig config,
    required Track track,
    required bool playing,
    required Duration position,
    required Duration duration,
    String? artUrl,
    DiscordSessionInfo? session,
  }) => _buildActivityPayload(
    config: config,
    track: track,
    playing: playing,
    position: position,
    duration: duration,
    artUrl: artUrl,
    session: session,
  );

  Map<String, dynamic> _buildActivityPayload({
    required DiscordRpcConfig config,
    required Track track,
    required bool playing,
    required Duration position,
    required Duration duration,
    String? artUrl,
    DiscordSessionInfo? session,
  }) {
    final artistText = track.formattedArtist.trim().isNotEmpty
        ? track.formattedArtist.trim()
        : (track.artist.trim().isNotEmpty
              ? track.artist.trim()
              : 'Unknown Artist');
    final albumText = track.album.trim();

    // Discord Activity status_display_type:
    //   0 = NAME (app name), 1 = STATE (artist), 2 = DETAILS (song title).
    final activity = <String, dynamic>{
      'type': config.activityType,
      'status_display_type': config.displayType,
      'details': _clampDiscordText(track.title),
      'state': _clampDiscordText(artistText),
    };

    if (config.showTimestamps && playing) {
      final nowMs = _now().millisecondsSinceEpoch;
      final startMs = (nowMs - position.inMilliseconds).clamp(0, nowMs);
      final timestamps = <String, dynamic>{'start': startMs};
      if (duration > Duration.zero) {
        timestamps['end'] = startMs + duration.inMilliseconds;
      }
      activity['timestamps'] = timestamps;
    }

    final largeImage = (artUrl != null && artUrl.startsWith('http'))
        ? artUrl
        : 'kikite';
    final assets = <String, dynamic>{'large_image': largeImage};
    if (albumText.isNotEmpty) {
      assets['large_text'] = _clampDiscordText(albumText);
    }
    if (!playing) {
      assets['small_image'] = 'paused';
      assets['small_text'] = 'Paused';
    }

    final inviteUrl = session?.inviteUrl;
    final hasHttpsInvite =
        inviteUrl != null && inviteUrl.startsWith('https://');
    final hasParty =
        session != null &&
        session.showInDiscordRpc &&
        (session.listenerCount > 1 || session.isFederated || hasHttpsInvite);
    if (hasParty) {
      final count = math.max(1, session.listenerCount);
      activity['party'] = {
        'id': session.sessionId,
        'size': [count, math.max(count, 2)],
      };
      if (playing) {
        assets['small_text'] = session.isFederated
            ? 'Federated Listen-Along'
            : 'Listening together';
      }
      if (hasHttpsInvite) {
        activity['buttons'] = [
          {'label': 'Join Listen-Along', 'url': inviteUrl},
        ];
      }
    }

    activity['assets'] = assets;
    return activity;
  }

  /// Clears any active Discord Rich Presence activity on an open transport.
  Future<void> clearPresence() async {
    if (_transport == null) {
      _lastSentSignature = null;
      return;
    }
    if (_lastSentSignature == 'cleared') return;
    _lastSentSignature = 'cleared';
    await _sendFrame({
      'cmd': 'SET_ACTIVITY',
      'args': {'pid': pid},
      'nonce': _nextNonce(),
    });
  }

  Future<DiscordIpcTransport?> _openTransport(String path) async {
    if (_customTransportOpener != null) {
      return _customTransportOpener(path);
    }
    if (_isWindows) {
      final pipe = WindowsDiscordPipe.tryOpen(path);
      return pipe == null ? null : _WindowsPipeTransport(pipe);
    }
    try {
      if (FileSystemEntity.typeSync(path) !=
          FileSystemEntityType.unixDomainSock) {
        return null;
      }
    } catch (e) {
      _logDiscordDebug('Skipping unreadable Discord socket $path: $e');
      return null;
    }
    // ignore: close_sinks - closed cleanly by _UnixSocketTransport.close()
    final sock = await Socket.connect(
      InternetAddress(path, type: InternetAddressType.unix),
      0,
      timeout: const Duration(milliseconds: 500),
    );
    return _UnixSocketTransport(sock);
  }

  Future<bool> _ensureConnected(String clientId) async {
    if (_transport != null) return true;
    if (_connecting) return false;
    final now = _now();
    if (_lastConnectAttempt != null &&
        now.difference(_lastConnectAttempt!) < reconnectCooldown) {
      return false;
    }
    _lastConnectAttempt = now;
    _connecting = true;
    try {
      for (final path in _resolveCandidates()) {
        try {
          final transport = await _openTransport(path);
          if (transport == null) continue;
          _transport = transport;
          _connectedClientId = clientId;
          _rxBuffer = Uint8List(0);
          final ready = Completer<bool>();
          _readyCompleter = ready;
          // ignore: cancel_subscriptions - cancelled cleanly in disconnect()
          _transportSub = transport.stream.listen(
            _onSocketData,
            onError: (_) => unawaited(disconnect()),
            onDone: () => unawaited(disconnect()),
            cancelOnError: true,
          );
          await transport.write(
            encodeDiscordIpcPacket(_opHandshake, {
              'v': 1,
              'client_id': clientId,
            }),
          );
          final readyOk = await ready.future.timeout(
            const Duration(seconds: 2),
            onTimeout: () => false,
          );
          if (readyOk && _transport != null && !_disposed) {
            return true;
          }
          _logDiscordDebug(
            'Discord IPC READY timed out or closed on $path; trying next candidate',
          );
          await disconnect();
        } catch (e) {
          _logDiscordDebug('Discord IPC connection failed on $path: $e');
          await disconnect();
        }
      }
      return false;
    } finally {
      _connecting = false;
    }
  }

  void _onSocketData(Uint8List chunk) {
    final combined = Uint8List(_rxBuffer.length + chunk.length);
    combined.setRange(0, _rxBuffer.length, _rxBuffer);
    combined.setRange(_rxBuffer.length, combined.length, chunk);
    final decoded = decodeDiscordIpcPackets(combined);
    _rxBuffer = decoded.remainder;
    for (final pkt in decoded.packets) {
      if (pkt.op == _opFrame &&
          pkt.payload['evt'] == 'READY' &&
          !(_readyCompleter?.isCompleted ?? true)) {
        _readyCompleter?.complete(true);
      } else if (pkt.op == _opClose) {
        unawaited(disconnect());
      }
    }
  }

  Future<void> _sendFrame(Map<String, dynamic> payload) async {
    final transport = _transport;
    if (transport == null) return;
    try {
      await transport.write(encodeDiscordIpcPacket(_opFrame, payload));
    } catch (e) {
      _logDiscordWarn('Failed to send Discord IPC frame: $e');
      await disconnect();
    }
  }

  /// Closes the Discord IPC transport cleanly.
  Future<void> disconnect() async {
    final sub = _transportSub;
    final transport = _transport;
    _transportSub = null;
    _transport = null;
    _connectedClientId = null;
    _lastSentSignature = null;
    if (!(_readyCompleter?.isCompleted ?? true)) {
      _readyCompleter?.complete(false);
    }
    _readyCompleter = null;
    await sub?.cancel();
    if (transport != null) {
      try {
        await transport.close();
      } catch (e) {
        _logDiscordDebug('Ignoring error closing Discord IPC transport: $e');
      }
    }
  }

  /// Permanently shuts down the Discord RPC service.
  Future<void> dispose() async {
    _disposed = true;
    _pendingUpdate = null;
    await clearPresence();
    await disconnect();
  }

  String _nextNonce() => 'kikite-${++_nonceSeq}';

  static String _clampDiscordText(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return 'Kikite';
    if (trimmed.length == 1) return '$trimmed ';
    if (trimmed.length > 128) return '${trimmed.substring(0, 125)}...';
    return trimmed;
  }
}

class _PendingDiscordUpdate {
  const _PendingDiscordUpdate({
    required this.config,
    required this.track,
    required this.playing,
    required this.position,
    required this.duration,
    this.artUrl,
    this.session,
  });

  final DiscordRpcConfig config;
  final Track? track;
  final bool playing;
  final Duration position;
  final Duration duration;
  final String? artUrl;
  final DiscordSessionInfo? session;
}
