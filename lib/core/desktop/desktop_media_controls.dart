import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:kikite/core/logging/app_logger.dart';

import '../audio/queue_engine.dart';
import 'mpris_service.dart';

void _logMediaControlsDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[media-controls] $message'));
  }
}

/// Unified desktop OS media-controls bridge (Linux MPRIS, macOS Now Playing,
/// Windows SMTC).
abstract class DesktopMediaControls {
  Future<void> start();

  Future<void> updateSnapshot(
    MprisPlayerSnapshot snapshot, {
    bool seeked = false,
  });

  Future<void> dispose();
}

/// MethodChannel-backed desktop media controls for macOS (`MPNowPlayingInfoCenter`
/// + `MPRemoteCommandCenter`) and Windows (`SystemMediaTransportControls`).
class ChannelDesktopMediaControls implements DesktopMediaControls {
  ChannelDesktopMediaControls({
    required this.handlers,
    MethodChannel? channel,
    this.isSupportedOverride,
  }) : _channel = channel ?? const MethodChannel(channelName);

  static const String channelName = 'kikite/media_controls';

  final MprisCommandHandlers handlers;
  final MethodChannel _channel;
  final bool? isSupportedOverride;

  bool _started = false;
  bool _disposed = false;

  bool get isSupported {
    if (isSupportedOverride != null) return isSupportedOverride!;
    if (kIsWeb) return false;
    return Platform.isMacOS || Platform.isWindows;
  }

  @override
  Future<void> start() async {
    if (_started || _disposed || !isSupported) return;
    _started = true;
    _channel.setMethodCallHandler(_handleMethodCall);
  }

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (_disposed) return null;
    try {
      switch (call.method) {
        case 'play':
          await handlers.onPlay();
          return true;
        case 'pause':
          await handlers.onPause();
          return true;
        case 'playPause':
          await handlers.onPlayPause();
          return true;
        case 'stop':
          await handlers.onStop();
          return true;
        case 'next':
          await handlers.onNext();
          return true;
        case 'previous':
          await handlers.onPrevious();
          return true;
        case 'seek':
          final arg = call.arguments;
          if (arg is num) {
            final ms = arg.round().clamp(0, 1 << 50);
            await handlers.onSetPosition(Duration(milliseconds: ms));
            return true;
          }
          return false;
        case 'setShuffle':
          if (call.arguments is bool) {
            await handlers.onSetShuffle(call.arguments as bool);
            return true;
          }
          return false;
        case 'setRepeatMode':
          if (call.arguments is String) {
            final mode = switch (call.arguments as String) {
              'Track' => RepeatMode.one,
              'Playlist' => RepeatMode.all,
              _ => RepeatMode.off,
            };
            await handlers.onSetLoopStatus(mode);
            return true;
          }
          return false;
        case 'toggleFavorite':
          await handlers.onToggleFavorite?.call();
          return true;
        default:
          return null;
      }
    } catch (e) {
      _logMediaControlsDebug('Failed handling native command ${call.method}: $e');
      return false;
    }
  }

  @override
  Future<void> updateSnapshot(
    MprisPlayerSnapshot snapshot, {
    bool seeked = false,
  }) async {
    if (!_started || _disposed || !isSupported) return;
    final track = snapshot.track;
    final artist = track == null
        ? ''
        : (track.formattedArtist.trim().isNotEmpty
              ? track.formattedArtist.trim()
              : (track.artist.trim().isNotEmpty
                    ? track.artist.trim()
                    : 'Unknown Artist'));
    final durationMs = snapshot.duration > Duration.zero
        ? snapshot.duration.inMilliseconds
        : (track != null && track.duration > 0 ? track.duration * 1000 : 0);

    try {
      await _channel.invokeMethod<void>('updateMetadata', <String, dynamic>{
        'hasTrack': track != null,
        'title': track?.title ?? '',
        'artist': artist,
        'album': track?.album ?? '',
        'durationMs': durationMs,
        'positionMs': snapshot.position.inMilliseconds,
        'playing': snapshot.playing,
        'playbackStatus': snapshot.playbackStatus,
        'playbackSpeed': snapshot.playbackSpeed,
        'shuffled': snapshot.shuffled,
        'repeatMode': snapshot.loopStatus,
        'isStarred': track != null && track.starred.isNotEmpty,
        'artUrl': snapshot.artUrl,
      });
    } on MissingPluginException {
      // Native handler unavailable (e.g. headless test environment).
    } catch (e) {
      _logMediaControlsDebug('Failed to update native media controls: $e');
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    if (_started && isSupported) {
      try {
        await _channel.invokeMethod<void>('clear');
      } catch (_) {}
      _channel.setMethodCallHandler(null);
    }
    _started = false;
  }
}
