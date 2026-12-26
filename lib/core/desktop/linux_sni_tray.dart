import 'dart:async';
import 'dart:io';
import 'dart:ui' show Locale;

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:kikite/core/logging/app_logger.dart';
import 'package:path/path.dart' as p;

import '../../l10n/l10n.dart';

void _logSniDebug(String message) {
  if (kDebugMode) {
    debugPrint(AppLogger.redactText('[sni-tray] $message'));
  }
}

/// Immutable snapshot driving the Linux StatusNotifierItem tray tooltip & menu.
@immutable
class LinuxSniTrayState {
  const LinuxSniTrayState({
    this.nowPlaying = 'Not Playing',
    this.hasTrack = false,
    this.playing = false,
    this.isStarred = false,
    this.canStar = true,
    this.windowVisible = true,
  });

  final String nowPlaying;
  final bool hasTrack;
  final bool playing;
  final bool isStarred;
  final bool canStar;
  final bool windowVisible;

  LinuxSniTrayState copyWith({
    String? nowPlaying,
    bool? hasTrack,
    bool? playing,
    bool? isStarred,
    bool? canStar,
    bool? windowVisible,
  }) => LinuxSniTrayState(
    nowPlaying: nowPlaying ?? this.nowPlaying,
    hasTrack: hasTrack ?? this.hasTrack,
    playing: playing ?? this.playing,
    isStarred: isStarred ?? this.isStarred,
    canStar: canStar ?? this.canStar,
    windowVisible: windowVisible ?? this.windowVisible,
  );

  @override
  bool operator ==(Object other) =>
      other is LinuxSniTrayState &&
      other.nowPlaying == nowPlaying &&
      other.hasTrack == hasTrack &&
      other.playing == playing &&
      other.isStarred == isStarred &&
      other.canStar == canStar &&
      other.windowVisible == windowVisible;

  @override
  int get hashCode => Object.hash(
    nowPlaying,
    hasTrack,
    playing,
    isStarred,
    canStar,
    windowVisible,
  );
}

/// Action callbacks dispatched from the Linux StatusNotifierItem tray & menu.
@immutable
class LinuxSniTrayHandlers {
  const LinuxSniTrayHandlers({
    required this.onPlayPause,
    required this.onPrevious,
    required this.onNext,
    required this.onToggleFavorite,
    required this.onToggleWindow,
    required this.onQuit,
  });

  final Future<void> Function() onPlayPause;
  final Future<void> Function() onPrevious;
  final Future<void> Function() onNext;
  final Future<void> Function() onToggleFavorite;
  final Future<void> Function() onToggleWindow;
  final Future<void> Function() onQuit;
}

/// Localized labels used for the Linux StatusNotifierItem tray tooltip & menu.
@immutable
class LinuxSniTrayLabels {
  const LinuxSniTrayLabels({
    required this.notPlaying,
    required this.play,
    required this.pause,
    required this.playPause,
    required this.previousTrack,
    required this.nextTrack,
    required this.addToFavorites,
    required this.removeFromFavorites,
    required this.showKikite,
    required this.hideKikite,
    required this.quit,
    required this.appTitle,
    required this.tooltipDefault,
  });

  factory LinuxSniTrayLabels.fromL10n(AppLocalizations l10n) =>
      LinuxSniTrayLabels(
        notPlaying: l10n.coreATrayNotPlaying,
        play: l10n.commonPlay,
        pause: l10n.commonPause,
        playPause: l10n.palettePlayPause,
        previousTrack: l10n.palettePreviousTrack,
        nextTrack: l10n.paletteNextTrack,
        addToFavorites: l10n.coreATrayAddToFavorites,
        removeFromFavorites: l10n.coreATrayRemoveFromFavorites,
        showKikite: l10n.coreATrayShowKikite,
        hideKikite: l10n.coreATrayHideKikite,
        quit: l10n.coreATrayQuit,
        appTitle: l10n.appTitle,
        tooltipDefault: l10n.coreATrayTooltipDefault,
      );

  final String notPlaying;
  final String play;
  final String pause;
  final String playPause;
  final String previousTrack;
  final String nextTrack;
  final String addToFavorites;
  final String removeFromFavorites;
  final String showKikite;
  final String hideKikite;
  final String quit;
  final String appTitle;
  final String tooltipDefault;

  @override
  bool operator ==(Object other) =>
      other is LinuxSniTrayLabels &&
      other.notPlaying == notPlaying &&
      other.play == play &&
      other.pause == pause &&
      other.playPause == playPause &&
      other.previousTrack == previousTrack &&
      other.nextTrack == nextTrack &&
      other.addToFavorites == addToFavorites &&
      other.removeFromFavorites == removeFromFavorites &&
      other.showKikite == showKikite &&
      other.hideKikite == hideKikite &&
      other.quit == quit &&
      other.appTitle == appTitle &&
      other.tooltipDefault == tooltipDefault;

  @override
  int get hashCode => Object.hash(
    notPlaying,
    play,
    pause,
    playPause,
    previousTrack,
    nextTrack,
    addToFavorites,
    removeFromFavorites,
    showKikite,
    hideKikite,
    quit,
    appTitle,
    tooltipDefault,
  );
}

/// Pure-Dart freedesktop/KDE StatusNotifierItem (`org.kde.StatusNotifierItem`)
/// + Canonical DBusMenu (`com.canonical.dbusmenu`) tray service for Linux
/// Wayland (GNOME AppIndicator, KDE Plasma, Hyprland/Waybar, Sway) and X11
/// desktops running a StatusNotifierWatcher.
class LinuxSniTrayService {
  LinuxSniTrayService({
    required this.handlers,
    String? iconName,
    String? iconThemePath,
    LinuxSniTrayLabels? labels,
    AppLocalizations? l10n,
  }) : _iconName = iconName ?? _resolveDefaultIcon().$1,
       _iconThemePath = iconThemePath ?? _resolveDefaultIcon().$2,
       _labels =
           labels ??
           LinuxSniTrayLabels.fromL10n(
             l10n ?? lookupAppLocalizations(const Locale('en')),
           );

  static const String watcherBusName = 'org.kde.StatusNotifierWatcher';
  static const String watcherObjectPath = '/StatusNotifierWatcher';
  static const String watcherInterface = 'org.kde.StatusNotifierWatcher';
  static const String itemObjectPath = '/StatusNotifierItem';
  static const String itemInterface = 'org.kde.StatusNotifierItem';
  static const String menuObjectPath = '/MenuBar';
  static const String menuInterface = 'com.canonical.dbusmenu';

  static const int menuIdRoot = 0;
  static const int menuIdNowPlaying = 1;
  static const int menuIdSep1 = 2;
  static const int menuIdPlayPause = 3;
  static const int menuIdPrevious = 4;
  static const int menuIdNext = 5;
  static const int menuIdToggleFavorite = 6;
  static const int menuIdSep2 = 7;
  static const int menuIdShowHide = 8;
  static const int menuIdSep3 = 9;
  static const int menuIdQuit = 10;

  static int _instanceCounter = 0;

  final LinuxSniTrayHandlers handlers;
  final String _iconName;
  final String _iconThemePath;

  DBusClient? _client;
  _SniItemDBusObject? _itemObject;
  _DbusMenuDBusObject? _menuObject;
  // ignore: cancel_subscriptions - cancelled cleanly in stop()
  StreamSubscription<DBusNameOwnerChangedEvent>? _ownerSub;
  String? _busName;
  LinuxSniTrayState _state = const LinuxSniTrayState();
  LinuxSniTrayLabels _labels;
  int _revision = 1;
  bool _running = false;
  bool _disposed = false;

  bool get isRunning => _running;
  LinuxSniTrayState get state => _state;
  LinuxSniTrayLabels get labels => _labels;
  int get revision => _revision;

  static (String, String) _resolveDefaultIcon() {
    if (!kIsWeb && Platform.isLinux) {
      try {
        final exeDir = p.dirname(Platform.resolvedExecutable);
        final iconDir = p.join(
          exeDir,
          'data',
          'flutter_assets',
          'assets',
          'icons',
        );
        if (File(p.join(iconDir, 'kikite.png')).existsSync()) {
          return ('kikite', iconDir);
        }
      } catch (_) {}
    }
    return ('audio-x-generic', '');
  }

  /// Creates the SNI item D-Bus object for unit testing without a live bus.
  @visibleForTesting
  DBusObject createItemDBusObjectForTesting() => _SniItemDBusObject(this);

  /// Creates the DBusMenu D-Bus object for unit testing without a live bus.
  @visibleForTesting
  DBusObject createMenuDBusObjectForTesting() => _DbusMenuDBusObject(this);

  /// Connects to the session D-Bus and registers with `org.kde.StatusNotifierWatcher`.
  ///
  /// Returns `true` when SNI registration succeeded, or `false` when no
  /// `StatusNotifierWatcher` is available (allowing callers to fall back to
  /// GTK `GtkStatusIcon`).
  Future<bool> start() async {
    if (_running) return true;
    if (_disposed || kIsWeb || !Platform.isLinux) return false;

    DBusClient? client;
    _SniItemDBusObject? itemObj;
    _DbusMenuDBusObject? menuObj;
    var itemRegistered = false;
    var menuRegistered = false;
    String? ownedName;

    Future<void> cleanupUnpublished() async {
      final activeClient = client;
      if (activeClient == null || identical(_client, activeClient)) return;
      if (itemRegistered && itemObj != null) {
        try {
          await activeClient.unregisterObject(itemObj);
        } catch (_) {}
      }
      if (menuRegistered && menuObj != null) {
        try {
          await activeClient.unregisterObject(menuObj);
        } catch (_) {}
      }
      final activeOwnedName = ownedName;
      if (activeOwnedName != null &&
          activeOwnedName.startsWith('org.kde.StatusNotifierItem-')) {
        try {
          await activeClient.releaseName(activeOwnedName);
        } catch (_) {}
      }
      try {
        await activeClient.close();
      } catch (_) {}
    }

    try {
      client = DBusClient.session();
      final hasWatcher = await client.nameHasOwner(watcherBusName);
      if (!hasWatcher || _disposed) {
        await cleanupUnpublished();
        return false;
      }

      final seq = ++_instanceCounter;
      final requestedName = 'org.kde.StatusNotifierItem-$pid-$seq';
      itemObj = _SniItemDBusObject(this);
      menuObj = _DbusMenuDBusObject(this);

      await client.registerObject(itemObj);
      itemRegistered = true;
      if (_disposed) {
        await cleanupUnpublished();
        return false;
      }
      await client.registerObject(menuObj);
      menuRegistered = true;
      if (_disposed) {
        await cleanupUnpublished();
        return false;
      }

      String serviceName = requestedName;
      try {
        final reply = await client.requestName(
          requestedName,
          flags: {DBusRequestNameFlag.replaceExisting},
        );
        if (reply == DBusRequestNameReply.primaryOwner ||
            reply == DBusRequestNameReply.alreadyOwner) {
          ownedName = requestedName;
        } else {
          serviceName = client.uniqueName;
        }
      } catch (_) {
        serviceName = client.uniqueName;
      }
      if (_disposed) {
        await cleanupUnpublished();
        return false;
      }

      await _registerWithWatcher(client, serviceName);
      if (_disposed) {
        await cleanupUnpublished();
        return false;
      }

      final activeClient = client;
      _client = activeClient;
      _itemObject = itemObj;
      _menuObject = menuObj;
      _busName = serviceName;
      _running = true;

      _ownerSub = activeClient.nameOwnerChanged.listen((event) {
        if (event.name == watcherBusName &&
            event.newOwner != null &&
            event.newOwner!.isNotEmpty &&
            _running &&
            !_disposed) {
          unawaited(
            _registerWithWatcher(activeClient, serviceName).catchError((
              Object e,
            ) {
              _logSniDebug(
                'Re-registration with StatusNotifierWatcher failed: $e',
              );
            }),
          );
        }
      });

      return true;
    } catch (e) {
      _logSniDebug('StatusNotifierItem unavailable; falling back: $e');
      await cleanupUnpublished();
      await stop();
      return false;
    }
  }

  Future<void> _registerWithWatcher(
    DBusClient client,
    String serviceName,
  ) async {
    try {
      final watcher = DBusRemoteObject(
        client,
        name: watcherBusName,
        path: DBusObjectPath(watcherObjectPath),
      );
      await watcher.callMethod(
        watcherInterface,
        'RegisterStatusNotifierItem',
        [DBusString(serviceName)],
      );
    } catch (e) {
      _logSniDebug('Failed to register with StatusNotifierWatcher: $e');
      rethrow;
    }
  }

  /// Updates localized tray menu and tooltip labels and notifies SNI hosts.
  Future<void> updateLabels(LinuxSniTrayLabels next) async {
    if (_labels == next) return;
    _labels = next;
    _revision++;
    if (!_running || _disposed) return;

    final menuObj = _menuObject;
    if (menuObj != null) {
      try {
        await menuObj.emitSignal(menuInterface, 'LayoutUpdated', [
          DBusUint32(_revision),
          const DBusInt32(menuIdRoot),
        ]);
      } catch (e) {
        _logSniDebug('Failed to emit dbusmenu LayoutUpdated: $e');
      }
    }
    final itemObj = _itemObject;
    if (itemObj != null) {
      try {
        await itemObj.emitSignal(itemInterface, 'NewToolTip', const []);
      } catch (e) {
        _logSniDebug('Failed to emit SNI NewToolTip: $e');
      }
    }
  }

  /// Updates the tray menu and tooltip state and notifies SNI hosts.
  Future<void> updateState(LinuxSniTrayState next) async {
    if (_state == next) return;
    _state = next;
    _revision++;
    if (!_running || _disposed) return;

    final menuObj = _menuObject;
    if (menuObj != null) {
      try {
        await menuObj.emitSignal(menuInterface, 'LayoutUpdated', [
          DBusUint32(_revision),
          const DBusInt32(menuIdRoot),
        ]);
      } catch (e) {
        _logSniDebug('Failed to emit dbusmenu LayoutUpdated: $e');
      }
    }
    final itemObj = _itemObject;
    if (itemObj != null) {
      try {
        await itemObj.emitSignal(itemInterface, 'NewToolTip', const []);
      } catch (e) {
        _logSniDebug('Failed to emit SNI NewToolTip: $e');
      }
    }
  }

  /// Unregisters the StatusNotifierItem and closes its session D-Bus connection.
  Future<void> stop() async {
    final client = _client;
    final itemObj = _itemObject;
    final menuObj = _menuObject;
    final busName = _busName;
    final ownerSub = _ownerSub;

    _client = null;
    _itemObject = null;
    _menuObject = null;
    _busName = null;
    _ownerSub = null;
    _running = false;

    await ownerSub?.cancel();
    if (client != null) {
      if (itemObj != null) {
        try {
          await client.unregisterObject(itemObj);
        } catch (_) {}
      }
      if (menuObj != null) {
        try {
          await client.unregisterObject(menuObj);
        } catch (_) {}
      }
      if (busName != null && busName.startsWith('org.kde.StatusNotifierItem-')) {
        try {
          await client.releaseName(busName);
        } catch (_) {}
      }
      try {
        await client.close();
      } catch (_) {}
    }
  }

  Future<void> dispose() async {
    _disposed = true;
    await stop();
  }

  /// Builds the ordered list of menu item definitions for the current [_state].
  @visibleForTesting
  List<(int, Map<String, DBusValue>)> buildMenuItems() {
    final s = _state;
    final l = _labels;
    final rawNowPlaying = s.nowPlaying.trim();
    final nowPlayingLabel = s.hasTrack && rawNowPlaying.isNotEmpty
        ? rawNowPlaying
        : (rawNowPlaying.isNotEmpty && rawNowPlaying != 'Not Playing'
              ? rawNowPlaying
              : l.notPlaying);
    final playPauseLabel =
        s.hasTrack ? (s.playing ? l.pause : l.play) : l.playPause;
    final favLabel =
        s.isStarred ? l.removeFromFavorites : l.addToFavorites;
    final showHideLabel = s.windowVisible ? l.hideKikite : l.showKikite;

    return [
      (
        menuIdNowPlaying,
        <String, DBusValue>{
          'label': DBusString(nowPlayingLabel),
          'enabled': const DBusBoolean(false),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdSep1,
        <String, DBusValue>{
          'type': const DBusString('separator'),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdPlayPause,
        <String, DBusValue>{
          'label': DBusString(playPauseLabel),
          'enabled': DBusBoolean(s.hasTrack),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdPrevious,
        <String, DBusValue>{
          'label': DBusString(l.previousTrack),
          'enabled': DBusBoolean(s.hasTrack),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdNext,
        <String, DBusValue>{
          'label': DBusString(l.nextTrack),
          'enabled': DBusBoolean(s.hasTrack),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdToggleFavorite,
        <String, DBusValue>{
          'label': DBusString(favLabel),
          'enabled': DBusBoolean(s.hasTrack && s.canStar),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdSep2,
        <String, DBusValue>{
          'type': const DBusString('separator'),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdShowHide,
        <String, DBusValue>{
          'label': DBusString(showHideLabel),
          'enabled': const DBusBoolean(true),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdSep3,
        <String, DBusValue>{
          'type': const DBusString('separator'),
          'visible': const DBusBoolean(true),
        },
      ),
      (
        menuIdQuit,
        <String, DBusValue>{
          'label': DBusString(l.quit),
          'enabled': const DBusBoolean(true),
          'visible': const DBusBoolean(true),
        },
      ),
    ];
  }

  Future<void> _dispatchMenuItem(int id) async {
    switch (id) {
      case menuIdPlayPause:
        await handlers.onPlayPause();
      case menuIdPrevious:
        await handlers.onPrevious();
      case menuIdNext:
        await handlers.onNext();
      case menuIdToggleFavorite:
        await handlers.onToggleFavorite();
      case menuIdShowHide:
        await handlers.onToggleWindow();
      case menuIdQuit:
        await handlers.onQuit();
      default:
        break;
    }
  }
}

class _SniItemDBusObject extends DBusObject {
  _SniItemDBusObject(this._service)
    : super(DBusObjectPath(LinuxSniTrayService.itemObjectPath));

  final LinuxSniTrayService _service;

  @override
  List<DBusIntrospectInterface> introspect() => [
    DBusIntrospectInterface(
      LinuxSniTrayService.itemInterface,
      methods: [
        DBusIntrospectMethod(
          'ContextMenu',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'x'),
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'y'),
          ],
        ),
        DBusIntrospectMethod(
          'Activate',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'x'),
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'y'),
          ],
        ),
        DBusIntrospectMethod(
          'SecondaryActivate',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'x'),
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'y'),
          ],
        ),
        DBusIntrospectMethod(
          'Scroll',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'delta'),
            DBusIntrospectArgument(DBusSignature('s'), DBusArgumentDirection.in_, name: 'orientation'),
          ],
        ),
      ],
      signals: [
        DBusIntrospectSignal('NewTitle'),
        DBusIntrospectSignal('NewIcon'),
        DBusIntrospectSignal('NewAttentionIcon'),
        DBusIntrospectSignal('NewOverlayIcon'),
        DBusIntrospectSignal('NewToolTip'),
        DBusIntrospectSignal(
          'NewStatus',
          args: [
            DBusIntrospectArgument(DBusSignature('s'), DBusArgumentDirection.out, name: 'status'),
          ],
        ),
      ],
      properties: [
        DBusIntrospectProperty('Category', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('Id', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('Title', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('Status', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('WindowId', DBusSignature('u'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('IconName', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('IconThemePath', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('IconPixmap', DBusSignature('a(iiay)'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('OverlayIconName', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('OverlayIconPixmap', DBusSignature('a(iiay)'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('AttentionIconName', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('AttentionIconPixmap', DBusSignature('a(iiay)'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('AttentionMovieName', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('ToolTip', DBusSignature('(sa(iiay)ss)'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('ItemIsMenu', DBusSignature('b'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('Menu', DBusSignature('o'), access: DBusPropertyAccess.read),
      ],
    ),
  ];

  Map<String, DBusValue> _properties() {
    final emptyPixmaps = DBusArray(DBusSignature('(iiay)'), const []);
    final l = _service._labels;
    final tooltipBody = _service._state.hasTrack
        ? _service._state.nowPlaying
        : l.tooltipDefault;
    return {
      'Category': const DBusString('ApplicationStatus'),
      'Id': const DBusString('kikite'),
      'Title': DBusString(l.appTitle),
      'Status': const DBusString('Active'),
      'WindowId': const DBusUint32(0),
      'IconName': DBusString(_service._iconName),
      'IconThemePath': DBusString(_service._iconThemePath),
      'IconPixmap': emptyPixmaps,
      'OverlayIconName': const DBusString(''),
      'OverlayIconPixmap': emptyPixmaps,
      'AttentionIconName': const DBusString(''),
      'AttentionIconPixmap': emptyPixmaps,
      'AttentionMovieName': const DBusString(''),
      'ToolTip': DBusStruct([
        DBusString(_service._iconName),
        emptyPixmaps,
        DBusString(l.appTitle),
        DBusString(tooltipBody),
      ]),
      'ItemIsMenu': const DBusBoolean(false),
      'Menu': DBusObjectPath(LinuxSniTrayService.menuObjectPath),
    };
  }

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    if (interface != LinuxSniTrayService.itemInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    final val = _properties()[name];
    if (val == null) return DBusMethodErrorResponse.unknownProperty();
    return DBusGetPropertyResponse(val);
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async {
    if (interface != LinuxSniTrayService.itemInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    return DBusGetAllPropertiesResponse(_properties());
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != LinuxSniTrayService.itemInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (methodCall.name) {
      case 'Activate':
        await _service.handlers.onToggleWindow();
        return DBusMethodSuccessResponse();
      case 'SecondaryActivate':
        await _service.handlers.onPlayPause();
        return DBusMethodSuccessResponse();
      case 'ContextMenu':
      case 'Scroll':
        return DBusMethodSuccessResponse();
      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}

class _DbusMenuDBusObject extends DBusObject {
  _DbusMenuDBusObject(this._service)
    : super(DBusObjectPath(LinuxSniTrayService.menuObjectPath));

  final LinuxSniTrayService _service;

  @override
  List<DBusIntrospectInterface> introspect() => [
    DBusIntrospectInterface(
      LinuxSniTrayService.menuInterface,
      methods: [
        DBusIntrospectMethod(
          'GetLayout',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'parentId'),
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'recursionDepth'),
            DBusIntrospectArgument(DBusSignature('as'), DBusArgumentDirection.in_, name: 'propertyNames'),
            DBusIntrospectArgument(DBusSignature('u'), DBusArgumentDirection.out, name: 'revision'),
            DBusIntrospectArgument(DBusSignature('(ia{sv}av)'), DBusArgumentDirection.out, name: 'layout'),
          ],
        ),
        DBusIntrospectMethod(
          'GetGroupProperties',
          args: [
            DBusIntrospectArgument(DBusSignature('ai'), DBusArgumentDirection.in_, name: 'ids'),
            DBusIntrospectArgument(DBusSignature('as'), DBusArgumentDirection.in_, name: 'propertyNames'),
            DBusIntrospectArgument(DBusSignature('a(ia{sv})'), DBusArgumentDirection.out, name: 'properties'),
          ],
        ),
        DBusIntrospectMethod(
          'GetProperty',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'id'),
            DBusIntrospectArgument(DBusSignature('s'), DBusArgumentDirection.in_, name: 'name'),
            DBusIntrospectArgument(DBusSignature('v'), DBusArgumentDirection.out, name: 'value'),
          ],
        ),
        DBusIntrospectMethod(
          'Event',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'id'),
            DBusIntrospectArgument(DBusSignature('s'), DBusArgumentDirection.in_, name: 'eventId'),
            DBusIntrospectArgument(DBusSignature('v'), DBusArgumentDirection.in_, name: 'data'),
            DBusIntrospectArgument(DBusSignature('u'), DBusArgumentDirection.in_, name: 'timestamp'),
          ],
        ),
        DBusIntrospectMethod(
          'EventGroup',
          args: [
            DBusIntrospectArgument(DBusSignature('a(isvu)'), DBusArgumentDirection.in_, name: 'events'),
            DBusIntrospectArgument(DBusSignature('ai'), DBusArgumentDirection.out, name: 'idErrors'),
          ],
        ),
        DBusIntrospectMethod(
          'AboutToShow',
          args: [
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.in_, name: 'id'),
            DBusIntrospectArgument(DBusSignature('b'), DBusArgumentDirection.out, name: 'needUpdate'),
          ],
        ),
        DBusIntrospectMethod(
          'AboutToShowGroup',
          args: [
            DBusIntrospectArgument(DBusSignature('ai'), DBusArgumentDirection.in_, name: 'ids'),
            DBusIntrospectArgument(DBusSignature('ai'), DBusArgumentDirection.out, name: 'updatesNeeded'),
            DBusIntrospectArgument(DBusSignature('ai'), DBusArgumentDirection.out, name: 'idErrors'),
          ],
        ),
      ],
      signals: [
        DBusIntrospectSignal(
          'LayoutUpdated',
          args: [
            DBusIntrospectArgument(DBusSignature('u'), DBusArgumentDirection.out, name: 'revision'),
            DBusIntrospectArgument(DBusSignature('i'), DBusArgumentDirection.out, name: 'parent'),
          ],
        ),
        DBusIntrospectSignal(
          'ItemsPropertiesUpdated',
          args: [
            DBusIntrospectArgument(DBusSignature('a(ia{sv})'), DBusArgumentDirection.out, name: 'updatedProps'),
            DBusIntrospectArgument(DBusSignature('a(ias)'), DBusArgumentDirection.out, name: 'removedProps'),
          ],
        ),
      ],
      properties: [
        DBusIntrospectProperty('Version', DBusSignature('u'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('TextDirection', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('Status', DBusSignature('s'), access: DBusPropertyAccess.read),
        DBusIntrospectProperty('IconThemePath', DBusSignature('as'), access: DBusPropertyAccess.read),
      ],
    ),
  ];

  Map<String, DBusValue> _properties() => {
    'Version': const DBusUint32(3),
    'TextDirection': const DBusString('ltr'),
    'Status': const DBusString('normal'),
    'IconThemePath': DBusArray.string(
      _service._iconThemePath.isNotEmpty
          ? <String>[_service._iconThemePath]
          : const <String>[],
    ),
  };

  @override
  Future<DBusMethodResponse> getProperty(String interface, String name) async {
    if (interface != LinuxSniTrayService.menuInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    final val = _properties()[name];
    if (val == null) return DBusMethodErrorResponse.unknownProperty();
    return DBusGetPropertyResponse(val);
  }

  @override
  Future<DBusMethodResponse> getAllProperties(String interface) async {
    if (interface != LinuxSniTrayService.menuInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    return DBusGetAllPropertiesResponse(_properties());
  }

  static Map<String, DBusValue> _filterProps(
    Map<String, DBusValue> props,
    Set<String> propertyNames,
  ) {
    if (propertyNames.isEmpty) return props;
    return {
      for (final entry in props.entries)
        if (propertyNames.contains(entry.key)) entry.key: entry.value,
    };
  }

  @override
  Future<DBusMethodResponse> handleMethodCall(DBusMethodCall methodCall) async {
    if (methodCall.interface != LinuxSniTrayService.menuInterface) {
      return DBusMethodErrorResponse.unknownInterface();
    }
    switch (methodCall.name) {
      case 'GetLayout':
        if (methodCall.values.length < 3 ||
            methodCall.values[0] is! DBusInt32 ||
            methodCall.values[1] is! DBusInt32 ||
            methodCall.values[2] is! DBusArray) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final parentId = (methodCall.values[0] as DBusInt32).value;
        final recursionDepth = (methodCall.values[1] as DBusInt32).value;
        final propNames = (methodCall.values[2] as DBusArray).children
            .whereType<DBusString>()
            .map((s) => s.value)
            .toSet();
        final items = _service.buildMenuItems();

        if (parentId == LinuxSniTrayService.menuIdRoot) {
          final rootProps = _filterProps(
            const <String, DBusValue>{
              'children-display': DBusString('submenu'),
            },
            propNames,
          );
          final childValues = recursionDepth == 0
              ? const <DBusValue>[]
              : [
                  for (final (id, props) in items)
                    DBusStruct([
                      DBusInt32(id),
                      DBusDict.stringVariant(_filterProps(props, propNames)),
                      DBusArray.variant(const []),
                    ]),
                ];
          final layout = DBusStruct([
            const DBusInt32(LinuxSniTrayService.menuIdRoot),
            DBusDict.stringVariant(rootProps),
            DBusArray.variant(childValues),
          ]);
          return DBusMethodSuccessResponse([
            DBusUint32(_service._revision),
            layout,
          ]);
        }

        for (final (id, props) in items) {
          if (id == parentId) {
            final layout = DBusStruct([
              DBusInt32(id),
              DBusDict.stringVariant(_filterProps(props, propNames)),
              DBusArray.variant(const []),
            ]);
            return DBusMethodSuccessResponse([
              DBusUint32(_service._revision),
              layout,
            ]);
          }
        }
        return DBusMethodErrorResponse.invalidArgs('Unknown menu item id');

      case 'GetGroupProperties':
        if (methodCall.values.length < 2 ||
            methodCall.values[0] is! DBusArray ||
            methodCall.values[1] is! DBusArray) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final requestedIds = (methodCall.values[0] as DBusArray).children
            .whereType<DBusInt32>()
            .map((v) => v.value)
            .toSet();
        final propNames = (methodCall.values[1] as DBusArray).children
            .whereType<DBusString>()
            .map((s) => s.value)
            .toSet();
        final items = _service.buildMenuItems();
        final out = <DBusValue>[
          if (requestedIds.isEmpty ||
              requestedIds.contains(LinuxSniTrayService.menuIdRoot))
            DBusStruct([
              const DBusInt32(LinuxSniTrayService.menuIdRoot),
              DBusDict.stringVariant(
                _filterProps(
                  const {'children-display': DBusString('submenu')},
                  propNames,
                ),
              ),
            ]),
          for (final (id, props) in items)
            if (requestedIds.isEmpty || requestedIds.contains(id))
              DBusStruct([
                DBusInt32(id),
                DBusDict.stringVariant(_filterProps(props, propNames)),
              ]),
        ];
        return DBusMethodSuccessResponse([
          DBusArray(DBusSignature('(ia{sv})'), out),
        ]);

      case 'GetProperty':
        if (methodCall.values.length < 2 ||
            methodCall.values[0] is! DBusInt32 ||
            methodCall.values[1] is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final id = (methodCall.values[0] as DBusInt32).value;
        final name = (methodCall.values[1] as DBusString).value;
        if (id == LinuxSniTrayService.menuIdRoot && name == 'children-display') {
          return DBusMethodSuccessResponse([
            const DBusVariant(DBusString('submenu')),
          ]);
        }
        for (final (itemId, props) in _service.buildMenuItems()) {
          if (itemId == id) {
            final value = props[name];
            if (value != null) {
              return DBusMethodSuccessResponse([DBusVariant(value)]);
            }
            break;
          }
        }
        return DBusMethodErrorResponse.invalidArgs('Unknown property');

      case 'Event':
        if (methodCall.values.length < 2 ||
            methodCall.values[0] is! DBusInt32 ||
            methodCall.values[1] is! DBusString) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        final id = (methodCall.values[0] as DBusInt32).value;
        final eventId = (methodCall.values[1] as DBusString).value;
        if (eventId == 'clicked') {
          await _service._dispatchMenuItem(id);
        }
        return DBusMethodSuccessResponse();

      case 'EventGroup':
        if (methodCall.values.isEmpty || methodCall.values[0] is! DBusArray) {
          return DBusMethodErrorResponse.invalidArgs();
        }
        for (final entry in (methodCall.values[0] as DBusArray).children) {
          if (entry is DBusStruct && entry.children.length >= 2) {
            final idVal = entry.children[0];
            final evVal = entry.children[1];
            if (idVal is DBusInt32 &&
                evVal is DBusString &&
                evVal.value == 'clicked') {
              await _service._dispatchMenuItem(idVal.value);
            }
          }
        }
        return DBusMethodSuccessResponse([DBusArray.int32(const [])]);

      case 'AboutToShow':
        return DBusMethodSuccessResponse([const DBusBoolean(false)]);

      case 'AboutToShowGroup':
        return DBusMethodSuccessResponse([
          DBusArray.int32(const []),
          DBusArray.int32(const []),
        ]);

      default:
        return DBusMethodErrorResponse.unknownMethod();
    }
  }
}
