import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';

/// Persisted auto-bookmark for a long-form track, audiobook, or podcast.
@immutable
class LongFormBookmark {
  const LongFormBookmark({
    required this.trackId,
    required this.positionMs,
    required this.durationMs,
    required this.updatedAtMs,
    this.completed = false,
    this.title,
  });

  final String trackId;
  final int positionMs;
  final int durationMs;
  final int updatedAtMs;
  final bool completed;
  final String? title;

  Duration get position => Duration(milliseconds: positionMs);
  Duration get duration => Duration(milliseconds: durationMs);

  double get progress {
    if (durationMs <= 0) return 0.0;
    return (positionMs / durationMs).clamp(0.0, 1.0);
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'trackId': trackId,
    'positionMs': positionMs,
    'durationMs': durationMs,
    'updatedAtMs': updatedAtMs,
    'completed': completed,
    if (title != null) 'title': title,
  };

  static LongFormBookmark? tryFromJson(Object? raw) {
    if (raw is! Map) return null;
    final trackId = raw['trackId'];
    final positionMs = raw['positionMs'];
    final durationMs = raw['durationMs'];
    final updatedAtMs = raw['updatedAtMs'];
    if (trackId is! String ||
        trackId.isEmpty ||
        positionMs is! num ||
        durationMs is! num ||
        updatedAtMs is! num) {
      return null;
    }
    return LongFormBookmark(
      trackId: trackId,
      positionMs: positionMs.toInt().clamp(0, 1 << 50),
      durationMs: durationMs.toInt().clamp(0, 1 << 50),
      updatedAtMs: updatedAtMs.toInt(),
      completed: raw['completed'] == true,
      title: raw['title'] is String ? raw['title'] as String : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is LongFormBookmark &&
          other.trackId == trackId &&
          other.positionMs == positionMs &&
          other.durationMs == durationMs &&
          other.updatedAtMs == updatedAtMs &&
          other.completed == completed &&
          other.title == title;

  @override
  int get hashCode =>
      Object.hash(trackId, positionMs, durationMs, updatedAtMs, completed, title);
}

/// Persistence adapter for [LongFormEngine] resume positions.
abstract class LongFormBookmarkStore {
  Future<Map<String, LongFormBookmark>> loadAll();
  Future<void> saveAll(Map<String, LongFormBookmark> bookmarks);
}

/// Simple in-memory [LongFormBookmarkStore] suitable for tests and ephemeral
/// sessions.
class InMemoryLongFormBookmarkStore implements LongFormBookmarkStore {
  Map<String, LongFormBookmark> _data = const {};

  @override
  Future<Map<String, LongFormBookmark>> loadAll() async =>
      Map<String, LongFormBookmark>.of(_data);

  @override
  Future<void> saveAll(Map<String, LongFormBookmark> bookmarks) async {
    _data = Map<String, LongFormBookmark>.unmodifiable(bookmarks);
  }
}

/// JSON string-backed [LongFormBookmarkStore] (e.g. wired to `KvSettings`).
class JsonLongFormBookmarkStore implements LongFormBookmarkStore {
  JsonLongFormBookmarkStore({
    required this.loadJson,
    required this.saveJson,
  });

  final Future<String?> Function() loadJson;
  final Future<void> Function(String json) saveJson;

  @override
  Future<Map<String, LongFormBookmark>> loadAll() async {
    try {
      final raw = await loadJson();
      if (raw == null || raw.isEmpty) return <String, LongFormBookmark>{};
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String, LongFormBookmark>{};
      final out = <String, LongFormBookmark>{};
      for (final entry in decoded) {
        final bm = LongFormBookmark.tryFromJson(entry);
        if (bm != null) {
          out[bm.trackId] = bm;
        }
      }
      return out;
    } catch (_) {
      return <String, LongFormBookmark>{};
    }
  }

  @override
  Future<void> saveAll(Map<String, LongFormBookmark> bookmarks) async {
    final encoded = jsonEncode([
      for (final bm in bookmarks.values) bm.toJson(),
    ]);
    await saveJson(encoded);
  }
}

/// Configuration for [LongFormEngine] detection, smart-rewind, and
/// auto-bookmarking (`#K-11`).
@immutable
class LongFormConfig {
  const LongFormConfig({
    this.minLongFormDuration = const Duration(minutes: 20),
    this.minPauseForRewind = const Duration(seconds: 10),
    this.maxPauseForFullRewind = const Duration(hours: 1),
    this.minRewind = const Duration(seconds: 5),
    this.maxRewind = const Duration(seconds: 15),
    this.minBookmarkPosition = const Duration(seconds: 5),
    this.completionTailMargin = const Duration(seconds: 15),
    this.autoBookmarkInterval = const Duration(seconds: 15),
    this.maxStoredBookmarks = 500,
  });

  /// Tracks at or above this duration are treated as long-form automatically.
  final Duration minLongFormDuration;

  /// Pauses shorter than this threshold do not trigger smart-rewind.
  final Duration minPauseForRewind;

  /// Pause duration at or above which [maxRewind] is applied.
  final Duration maxPauseForFullRewind;

  /// Minimum rewind amount applied when resuming after [minPauseForRewind].
  final Duration minRewind;

  /// Maximum rewind amount applied when resuming after long pauses.
  final Duration maxRewind;

  /// Minimum playback position before an auto-bookmark is recorded.
  final Duration minBookmarkPosition;

  /// Positions within this margin of the track end are treated as completed
  /// and clear the resume bookmark.
  final Duration completionTailMargin;

  /// Minimum wall-clock interval between periodic auto-bookmark writes while
  /// actively playing.
  final Duration autoBookmarkInterval;

  /// Maximum number of bookmarks retained in storage (oldest evicted first).
  final int maxStoredBookmarks;
}

/// Audiobook & long-form playback engine (`#K-11`):
/// - Detects long-form tracks (>= 20 min, `.m4b`, or audiobook/podcast genres).
/// - Automatically rewinds 5–15 seconds scaled logarithmically by pause
///   duration when resuming after a pause.
/// - Auto-bookmarks and persists resume positions with completion cleanup.
class LongFormEngine {
  LongFormEngine({
    this.config = const LongFormConfig(),
    LongFormBookmarkStore? store,
    DateTime Function()? clock,
    this.enabled = true,
  }) : _store = store ?? InMemoryLongFormBookmarkStore(),
       _clock = clock ?? DateTime.now;

  static const Set<String> _longFormGenres = {
    'audiobook',
    'audiobooks',
    'podcast',
    'podcasts',
    'spoken word',
    'spoken & audio',
    'books & spoken',
  };

  final LongFormConfig config;
  final LongFormBookmarkStore _store;
  final DateTime Function() _clock;
  bool enabled;

  final Map<String, LongFormBookmark> _bookmarks = <String, LongFormBookmark>{};
  final Map<String, DateTime> _pausedAtByTrackId = <String, DateTime>{};
  final Map<String, DateTime> _lastBookmarkSavedAt = <String, DateTime>{};
  bool _hydrated = false;

  bool get isHydrated => _hydrated;

  /// Read-only view of all currently tracked bookmarks.
  Map<String, LongFormBookmark> get bookmarks =>
      Map<String, LongFormBookmark>.unmodifiable(_bookmarks);

  /// Loads persisted bookmarks from [_store].
  Future<void> hydrate() async {
    final loaded = await _store.loadAll();
    _bookmarks
      ..clear()
      ..addAll(loaded);
    _hydrated = true;
  }

  /// Persists the current bookmark map to [_store].
  Future<void> persist() => _store.saveAll(_bookmarks);

  /// Returns `true` if [track] qualifies for long-form auto-bookmarking and
  /// smart-rewind.
  bool isLongForm(Track track, {Duration? knownDuration}) {
    final dur = _effectiveDuration(track, knownDuration);
    if (dur >= config.minLongFormDuration) return true;

    final suffix = track.suffix.trim().toLowerCase();
    if (suffix == 'm4b') return true;

    if (_hasLongFormGenre(track)) {
      return true;
    }
    return false;
  }

  /// Computes the smart-rewind delta (5–15s by default) scaled logarithmically
  /// by [pauseDuration].
  ///
  /// Returns [Duration.zero] when [pauseDuration] is shorter than
  /// [LongFormConfig.minPauseForRewind].
  Duration computeSmartRewind(Duration pauseDuration) {
    if (pauseDuration < config.minPauseForRewind) {
      return Duration.zero;
    }
    final minPauseMs = math.max(1, config.minPauseForRewind.inMilliseconds);
    final maxPauseMs = math.max(
      minPauseMs + 1,
      config.maxPauseForFullRewind.inMilliseconds,
    );
    final pauseMs = pauseDuration.inMilliseconds;
    if (pauseMs <= minPauseMs) return config.minRewind;
    if (pauseMs >= maxPauseMs) return config.maxRewind;

    final frac =
        (math.log(pauseMs / minPauseMs) / math.log(maxPauseMs / minPauseMs))
            .clamp(0.0, 1.0);
    final rewindMs = (config.minRewind.inMilliseconds +
            (config.maxRewind.inMilliseconds - config.minRewind.inMilliseconds) *
                frac)
        .round();
    return Duration(
      milliseconds: rewindMs.clamp(
        config.minRewind.inMilliseconds,
        config.maxRewind.inMilliseconds,
      ),
    );
  }

  /// Computes the rewound target position for [currentPosition] after pausing
  /// for [pauseDuration], clamped to `[Duration.zero, currentPosition]`.
  Duration computeRewoundPosition({
    required Duration currentPosition,
    required Duration pauseDuration,
  }) {
    if (currentPosition <= Duration.zero) return Duration.zero;
    final rewind = computeSmartRewind(pauseDuration);
    if (rewind <= Duration.zero) return currentPosition;
    final target = currentPosition - rewind;
    return target < Duration.zero ? Duration.zero : target;
  }

  /// Returns the persisted bookmark for [trackId], if any.
  LongFormBookmark? getBookmark(String trackId) => _bookmarks[trackId];

  /// Returns a resumable position for [trackId], or `null` if no uncompleted
  /// bookmark exists.
  Duration? getResumePosition(String trackId) {
    final bm = _bookmarks[trackId];
    if (bm == null || bm.completed || bm.positionMs <= 0) return null;
    return bm.position;
  }

  /// Records a pause event for [track] at [position], saving an immediate
  /// auto-bookmark if [track] is long-form.
  Future<void> onTrackPaused(
    Track track,
    Duration position, {
    Duration? knownDuration,
  }) async {
    if (!enabled || !isLongForm(track, knownDuration: knownDuration)) return;
    final now = _clock();
    _pausedAtByTrackId[track.id] = now;
    await _recordBookmark(
      track,
      position,
      knownDuration: knownDuration,
      now: now,
      force: true,
    );
  }

  /// Periodic position hook while playing; throttles auto-bookmark persistence
  /// to [LongFormConfig.autoBookmarkInterval] and clears bookmarks when
  /// reaching the completion tail.
  Future<void> onTrackPositionUpdated(
    Track track,
    Duration position, {
    Duration? knownDuration,
  }) async {
    if (!enabled || !isLongForm(track, knownDuration: knownDuration)) return;
    final now = _clock();
    await _recordBookmark(
      track,
      position,
      knownDuration: knownDuration,
      now: now,
      force: false,
    );
  }

  /// Called when resuming playback of [track] from [currentPosition].
  ///
  /// Returns the smart-rewound target [Duration] if smart-rewind should be
  /// applied, or `null` if playback should resume in place.
  Duration? onTrackResumed(
    Track track,
    Duration currentPosition, {
    Duration? knownDuration,
  }) {
    final pausedAt = _pausedAtByTrackId.remove(track.id);
    if (!enabled || !isLongForm(track, knownDuration: knownDuration)) {
      return null;
    }
    if (pausedAt == null || currentPosition <= Duration.zero) {
      return null;
    }
    final pauseDuration = _clock().difference(pausedAt);
    final rewind = computeSmartRewind(pauseDuration);
    if (rewind <= Duration.zero) return null;
    final target = currentPosition - rewind;
    return target < Duration.zero ? Duration.zero : target;
  }

  /// Marks [track] as completed and clears its active resume position.
  Future<void> onTrackCompleted(
    Track track, {
    Duration? knownDuration,
  }) async {
    _pausedAtByTrackId.remove(track.id);
    _lastBookmarkSavedAt.remove(track.id);
    if (!_bookmarks.containsKey(track.id) &&
        !isLongForm(track, knownDuration: knownDuration)) {
      return;
    }
    final dur = _effectiveDuration(track, knownDuration);
    _bookmarks[track.id] = LongFormBookmark(
      trackId: track.id,
      positionMs: 0,
      durationMs: dur.inMilliseconds,
      updatedAtMs: _clock().millisecondsSinceEpoch,
      completed: true,
      title: track.title.isNotEmpty ? track.title : null,
    );
    _trimToCapacity();
    await _store.saveAll(_bookmarks);
  }

  /// Explicitly removes any saved bookmark and pause state for [trackId].
  Future<void> clearBookmark(String trackId) async {
    _pausedAtByTrackId.remove(trackId);
    _lastBookmarkSavedAt.remove(trackId);
    if (_bookmarks.remove(trackId) != null) {
      await _store.saveAll(_bookmarks);
    }
  }

  Future<void> _recordBookmark(
    Track track,
    Duration position, {
    required Duration? knownDuration,
    required DateTime now,
    required bool force,
  }) async {
    final dur = _effectiveDuration(track, knownDuration);
    if (position < config.minBookmarkPosition) return;

    // If within completion tail margin of the end, mark completed instead of
    // leaving a stale bookmark right at the credits.
    if (dur > config.completionTailMargin &&
        dur - position <= config.completionTailMargin) {
      await onTrackCompleted(track, knownDuration: dur);
      return;
    }

    if (!force) {
      final lastSaved = _lastBookmarkSavedAt[track.id];
      if (lastSaved != null &&
          now.difference(lastSaved) < config.autoBookmarkInterval) {
        return;
      }
    }

    _lastBookmarkSavedAt[track.id] = now;
    _bookmarks[track.id] = LongFormBookmark(
      trackId: track.id,
      positionMs: position.inMilliseconds,
      durationMs: dur.inMilliseconds,
      updatedAtMs: now.millisecondsSinceEpoch,
      completed: false,
      title: track.title.isNotEmpty ? track.title : null,
    );
    _trimToCapacity();
    await _store.saveAll(_bookmarks);
  }

  void _trimToCapacity() {
    if (_bookmarks.length <= config.maxStoredBookmarks) return;
    final entries = _bookmarks.entries.toList()
      ..sort((a, b) => a.value.updatedAtMs.compareTo(b.value.updatedAtMs));
    final excess = _bookmarks.length - config.maxStoredBookmarks;
    for (var i = 0; i < excess; i++) {
      _bookmarks.remove(entries[i].key);
    }
  }

  Duration _effectiveDuration(Track track, Duration? knownDuration) {
    if (knownDuration != null && knownDuration > Duration.zero) {
      return knownDuration;
    }
    return track.duration > 0
        ? Duration(seconds: track.duration)
        : Duration.zero;
  }

  bool _hasLongFormGenre(Track track) {
    final primary = track.genre.trim().toLowerCase();
    if (primary.isNotEmpty && _longFormGenres.contains(primary)) {
      return true;
    }
    for (final g in track.genres) {
      if (_longFormGenres.contains(g.trim().toLowerCase())) {
        return true;
      }
    }
    return false;
  }
}
