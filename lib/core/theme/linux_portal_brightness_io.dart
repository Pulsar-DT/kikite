import 'dart:async';
import 'dart:io';

import 'package:dbus/dbus.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;

import 'linux_portal_brightness.dart';

const String _kPortalDest = 'org.freedesktop.portal.Desktop';
const String _kPortalPath = '/org/freedesktop/portal/desktop';
const String _kPortalSettingsInterface = 'org.freedesktop.portal.Settings';
const String _kAppearanceNamespace = 'org.freedesktop.appearance';
const String _kGnomeInterfaceNamespace = 'org.gnome.desktop.interface';
const String _kColorSchemeKey = 'color-scheme';

bool _shouldProbeLinuxPortal() {
  if (kIsWeb || !Platform.isLinux) return false;
  if (Platform.environment.containsKey('FLUTTER_TEST')) return false;
  return true;
}

/// Recursively unwraps nested [DBusVariant] wrappers.
///
/// `org.freedesktop.portal.Settings.Read` returns `(v)` whose inner value is
/// itself a `DBusVariant` on some portal backends (e.g. `(<<uint32 1>>,)`),
/// while `ReadOne` / `SettingChanged` may wrap it once.
@visibleForTesting
DBusValue unwrapDBusVariants(DBusValue value) {
  var current = value;
  for (var i = 0; i < 4 && current is DBusVariant; i++) {
    current = current.value;
  }
  return current;
}

/// Extracts a [Brightness] from a raw D-Bus value returned for either
/// `org.freedesktop.appearance/color-scheme` (uint32) or
/// `org.gnome.desktop.interface/color-scheme` (string).
@visibleForTesting
Brightness? parsePortalDBusBrightnessValue(DBusValue value) {
  final inner = unwrapDBusVariants(value);
  if (inner is DBusUint32) {
    return parsePortalColorSchemeValue(inner.value);
  }
  if (inner is DBusInt32) {
    return parsePortalColorSchemeValue(inner.value);
  }
  if (inner is DBusUint64) {
    return parsePortalColorSchemeValue(inner.value);
  }
  if (inner is DBusByte) {
    return parsePortalColorSchemeValue(inner.value);
  }
  if (inner is DBusString) {
    return parseGtkColorSchemeString(inner.value);
  }
  return null;
}

Future<Brightness?> _readPortalKey(
  DBusRemoteObject portal,
  String namespace,
  String key,
) async {
  try {
    final result = await portal
        .callMethod(
          _kPortalSettingsInterface,
          'Read',
          [DBusString(namespace), DBusString(key)],
          replySignature: DBusSignature('v'),
        )
        .timeout(const Duration(milliseconds: 500));
    if (result.returnValues.isEmpty) return null;
    return parsePortalDBusBrightnessValue(result.returnValues.first);
  } catch (_) {
    return null;
  }
}

Future<Brightness?> _readFallbackBrightness() async {
  final envBrightness = parseGtkThemeName(Platform.environment['GTK_THEME']);
  if (envBrightness != null) return envBrightness;

  final configHome =
      Platform.environment['XDG_CONFIG_HOME'] ??
      (Platform.environment['HOME'] != null
          ? p.join(Platform.environment['HOME']!, '.config')
          : null);
  if (configHome != null) {
    try {
      final kdeFile = File(p.join(configHome, 'kdeglobals'));
      if (await kdeFile.exists()) {
        final kdeBrightness = parseKdeGlobalsColorScheme(
          await kdeFile.readAsString(),
        );
        if (kdeBrightness != null) return kdeBrightness;
      }
    } catch (_) {}
  }

  try {
    final res = await Process.run('gsettings', const [
      'get',
      'org.gnome.desktop.interface',
      'color-scheme',
    ]).timeout(const Duration(milliseconds: 400));
    if (res.exitCode == 0) {
      final gs = parseGtkColorSchemeString(res.stdout?.toString());
      if (gs != null) return gs;
    }
  } catch (_) {}

  return null;
}

Future<Brightness?> readLinuxPortalBrightness() async {
  if (!_shouldProbeLinuxPortal()) return null;

  DBusClient? client;
  try {
    client = DBusClient.session();
    final portal = DBusRemoteObject(
      client,
      name: _kPortalDest,
      path: DBusObjectPath(_kPortalPath),
    );
    final standard = await _readPortalKey(
      portal,
      _kAppearanceNamespace,
      _kColorSchemeKey,
    );
    if (standard != null) return standard;

    final gnome = await _readPortalKey(
      portal,
      _kGnomeInterfaceNamespace,
      _kColorSchemeKey,
    );
    if (gnome != null) return gnome;
  } catch (_) {
    // Fall through to desktop config / gsettings fallback.
  } finally {
    if (client != null) {
      try {
        await client.close();
      } catch (_) {}
    }
  }

  return _readFallbackBrightness();
}

Stream<Brightness?> watchLinuxPortalBrightness() {
  if (!_shouldProbeLinuxPortal()) {
    return const Stream<Brightness?>.empty();
  }

  // Closed via controller.onCancel (stop()).
  // ignore: close_sinks
  late StreamController<Brightness?> controller;
  DBusClient? client;
  // Cancelled via controller.onCancel (stop()).
  // ignore: cancel_subscriptions
  StreamSubscription<DBusSignal>? signalSub;

  Future<void> stop() async {
    final sub = signalSub;
    signalSub = null;
    if (sub != null) {
      try {
        await sub.cancel();
      } catch (_) {}
    }
    final c = client;
    client = null;
    if (c != null) {
      try {
        await c.close();
      } catch (_) {}
    }
  }

  controller = StreamController<Brightness?>(
    onListen: () {
      try {
        final c = DBusClient.session();
        client = c;
        final portal = DBusRemoteObject(
          c,
          name: _kPortalDest,
          path: DBusObjectPath(_kPortalPath),
        );
        final stream = DBusRemoteObjectSignalStream(
          object: portal,
          interface: _kPortalSettingsInterface,
          name: 'SettingChanged',
          signature: DBusSignature('ssv'),
        );
        signalSub = stream.listen(
          (signal) {
            if (signal.values.length < 3) return;
            final ns = signal.values[0];
            final key = signal.values[1];
            if (ns is! DBusString || key is! DBusString) return;
            if (key.value != _kColorSchemeKey) return;
            if (ns.value != _kAppearanceNamespace &&
                ns.value != _kGnomeInterfaceNamespace) {
              return;
            }
            final next = parsePortalDBusBrightnessValue(signal.values[2]);
            if (!controller.isClosed) {
              controller.add(next);
            }
          },
          onError: (_) {},
        );
      } catch (_) {
        // Session bus unavailable — stay quiet.
      }
    },
    onCancel: () async {
      await stop();
      if (!controller.isClosed) {
        await controller.close();
      }
    },
  );

  return controller.stream;
}
