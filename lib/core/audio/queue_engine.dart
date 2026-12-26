import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../api/subsonic_models.dart';

/// Repeat mode supported by the queue engine.
enum RepeatMode {
  off(id: 'off', label: 'Repeat off'),
  all(id: 'all', label: 'Repeat all'),
  one(id: 'one', label: 'Repeat one');

  const RepeatMode({required this.id, required this.label});

  final String id;
  final String label;

  RepeatMode get next {
    switch (this) {
      case RepeatMode.off:
        return RepeatMode.all;
      case RepeatMode.all:
        return RepeatMode.one;
      case RepeatMode.one:
        return RepeatMode.off;
    }
  }

  static RepeatMode fromId(String? id) {
    for (final mode in values) {
      if (mode.id == id) return mode;
    }
    return RepeatMode.off;
  }
}

@immutable
class QueueItem {
  const QueueItem({required this.uid, required this.track});

  final String uid;
  final Track track;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is QueueItem && other.uid == uid && other.track.id == track.id;

  @override
  int get hashCode => Object.hash(uid, track.id);
}

/// Immutable queue snapshot managed by [QueueEngine].
@immutable
class QueueState {
  const QueueState({
    this.items = const [],
    this.originalItems = const [],
    this.currentIndex = -1,
    this.shuffled = false,
    this.repeatMode = RepeatMode.off,
  });

  final List<QueueItem> items;
  final List<QueueItem> originalItems;
  final int currentIndex;
  final bool shuffled;
  final RepeatMode repeatMode;

  bool get isEmpty => items.isEmpty;

  QueueItem? get currentItem =>
      currentIndex >= 0 && currentIndex < items.length
          ? items[currentIndex]
          : null;

  Track? get currentTrack => currentItem?.track;

  bool get hasUpNext => currentIndex >= 0 && currentIndex + 1 < items.length;

  List<QueueItem> get upNext =>
      hasUpNext ? items.sublist(currentIndex + 1) : const [];

  bool get hasNext {
    if (items.isEmpty) return false;
    if (currentIndex + 1 < items.length) return true;
    return repeatMode == RepeatMode.all || repeatMode == RepeatMode.one;
  }

  bool get hasPrevious {
    if (items.isEmpty) return false;
    if (currentIndex > 0) return true;
    return repeatMode == RepeatMode.all;
  }

  QueueState copyWith({
    List<QueueItem>? items,
    List<QueueItem>? originalItems,
    int? currentIndex,
    bool? shuffled,
    RepeatMode? repeatMode,
  }) => QueueState(
    items: items ?? this.items,
    originalItems: originalItems ?? this.originalItems,
    currentIndex: currentIndex ?? this.currentIndex,
    shuffled: shuffled ?? this.shuffled,
    repeatMode: repeatMode ?? this.repeatMode,
  );
}

/// Result of a queue transition or non-interrupting mutation.
@immutable
class QueueTransition {
  const QueueTransition({
    required this.state,
    this.trackChanged = false,
    this.shouldSeekZero = false,
    this.ended = false,
  });

  final QueueState state;
  final bool trackChanged;
  final bool shouldSeekZero;
  final bool ended;
}

/// Snapshot of a non-empty queue and playback position saved before a
/// destructive queue replacement so the user can undo the change.
@immutable
class QueueSnapshot {
  const QueueSnapshot({
    required this.queue,
    required this.position,
    required this.wasPlaying,
    required this.reason,
    required this.timestamp,
  });

  final QueueState queue;
  final Duration position;
  final bool wasPlaying;
  final String reason;
  final DateTime timestamp;

  int get trackCount => queue.items.length;
  Track? get currentTrack => queue.currentTrack;
}

/// Event emitted when a destructive queue change pushes a [QueueSnapshot] onto
/// the undo ring buffer, allowing UI layers to surface an "Undo" SnackBar.
@immutable
class QueueUndoEvent {
  const QueueUndoEvent({
    required this.replacedTrackCount,
    required this.reason,
    required this.snapshot,
    this.shouldPromptUser = true,
  });

  final int replacedTrackCount;
  final String reason;
  final QueueSnapshot snapshot;
  final bool shouldPromptUser;
}

/// Bounded FIFO ring buffer of [QueueSnapshot] entries for queue undo.
class QueueUndoBuffer {
  QueueUndoBuffer({int maxEntries = defaultMaxEntries})
    : maxEntries = maxEntries < 1 ? 1 : maxEntries;

  static const int defaultMaxEntries = 5;

  final int maxEntries;
  final ListQueue<QueueSnapshot> _entries = ListQueue<QueueSnapshot>();

  bool get canUndo => _entries.isNotEmpty;
  int get length => _entries.length;
  QueueSnapshot? get latest => _entries.isEmpty ? null : _entries.last;
  List<QueueSnapshot> get entries => List<QueueSnapshot>.unmodifiable(_entries);

  /// Records [snapshot] if it contains at least one track, evicting the oldest
  /// entry when the buffer is at [maxEntries].
  void push(QueueSnapshot snapshot) {
    if (snapshot.queue.isEmpty) return;
    while (_entries.length >= maxEntries) {
      _entries.removeFirst();
    }
    _entries.addLast(snapshot);
  }

  /// Pops and returns the most recent snapshot, or `null` if empty.
  QueueSnapshot? pop() => _entries.isEmpty ? null : _entries.removeLast();

  /// Clears all stored snapshots.
  void clear() => _entries.clear();
}

class QueueEngine {
  QueueEngine({Random? random}) : _random = random ?? Random();

  final Random _random;
  int _nextUid = 1;

  static const Duration previousSeekThreshold = Duration(seconds: 3);

  QueueItem _wrap(Track t) => QueueItem(uid: 'q_${_nextUid++}_${t.id}', track: t);

  /// Replaces the queue with [tracks], starting at [startIndex].
  QueueState replaceQueue(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffle = false,
    bool pickRandomStart = false,
    RepeatMode? repeatMode,
    QueueState? existing,
  }) {
    final effectiveRepeat = repeatMode ?? existing?.repeatMode ?? RepeatMode.off;
    if (tracks.isEmpty) {
      return QueueState(shuffled: shuffle, repeatMode: effectiveRepeat);
    }
    final wrapped = tracks.map(_wrap).toList(growable: false);
    final safeStart = pickRandomStart
        ? _random.nextInt(wrapped.length)
        : startIndex.clamp(0, wrapped.length - 1);

    if (!shuffle) {
      return QueueState(
        items: wrapped,
        originalItems: wrapped,
        currentIndex: safeStart,
        shuffled: false,
        repeatMode: effectiveRepeat,
      );
    }

    final active = wrapped[safeStart];
    final rest = [
      for (var i = 0; i < wrapped.length; i++)
        if (i != safeStart) wrapped[i],
    ];
    _fisherYates(rest, _random);
    return QueueState(
      items: [active, ...rest],
      originalItems: wrapped,
      currentIndex: 0,
      shuffled: true,
      repeatMode: effectiveRepeat,
    );
  }

  /// Toggles shuffle while keeping the currently playing track untouched and active (`trackChanged: false`).
  QueueTransition toggleShuffle(QueueState state) {
    if (state.items.isEmpty) {
      return QueueTransition(
        state: state.copyWith(shuffled: !state.shuffled),
      );
    }
    final active = state.currentItem;
    if (!state.shuffled) {
      if (active == null) {
        final copy = List<QueueItem>.of(state.items);
        _fisherYates(copy, _random);
        return QueueTransition(
          state: state.copyWith(items: copy, shuffled: true),
        );
      }
      final remaining = [
        for (var i = 0; i < state.items.length; i++)
          if (i != state.currentIndex) state.items[i],
      ];
      _fisherYates(remaining, _random);
      return QueueTransition(
        state: state.copyWith(
          items: [active, ...remaining],
          currentIndex: 0,
          shuffled: true,
        ),
        trackChanged: false,
      );
    }

    final restored = List<QueueItem>.of(state.originalItems);
    final newIdx = active == null
        ? -1
        : restored.indexWhere((item) => item.uid == active.uid);
    return QueueTransition(
      state: state.copyWith(
        items: restored,
        currentIndex: newIdx >= 0 ? newIdx : 0,
        shuffled: false,
      ),
      trackChanged: false,
    );
  }

  /// Appends [tracks] to the end of the queue without interrupting playback.
  QueueTransition addToQueue(QueueState state, List<Track> tracks) {
    if (tracks.isEmpty) return QueueTransition(state: state);
    final added = tracks.map(_wrap).toList(growable: false);
    final wasEmpty = state.items.isEmpty;
    return QueueTransition(
      state: state.copyWith(
        items: [...state.items, ...added],
        originalItems: [...state.originalItems, ...added],
        currentIndex: wasEmpty ? 0 : state.currentIndex,
      ),
      trackChanged: wasEmpty,
    );
  }

  /// Inserts [tracks] immediately after `currentIndex` without interrupting the active track.
  QueueTransition playNext(QueueState state, List<Track> tracks) {
    if (tracks.isEmpty) return QueueTransition(state: state);
    final added = tracks.map(_wrap).toList(growable: false);
    if (state.items.isEmpty || state.currentIndex < 0) {
      return QueueTransition(
        state: state.copyWith(
          items: added,
          originalItems: added,
          currentIndex: 0,
        ),
        trackChanged: true,
      );
    }

    final insertAt = (state.currentIndex + 1).clamp(0, state.items.length);
    final nextItems = List<QueueItem>.of(state.items)..insertAll(insertAt, added);

    final activeUid = state.currentItem?.uid;
    final origIdx = activeUid == null
        ? -1
        : state.originalItems.indexWhere((i) => i.uid == activeUid);
    final nextOrig = List<QueueItem>.of(state.originalItems)
      ..insertAll(
        origIdx >= 0 ? origIdx + 1 : state.originalItems.length,
        added,
      );

    return QueueTransition(
      state: state.copyWith(items: nextItems, originalItems: nextOrig),
      trackChanged: false,
    );
  }

  /// Removes item at [index] from active and original lists.
  QueueTransition removeAt(QueueState state, int index) {
    if (index < 0 || index >= state.items.length) {
      return QueueTransition(state: state);
    }
    final removed = state.items[index];
    final nextItems = List<QueueItem>.of(state.items)..removeAt(index);
    final nextOrig = state.originalItems
        .where((i) => i.uid != removed.uid)
        .toList(growable: false);

    if (nextItems.isEmpty) {
      return QueueTransition(
        state: state.copyWith(
          items: const [],
          originalItems: const [],
          currentIndex: -1,
        ),
        trackChanged: true,
      );
    }

    if (index > state.currentIndex) {
      return QueueTransition(
        state: state.copyWith(items: nextItems, originalItems: nextOrig),
        trackChanged: false,
      );
    }
    if (index < state.currentIndex) {
      return QueueTransition(
        state: state.copyWith(
          items: nextItems,
          originalItems: nextOrig,
          currentIndex: state.currentIndex - 1,
        ),
        trackChanged: false,
      );
    }
    final nextIndex = index.clamp(0, nextItems.length - 1);
    return QueueTransition(
      state: state.copyWith(
        items: nextItems,
        originalItems: nextOrig,
        currentIndex: nextIndex,
      ),
      trackChanged: true,
    );
  }

  QueueTransition reorder(QueueState state, int oldIndex, int targetIndex) {
    if (oldIndex < 0 ||
        oldIndex >= state.items.length ||
        targetIndex < 0 ||
        targetIndex >= state.items.length ||
        targetIndex == oldIndex) {
      return QueueTransition(state: state);
    }

    final activeUid = state.currentItem?.uid;
    final nextItems = List<QueueItem>.of(state.items);
    final moved = nextItems.removeAt(oldIndex);
    nextItems.insert(targetIndex, moved);

    final nextCurrent = activeUid == null
        ? state.currentIndex
        : nextItems.indexWhere((i) => i.uid == activeUid);

    return QueueTransition(
      state: state.copyWith(
        items: nextItems,
        originalItems: state.shuffled ? state.originalItems : nextItems,
        currentIndex: nextCurrent,
      ),
      trackChanged: false,
    );
  }

  /// Clears everything after `currentIndex` without interrupting playback.
  QueueTransition clearUpNext(QueueState state) {
    if (state.currentIndex < 0 ||
        state.currentIndex + 1 >= state.items.length) {
      return QueueTransition(state: state);
    }
    final kept = state.items.sublist(0, state.currentIndex + 1);
    final keptUids = kept.map((e) => e.uid).toSet();
    final nextOrig = state.originalItems
        .where((e) => keptUids.contains(e.uid))
        .toList(growable: false);
    return QueueTransition(
      state: state.copyWith(items: kept, originalItems: nextOrig),
      trackChanged: false,
    );
  }

  QueueTransition jumpTo(QueueState state, int index) {
    if (index < 0 || index >= state.items.length) {
      return QueueTransition(state: state);
    }
    return QueueTransition(
      state: state.copyWith(currentIndex: index),
      trackChanged: index != state.currentIndex,
      shouldSeekZero: index == state.currentIndex,
    );
  }

  QueueTransition next(QueueState state, {bool autoAdvance = false}) {
    if (state.items.isEmpty) {
      return QueueTransition(state: state, ended: true);
    }
    if (autoAdvance && state.repeatMode == RepeatMode.one) {
      return QueueTransition(state: state, shouldSeekZero: true);
    }
    if (state.currentIndex + 1 < state.items.length) {
      return QueueTransition(
        state: state.copyWith(currentIndex: state.currentIndex + 1),
        trackChanged: true,
      );
    }
    if (state.repeatMode == RepeatMode.all) {
      return QueueTransition(
        state: state.copyWith(currentIndex: 0),
        trackChanged: true,
      );
    }
    return QueueTransition(state: state, ended: true);
  }

  /// Applies rule: seek to `0` if [elapsed] > 3s, else go back to the previous track (or wrap on [RepeatMode.all]).
  QueueTransition previous(QueueState state, Duration elapsed) {
    if (state.items.isEmpty) {
      return QueueTransition(state: state);
    }
    if (elapsed > previousSeekThreshold) {
      return QueueTransition(state: state, shouldSeekZero: true);
    }
    if (state.currentIndex > 0) {
      return QueueTransition(
        state: state.copyWith(currentIndex: state.currentIndex - 1),
        trackChanged: true,
      );
    }
    if (state.repeatMode == RepeatMode.all) {
      return QueueTransition(
        state: state.copyWith(currentIndex: state.items.length - 1),
        trackChanged: true,
      );
    }
    return QueueTransition(state: state, shouldSeekZero: true);
  }

  void _fisherYates(List<QueueItem> list, Random rng) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = rng.nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
  }
}
