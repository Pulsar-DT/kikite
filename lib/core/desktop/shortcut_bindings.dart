import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../l10n/l10n.dart';

/// All global in-app keyboard shortcut actions supported by Kikite.
enum ShortcutAction {
  playPause('playPause', 'Play / Pause'),
  seekBackward('seekBackward', 'Seek -5s'),
  seekForward('seekForward', 'Seek +5s'),
  seekBackwardLong('seekBackwardLong', 'Seek -10s'),
  seekForwardLong('seekForwardLong', 'Seek +10s'),
  previousTrack('previousTrack', 'Previous track'),
  nextTrack('nextTrack', 'Next track'),
  volumeUp('volumeUp', 'Volume +5%'),
  volumeDown('volumeDown', 'Volume -5%'),
  toggleMute('toggleMute', 'Mute / Unmute'),
  toggleShuffle('toggleShuffle', 'Toggle shuffle'),
  cycleRepeat('cycleRepeat', 'Cycle repeat mode'),
  toggleStar('toggleStar', 'Star / Favorite current track'),
  toggleLyrics('toggleLyrics', 'Toggle lyrics'),
  openTrackInfo('openTrackInfo', 'Track info & credits'),
  toggleQueue('toggleQueue', 'Toggle queue panel'),
  toggleExpandedPlayer('toggleExpandedPlayer', 'Toggle expanded / fullscreen player'),
  focusSearch('focusSearch', 'Focus search / filter'),
  commandPalette('commandPalette', 'Command Center / Search');

  const ShortcutAction(this.id, this.label);

  final String id;
  final String label;

  /// Localized label shown in Settings -> Desktop -> Keyboard Shortcuts.
  String localizedLabel(AppLocalizations l10n) => switch (this) {
    ShortcutAction.playPause => l10n.palettePlayPause,
    ShortcutAction.seekBackward => l10n.coreAShortcutSeekBack5s,
    ShortcutAction.seekForward => l10n.coreAShortcutSeekForward5s,
    ShortcutAction.seekBackwardLong => l10n.coreAShortcutSeekBack10s,
    ShortcutAction.seekForwardLong => l10n.coreAShortcutSeekForward10s,
    ShortcutAction.previousTrack => l10n.miscPreviousTrackLower,
    ShortcutAction.nextTrack => l10n.miscNextTrackLower,
    ShortcutAction.volumeUp => l10n.coreAShortcutVolumeUp,
    ShortcutAction.volumeDown => l10n.coreAShortcutVolumeDown,
    ShortcutAction.toggleMute => l10n.brwShortcutMuteUnmute,
    ShortcutAction.toggleShuffle => l10n.brwShortcutToggleShuffle,
    ShortcutAction.cycleRepeat => l10n.brwShortcutCycleRepeat,
    ShortcutAction.toggleStar => l10n.brwShortcutStarTrack,
    ShortcutAction.toggleLyrics => l10n.brwShortcutToggleLyrics,
    ShortcutAction.openTrackInfo => l10n.brwShortcutTrackInfo,
    ShortcutAction.toggleQueue => l10n.coreAShortcutToggleQueuePanel,
    ShortcutAction.toggleExpandedPlayer =>
      l10n.coreAShortcutToggleExpandedPlayer,
    ShortcutAction.focusSearch => l10n.brwShortcutFocusSearch,
    ShortcutAction.commandPalette => l10n.coreAShortcutCommandCenter,
  };

  static ShortcutAction? fromId(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final a in values) {
      if (a.id == raw) return a;
    }
    return null;
  }
}

/// A single key + modifier combination for a keyboard shortcut.
@immutable
class ShortcutKeyCombo {
  const ShortcutKeyCombo({
    required this.keyId,
    this.ctrlOrMeta = false,
    this.shift = false,
    this.alt = false,
  });

  final String keyId;
  final bool ctrlOrMeta;
  final bool shift;
  final bool alt;

  static final Map<String, LogicalKeyboardKey> _idToKey = {
    'space': LogicalKeyboardKey.space,
    'arrowLeft': LogicalKeyboardKey.arrowLeft,
    'arrowRight': LogicalKeyboardKey.arrowRight,
    'arrowUp': LogicalKeyboardKey.arrowUp,
    'arrowDown': LogicalKeyboardKey.arrowDown,
    'slash': LogicalKeyboardKey.slash,
    'escape': LogicalKeyboardKey.escape,
    'enter': LogicalKeyboardKey.enter,
    'backspace': LogicalKeyboardKey.backspace,
    'tab': LogicalKeyboardKey.tab,
    'comma': LogicalKeyboardKey.comma,
    'period': LogicalKeyboardKey.period,
    'minus': LogicalKeyboardKey.minus,
    'equal': LogicalKeyboardKey.equal,
    'bracketLeft': LogicalKeyboardKey.bracketLeft,
    'bracketRight': LogicalKeyboardKey.bracketRight,
    'keyA': LogicalKeyboardKey.keyA,
    'keyB': LogicalKeyboardKey.keyB,
    'keyC': LogicalKeyboardKey.keyC,
    'keyD': LogicalKeyboardKey.keyD,
    'keyE': LogicalKeyboardKey.keyE,
    'keyF': LogicalKeyboardKey.keyF,
    'keyG': LogicalKeyboardKey.keyG,
    'keyH': LogicalKeyboardKey.keyH,
    'keyI': LogicalKeyboardKey.keyI,
    'keyJ': LogicalKeyboardKey.keyJ,
    'keyK': LogicalKeyboardKey.keyK,
    'keyL': LogicalKeyboardKey.keyL,
    'keyM': LogicalKeyboardKey.keyM,
    'keyN': LogicalKeyboardKey.keyN,
    'keyO': LogicalKeyboardKey.keyO,
    'keyP': LogicalKeyboardKey.keyP,
    'keyQ': LogicalKeyboardKey.keyQ,
    'keyR': LogicalKeyboardKey.keyR,
    'keyS': LogicalKeyboardKey.keyS,
    'keyT': LogicalKeyboardKey.keyT,
    'keyU': LogicalKeyboardKey.keyU,
    'keyV': LogicalKeyboardKey.keyV,
    'keyW': LogicalKeyboardKey.keyW,
    'keyX': LogicalKeyboardKey.keyX,
    'keyY': LogicalKeyboardKey.keyY,
    'keyZ': LogicalKeyboardKey.keyZ,
    'digit0': LogicalKeyboardKey.digit0,
    'digit1': LogicalKeyboardKey.digit1,
    'digit2': LogicalKeyboardKey.digit2,
    'digit3': LogicalKeyboardKey.digit3,
    'digit4': LogicalKeyboardKey.digit4,
    'digit5': LogicalKeyboardKey.digit5,
    'digit6': LogicalKeyboardKey.digit6,
    'digit7': LogicalKeyboardKey.digit7,
    'digit8': LogicalKeyboardKey.digit8,
    'digit9': LogicalKeyboardKey.digit9,
  };

  static final Map<LogicalKeyboardKey, String> _keyToId = {
    for (final entry in _idToKey.entries) entry.value: entry.key,
  };

  static final Set<LogicalKeyboardKey> _modifierOnlyKeys = {
    LogicalKeyboardKey.shift,
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.control,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.meta,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
    LogicalKeyboardKey.alt,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
  };

  static String? idForLogicalKey(LogicalKeyboardKey key) => _keyToId[key];

  static bool isModifierKey(LogicalKeyboardKey key) =>
      _modifierOnlyKeys.contains(key);

  LogicalKeyboardKey? get logicalKey => _idToKey[keyId];

  /// Captures a [ShortcutKeyCombo] from a [KeyEvent], returning `null` if the
  /// key is a standalone modifier or unsupported key.
  static ShortcutKeyCombo? fromLogicalKey(
    LogicalKeyboardKey key, {
    bool ctrlOrMeta = false,
    bool shift = false,
    bool alt = false,
  }) {
    if (isModifierKey(key)) return null;
    final id = _keyToId[key];
    if (id == null) return null;
    return ShortcutKeyCombo(
      keyId: id,
      ctrlOrMeta: ctrlOrMeta,
      shift: shift,
      alt: alt,
    );
  }

  bool matches({
    required LogicalKeyboardKey key,
    required bool ctrlOrMetaPressed,
    required bool shiftPressed,
    required bool altPressed,
  }) {
    final target = logicalKey;
    if (target == null || key != target) return false;
    return ctrlOrMeta == ctrlOrMetaPressed &&
        shift == shiftPressed &&
        alt == altPressed;
  }

  String get displayLabel {
    final parts = <String>[
      if (ctrlOrMeta) 'Ctrl/Cmd',
      if (alt) 'Alt',
      if (shift) 'Shift',
      _keyDisplayName(keyId),
    ];
    return parts.join(' + ');
  }

  static String _keyDisplayName(String id) {
    if (id.startsWith('key') && id.length == 4) {
      return id.substring(3).toUpperCase();
    }
    if (id.startsWith('digit') && id.length == 6) {
      return id.substring(5);
    }
    return switch (id) {
      'space' => 'Space',
      'arrowLeft' => 'Left',
      'arrowRight' => 'Right',
      'arrowUp' => 'Up',
      'arrowDown' => 'Down',
      'slash' => '/',
      'escape' => 'Esc',
      'enter' => 'Enter',
      'backspace' => 'Backspace',
      'tab' => 'Tab',
      'comma' => ',',
      'period' => '.',
      'minus' => '-',
      'equal' => '=',
      'bracketLeft' => '[',
      'bracketRight' => ']',
      _ => id,
    };
  }

  Map<String, dynamic> toJson() => {
    'keyId': keyId,
    if (ctrlOrMeta) 'ctrlOrMeta': true,
    if (shift) 'shift': true,
    if (alt) 'alt': true,
  };

  factory ShortcutKeyCombo.fromJson(Map<String, dynamic> json) {
    return ShortcutKeyCombo(
      keyId: (json['keyId'] ?? '').toString(),
      ctrlOrMeta: json['ctrlOrMeta'] == true,
      shift: json['shift'] == true,
      alt: json['alt'] == true,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ShortcutKeyCombo) return false;
    return keyId == other.keyId &&
        ctrlOrMeta == other.ctrlOrMeta &&
        shift == other.shift &&
        alt == other.alt;
  }

  @override
  int get hashCode => Object.hash(keyId, ctrlOrMeta, shift, alt);

  @override
  String toString() => 'ShortcutKeyCombo($displayLabel)';
}

/// Immutable mapping of [ShortcutAction]s to default + user-remapped key combos.
@immutable
class ShortcutBindings {
  const ShortcutBindings({this.overrides = const {}});

  static const ShortcutBindings defaults = ShortcutBindings();

  static const Map<ShortcutAction, ShortcutKeyCombo> defaultMap = {
    ShortcutAction.playPause: ShortcutKeyCombo(keyId: 'space'),
    ShortcutAction.seekBackward: ShortcutKeyCombo(keyId: 'arrowLeft'),
    ShortcutAction.seekForward: ShortcutKeyCombo(keyId: 'arrowRight'),
    ShortcutAction.seekBackwardLong: ShortcutKeyCombo(keyId: 'keyJ'),
    ShortcutAction.seekForwardLong: ShortcutKeyCombo(keyId: 'keyL'),
    ShortcutAction.previousTrack: ShortcutKeyCombo(
      keyId: 'arrowLeft',
      shift: true,
    ),
    ShortcutAction.nextTrack: ShortcutKeyCombo(
      keyId: 'arrowRight',
      shift: true,
    ),
    ShortcutAction.volumeUp: ShortcutKeyCombo(keyId: 'arrowUp'),
    ShortcutAction.volumeDown: ShortcutKeyCombo(keyId: 'arrowDown'),
    ShortcutAction.toggleMute: ShortcutKeyCombo(keyId: 'keyM'),
    ShortcutAction.toggleShuffle: ShortcutKeyCombo(keyId: 'keyS'),
    ShortcutAction.cycleRepeat: ShortcutKeyCombo(keyId: 'keyR'),
    ShortcutAction.toggleStar: ShortcutKeyCombo(keyId: 'keyH'),
    ShortcutAction.toggleLyrics: ShortcutKeyCombo(keyId: 'keyY'),
    ShortcutAction.openTrackInfo: ShortcutKeyCombo(keyId: 'keyI'),
    ShortcutAction.toggleQueue: ShortcutKeyCombo(keyId: 'keyQ'),
    ShortcutAction.toggleExpandedPlayer: ShortcutKeyCombo(keyId: 'keyF'),
    ShortcutAction.focusSearch: ShortcutKeyCombo(
      keyId: 'keyF',
      ctrlOrMeta: true,
    ),
    ShortcutAction.commandPalette: ShortcutKeyCombo(
      keyId: 'keyK',
      ctrlOrMeta: true,
    ),
  };

  /// User-customized shortcut overrides keyed by [ShortcutAction].
  final Map<ShortcutAction, ShortcutKeyCombo> overrides;

  bool get hasCustomizations => overrides.isNotEmpty;

  bool isCustomized(ShortcutAction action) => overrides.containsKey(action);

  ShortcutKeyCombo comboFor(ShortcutAction action) =>
      overrides[action] ?? defaultMap[action]!;

  /// Finds the first [ShortcutAction] matching the pressed key + modifiers.
  ShortcutAction? matchKey({
    required LogicalKeyboardKey key,
    required bool ctrlOrMeta,
    required bool shift,
    required bool alt,
  }) {
    for (final action in ShortcutAction.values) {
      if (comboFor(action).matches(
        key: key,
        ctrlOrMetaPressed: ctrlOrMeta,
        shiftPressed: shift,
        altPressed: alt,
      )) {
        return action;
      }
    }
    return null;
  }

  /// Returns updated bindings with [action] mapped to [combo].
  /// If [combo] equals the default for [action], removes the custom override.
  ShortcutBindings withBinding(
    ShortcutAction action,
    ShortcutKeyCombo combo,
  ) {
    final next = Map<ShortcutAction, ShortcutKeyCombo>.of(overrides);
    if (defaultMap[action] == combo) {
      next.remove(action);
    } else {
      next[action] = combo;
    }
    return ShortcutBindings(
      overrides: Map<ShortcutAction, ShortcutKeyCombo>.unmodifiable(next),
    );
  }

  /// Restores [action] to its default binding.
  ShortcutBindings resetAction(ShortcutAction action) {
    if (!overrides.containsKey(action)) return this;
    final next = Map<ShortcutAction, ShortcutKeyCombo>.of(overrides)
      ..remove(action);
    return ShortcutBindings(
      overrides: Map<ShortcutAction, ShortcutKeyCombo>.unmodifiable(next),
    );
  }

  /// Restores all shortcuts to built-in defaults.
  ShortcutBindings resetToDefaults() => defaults;

  Map<String, dynamic> toJson() => {
    for (final entry in overrides.entries) entry.key.id: entry.value.toJson(),
  };

  String encodeJson() => jsonEncode(toJson());

  factory ShortcutBindings.fromJson(Map<String, dynamic> json) {
    final parsed = <ShortcutAction, ShortcutKeyCombo>{};
    for (final entry in json.entries) {
      final action = ShortcutAction.fromId(entry.key);
      if (action == null) continue;
      final val = entry.value;
      if (val is Map<String, dynamic>) {
        final combo = ShortcutKeyCombo.fromJson(val);
        if (combo.logicalKey != null && defaultMap[action] != combo) {
          parsed[action] = combo;
        }
      }
    }
    return ShortcutBindings(
      overrides: Map<ShortcutAction, ShortcutKeyCombo>.unmodifiable(parsed),
    );
  }

  static ShortcutBindings decodeJson(String? raw) {
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) return defaults;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        return ShortcutBindings.fromJson(decoded);
      }
    } catch (_) {}
    return defaults;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ShortcutBindings) return false;
    if (overrides.length != other.overrides.length) return false;
    for (final entry in overrides.entries) {
      if (other.overrides[entry.key] != entry.value) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAllUnordered(
    overrides.entries.map((e) => Object.hash(e.key, e.value)),
  );
}
