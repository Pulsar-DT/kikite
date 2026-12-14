import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kikite/core/desktop/update_service.dart';
import 'package:path/path.dart' as p;

void main() {
  group('detectInstallMethod', () {
    test('detects Linux AppImage when APPIMAGE is set and parent dir is writable', () async {
      final tmpDir = await Directory.systemTemp.createTemp('kikite_appimage_');
      try {
        final appImagePath = p.join(tmpDir.path, 'Kikite-x64.AppImage');
        final method = detectInstallMethod(
          isLinuxOverride: true,
          envOverride: {'APPIMAGE': appImagePath},
          executablePathOverride: '/tmp/.mount_Kikite/usr/bin/kikite',
        );
        expect(method, KikiteInstallMethod.linuxAppImage);
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });

    test('falls back to linuxStandalone when APPIMAGE parent dir is not writable', () {
      final method = detectInstallMethod(
        isLinuxOverride: true,
        envOverride: const {'APPIMAGE': '/opt/Kikite.AppImage'},
        executablePathOverride: '/tmp/.mount_Kikite/usr/bin/kikite',
        isAppImageDirWritableOverride: false,
      );
      expect(method, KikiteInstallMethod.linuxStandalone);
    });

    test('detects Flatpak and Snap as linuxPackageManager', () {
      expect(
        detectInstallMethod(
          isLinuxOverride: true,
          envOverride: const {'FLATPAK_ID': 'io.github.pulsar_dt.kikite'},
          executablePathOverride: '/app/bin/kikite',
        ),
        KikiteInstallMethod.linuxPackageManager,
      );
      expect(
        detectInstallMethod(
          isLinuxOverride: true,
          envOverride: const {'SNAP': '/snap/kikite/current'},
          executablePathOverride: '/snap/kikite/current/bin/kikite',
        ),
        KikiteInstallMethod.linuxPackageManager,
      );
    });

    test('detects /usr/, /opt/, and /nix/store/ as linuxPackageManager', () {
      for (final path in const [
        '/usr/bin/kikite',
        '/opt/kikite/kikite',
        '/nix/store/0123456789abcdef-kikite-1.0.0/bin/kikite',
      ]) {
        expect(
          detectInstallMethod(
            isLinuxOverride: true,
            envOverride: const {},
            executablePathOverride: path,
          ),
          KikiteInstallMethod.linuxPackageManager,
          reason: 'Expected $path to be linuxPackageManager',
        );
      }
    });

    test('detects Linux standalone binary outside system paths', () {
      expect(
        detectInstallMethod(
          isLinuxOverride: true,
          envOverride: const {},
          executablePathOverride: '/home/user/kikite/kikite',
        ),
        KikiteInstallMethod.linuxStandalone,
      );
    });

    test('detects Windows installer vs portable via override and filesystem markers', () async {
      expect(
        detectInstallMethod(
          isWindowsOverride: true,
          hasWindowsUninstallerOverride: true,
        ),
        KikiteInstallMethod.windowsInstaller,
      );
      expect(
        detectInstallMethod(
          isWindowsOverride: true,
          hasWindowsUninstallerOverride: false,
        ),
        KikiteInstallMethod.windowsPortable,
      );

      final tmpDir = await Directory.systemTemp.createTemp('kikite_win_');
      try {
        final exePath = p.join(tmpDir.path, 'kikite.exe');
        await File(exePath).writeAsBytes(const []);

        // No unins000.exe -> portable
        expect(
          detectInstallMethod(
            isWindowsOverride: true,
            executablePathOverride: exePath,
          ),
          KikiteInstallMethod.windowsPortable,
        );

        // With unins000.exe -> installer
        await File(p.join(tmpDir.path, 'unins000.exe')).writeAsBytes(const []);
        expect(
          detectInstallMethod(
            isWindowsOverride: true,
            executablePathOverride: exePath,
          ),
          KikiteInstallMethod.windowsInstaller,
        );

        // .portable marker overrides unins000.exe -> portable
        await File(p.join(tmpDir.path, '.portable')).writeAsBytes(const []);
        expect(
          detectInstallMethod(
            isWindowsOverride: true,
            executablePathOverride: exePath,
          ),
          KikiteInstallMethod.windowsPortable,
        );
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });

    test('detects macOS /Applications vs Homebrew/Caskroom', () {
      expect(
        detectInstallMethod(
          isMacOsOverride: true,
          executablePathOverride: '/Applications/Kikite.app/Contents/MacOS/Kikite',
        ),
        KikiteInstallMethod.macOsAppBundle,
      );
      expect(
        detectInstallMethod(
          isMacOsOverride: true,
          executablePathOverride: '/opt/homebrew/Caskroom/kikite/1.0.0/Kikite.app/Contents/MacOS/Kikite',
        ),
        KikiteInstallMethod.macOsManaged,
      );
      expect(
        detectInstallMethod(
          isMacOsOverride: true,
          executablePathOverride: '/usr/local/Caskroom/kikite/1.0.0/Kikite.app/Contents/MacOS/Kikite',
        ),
        KikiteInstallMethod.macOsManaged,
      );
    });

    test('detects Web, iOS, and Android', () {
      expect(
        detectInstallMethod(isWebOverride: true),
        KikiteInstallMethod.web,
      );
      expect(
        detectInstallMethod(isIosOverride: true),
        KikiteInstallMethod.iosManaged,
      );
      expect(
        detectInstallMethod(isAndroidOverride: true),
        KikiteInstallMethod.androidSideload,
      );
    });

    test('exposes expected supportsInAppSelfUpdate and updateActionLabel values', () {
      expect(KikiteInstallMethod.linuxAppImage.supportsInAppSelfUpdate, isTrue);
      expect(KikiteInstallMethod.linuxAppImage.updateActionLabel, 'Download & Restart');

      expect(KikiteInstallMethod.windowsInstaller.supportsInAppSelfUpdate, isTrue);
      expect(KikiteInstallMethod.windowsInstaller.updateActionLabel, 'Download & Install');

      expect(KikiteInstallMethod.macOsAppBundle.supportsInAppSelfUpdate, isTrue);
      expect(KikiteInstallMethod.macOsAppBundle.updateActionLabel, 'Download & Open DMG');

      expect(KikiteInstallMethod.androidSideload.supportsInAppSelfUpdate, isTrue);
      expect(KikiteInstallMethod.androidSideload.updateActionLabel, 'Download & Install');

      for (final m in const [
        KikiteInstallMethod.linuxStandalone,
        KikiteInstallMethod.windowsPortable,
      ]) {
        expect(m.supportsInAppSelfUpdate, isFalse);
        expect(m.updateActionLabel, 'Download');
      }

      for (final m in const [
        KikiteInstallMethod.linuxPackageManager,
        KikiteInstallMethod.macOsManaged,
        KikiteInstallMethod.iosManaged,
      ]) {
        expect(m.supportsInAppSelfUpdate, isFalse);
        expect(m.updateActionLabel, 'View Release');
      }

      expect(KikiteInstallMethod.web.supportsInAppSelfUpdate, isFalse);
      expect(KikiteInstallMethod.web.updateActionLabel, 'Reload');
    });
  });

  group('DesktopReleaseInfo.pickAssetForCurrentPlatform & checksumsAsset', () {
    const release = DesktopReleaseInfo(
      tagName: 'v1.2.0',
      version: '1.2.0',
      htmlUrl: 'https://github.com/Pulsar-DT/kikite/releases/tag/v1.2.0',
      releaseNotes: 'Release notes',
      assets: [
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-linux-x64.AppImage',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-linux-x64.AppImage',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-linux-arm64.AppImage',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-linux-arm64.AppImage',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-linux-x64.tar.gz',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-linux-x64.tar.gz',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-linux-arm64.tar.gz',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-linux-arm64.tar.gz',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-windows-x64.zip',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-windows-x64.zip',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-windows-x64-setup.exe',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-windows-x64-setup.exe',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-macos.zip',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-macos.zip',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-macos.dmg',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-macos.dmg',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-android-armv7.apk',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-android-armv7.apk',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'kikite-v1.2.0-android-arm64.apk',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-android-arm64.apk',
          sizeBytes: 100,
        ),
        DesktopReleaseAsset(
          name: 'SHA256SUMS.txt',
          downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/SHA256SUMS.txt',
          sizeBytes: 64,
        ),
      ],
    );

    test('picks Linux x64 vs arm64 AppImage and tar.gz based on installMethod and arch', () {
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.linuxAppImage,
              archOverride: 'x64',
            )
            ?.name,
        'kikite-v1.2.0-linux-x64.AppImage',
      );
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.linuxAppImage,
              archOverride: 'aarch64',
            )
            ?.name,
        'kikite-v1.2.0-linux-arm64.AppImage',
      );
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.linuxStandalone,
              archOverride: 'x86_64',
            )
            ?.name,
        'kikite-v1.2.0-linux-x64.tar.gz',
      );
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.linuxStandalone,
              archOverride: 'arm64',
            )
            ?.name,
        'kikite-v1.2.0-linux-arm64.tar.gz',
      );
      expect(
        release.pickAssetForCurrentPlatform(
          installMethod: KikiteInstallMethod.linuxPackageManager,
          archOverride: 'x64',
        ),
        isNull,
      );
    });

    test('picks Windows setup.exe for installer and zip for portable', () {
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.windowsInstaller,
              archOverride: 'x64',
            )
            ?.name,
        'kikite-v1.2.0-windows-x64-setup.exe',
      );
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.windowsPortable,
              archOverride: 'x64',
            )
            ?.name,
        'kikite-v1.2.0-windows-x64.zip',
      );
    });

    test('picks macOS dmg and Android arm64 apk', () {
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.macOsAppBundle,
              archOverride: 'arm64',
            )
            ?.name,
        'kikite-v1.2.0-macos.dmg',
      );
      expect(
        release.pickAssetForCurrentPlatform(
          installMethod: KikiteInstallMethod.macOsManaged,
        ),
        isNull,
      );
      expect(
        release
            .pickAssetForCurrentPlatform(
              installMethod: KikiteInstallMethod.androidSideload,
              archOverride: 'arm64',
            )
            ?.name,
        'kikite-v1.2.0-android-arm64.apk',
      );
    });

    test('finds SHA256SUMS.txt via checksumsAsset', () {
      expect(release.checksumsAsset?.name, 'SHA256SUMS.txt');
      const noChecksums = DesktopReleaseInfo(
        tagName: 'v1.0.0',
        version: '1.0.0',
        htmlUrl: '',
        releaseNotes: '',
        assets: [],
      );
      expect(noChecksums.checksumsAsset, isNull);
    });
  });

  group('SHA-256 verification and downloadAndVerifyAsset', () {
    test('parseSha256Sums handles standard, binary-mode, and comments', () {
      final hashA = 'A' * 64;
      final hashB = 'b' * 64;
      final parsed = parseSha256Sums('''
# Release checksums
$hashA  kikite-v1.2.0-linux-x64.AppImage
$hashB *./kikite-v1.2.0-windows-x64-setup.exe
invalid-line
deadbeef  too-short.zip
''');
      expect(parsed, {
        'kikite-v1.2.0-linux-x64.AppImage': 'a' * 64,
        'kikite-v1.2.0-windows-x64-setup.exe': 'b' * 64,
      });
    });

    test('downloadAndVerifyAsset passes on valid SHA-256 and deletes tampered file', () async {
      const validPayload = 'kikite-release-binary-payload-v1.2.0';
      final validHash = sha256.convert(utf8.encode(validPayload)).toString();
      const asset = DesktopReleaseAsset(
        name: 'kikite-v1.2.0-linux-x64.AppImage',
        downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/kikite-v1.2.0-linux-x64.AppImage',
        sizeBytes: 36,
      );
      const sumsAsset = DesktopReleaseAsset(
        name: 'SHA256SUMS.txt',
        downloadUrl: 'https://github.com/Pulsar-DT/kikite/releases/download/v1.2.0/SHA256SUMS.txt',
        sizeBytes: 120,
      );
      const release = DesktopReleaseInfo(
        tagName: 'v1.2.0',
        version: '1.2.0',
        htmlUrl: 'https://github.com/Pulsar-DT/kikite/releases/tag/v1.2.0',
        releaseNotes: '',
        assets: [asset, sumsAsset],
      );

      final tmpDir = await Directory.systemTemp.createTemp('kikite_sha_test_');
      try {
        // 1. Valid checksum -> succeeds and file exists.
        final validClient = MockClient((req) async {
          if (req.url.path.endsWith('SHA256SUMS.txt')) {
            return http.Response('$validHash  ${asset.name}\n', 200);
          }
          return http.Response(
            validPayload,
            200,
            headers: {'content-length': '${validPayload.length}'},
          );
        });
        final validSvc = DesktopUpdateService(httpClient: validClient);
        try {
          var lastProgress = 0.0;
          final file = await validSvc.downloadAndVerifyAsset(
            release,
            asset,
            destinationDir: tmpDir,
            onProgress: (p) => lastProgress = p,
          );
          expect(lastProgress, 1.0);
          expect(await file.exists(), isTrue);
          expect(await file.readAsString(), validPayload);
          expect(await verifyFileSha256(file, validHash), isTrue);
        } finally {
          validSvc.dispose();
        }

        // 2. Tampered file -> throws StateError and deletes file!
        final tamperedDir = await Directory(p.join(tmpDir.path, 'tampered')).create();
        final tamperedClient = MockClient((req) async {
          if (req.url.path.endsWith('SHA256SUMS.txt')) {
            return http.Response('$validHash  ${asset.name}\n', 200);
          }
          return http.Response('TAMPERED-PAYLOAD', 200);
        });
        final tamperedSvc = DesktopUpdateService(httpClient: tamperedClient);
        try {
          await expectLater(
            tamperedSvc.downloadAndVerifyAsset(
              release,
              asset,
              destinationDir: tamperedDir,
              onProgress: (_) {},
            ),
            throwsA(
              isA<StateError>().having(
                (e) => e.message,
                'message',
                contains('SHA-256 checksum mismatch'),
              ),
            ),
          );
          final expectedPath = p.join(tamperedDir.path, asset.name);
          expect(await File(expectedPath).exists(), isFalse);
        } finally {
          tamperedSvc.dispose();
        }
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });
  });

  group('applyDownloadedUpdate', () {
    test('atomically replaces Linux AppImage and launches detached', () async {
      if (Platform.isWindows) return;
      final tmpDir = await Directory.systemTemp.createTemp('kikite_apply_test_');
      try {
        final existingAppImage = File(p.join(tmpDir.path, 'Kikite.AppImage'));
        await existingAppImage.writeAsString('old-appimage');

        final downloaded = File(p.join(tmpDir.path, 'downloaded.AppImage'));
        await downloaded.writeAsString('new-appimage-v2');

        String? launchedExe;
        List<String>? launchedArgs;
        ProcessStartMode? launchedMode;

        final svc = DesktopUpdateService();
        try {
          final ok = await svc.applyDownloadedUpdate(
            downloaded,
            installMethod: KikiteInstallMethod.linuxAppImage,
            appImagePathOverride: existingAppImage.path,
            processStarterOverride: (exe, args, {mode = ProcessStartMode.normal}) async {
              launchedExe = exe;
              launchedArgs = args;
              launchedMode = mode;
              return Process.start('true', const []);
            },
          );
          expect(ok, isTrue);
          expect(await existingAppImage.readAsString(), 'new-appimage-v2');
          expect(await downloaded.exists(), isFalse);
          expect(launchedExe, '/bin/sh');
          expect(launchedArgs, isNotNull);
          expect(launchedArgs!.first, '-c');
          expect(launchedArgs, contains('$pid'));
          expect(launchedArgs, contains(existingAppImage.path));
          expect(launchedMode, ProcessStartMode.detached);
        } finally {
          svc.dispose();
        }
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });

    test('launches Windows installer silently with Inno Setup flags', () async {
      final tmpDir = await Directory.systemTemp.createTemp('kikite_win_apply_');
      try {
        final installer = File(p.join(tmpDir.path, 'kikite-setup.exe'));
        await installer.writeAsString('exe');

        String? launchedExe;
        List<String>? launchedArgs;
        ProcessStartMode? launchedMode;

        final svc = DesktopUpdateService();
        try {
          final ok = await svc.applyDownloadedUpdate(
            installer,
            installMethod: KikiteInstallMethod.windowsInstaller,
            processStarterOverride: (exe, args, {mode = ProcessStartMode.normal}) async {
              launchedExe = exe;
              launchedArgs = args;
              launchedMode = mode;
              return Process.start(Platform.isWindows ? 'cmd' : 'true', Platform.isWindows ? ['/c', 'exit', '0'] : const []);
            },
          );
          expect(ok, isTrue);
          expect(launchedExe, installer.path);
          expect(
            launchedArgs,
            const ['/SILENT', '/CLOSEAPPLICATIONS', '/RESTARTAPPLICATIONS'],
          );
          expect(launchedMode, ProcessStartMode.detached);
        } finally {
          svc.dispose();
        }
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });

    test('N5: Linux AppImage fallback opens file and returns false when APPIMAGE is empty or invalid', () async {
      final tmpDir = await Directory.systemTemp.createTemp('kikite_appimage_fb_');
      try {
        final downloaded = File(p.join(tmpDir.path, 'kikite-v2.0.0-linux-x64.AppImage'));
        await downloaded.writeAsString('appimage-bytes');

        final openedPaths = <String>[];
        var processStarted = false;

        final svc = DesktopUpdateService();
        try {
          for (final badPath in const ['', '   ', '/tmp/bad\npath.AppImage']) {
            final shouldExit = await svc.applyDownloadedUpdate(
              downloaded,
              installMethod: KikiteInstallMethod.linuxAppImage,
              appImagePathOverride: badPath,
              processStarterOverride: (exe, args, {mode = ProcessStartMode.normal}) async {
                processStarted = true;
                return Process.start('true', const []);
              },
              openFileOverride: (path) async {
                openedPaths.add(path);
                return true;
              },
            );
            expect(
              shouldExit,
              isFalse,
              reason: 'Fallback for APPIMAGE="$badPath" must not trigger exit(0)',
            );
          }
          expect(openedPaths, [downloaded.path, downloaded.path, downloaded.path]);
          expect(processStarted, isFalse);
        } finally {
          svc.dispose();
        }
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });

    test('refuses self-update on package-manager and managed installs', () async {
      final tmpDir = await Directory.systemTemp.createTemp('kikite_managed_');
      try {
        final file = File(p.join(tmpDir.path, 'update.bin'));
        await file.writeAsString('data');
        final svc = DesktopUpdateService();
        try {
          for (final method in const [
            KikiteInstallMethod.linuxPackageManager,
            KikiteInstallMethod.macOsManaged,
            KikiteInstallMethod.iosManaged,
            KikiteInstallMethod.web,
          ]) {
            expect(
              await svc.applyDownloadedUpdate(file, installMethod: method),
              isFalse,
            );
          }
        } finally {
          svc.dispose();
        }
      } finally {
        await tmpDir.delete(recursive: true);
      }
    });
  });

  group('AndroidUpdaterBridge (Shizuku)', () {
    const channel = MethodChannel('kikite/android_updater');

    setUp(() {
      TestWidgetsFlutterBinding.ensureInitialized();
      AndroidUpdaterBridge.isAndroidOverride = true;
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
      AndroidUpdaterBridge.isAndroidOverride = null;
    });

    test('getShizukuStatus exposes shouldShowRationale and version', () async {
      const defaults = AndroidShizukuStatus(available: true, authorized: false);
      expect(defaults.shouldShowRationale, isFalse);
      expect(defaults.version, -1);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'getShizukuStatus');
            return <String, Object?>{
              'available': true,
              'authorized': false,
              'shouldShowRationale': true,
              'version': 13,
            };
          });

      final status = await AndroidUpdaterBridge.getShizukuStatus();
      expect(status.available, isTrue);
      expect(status.authorized, isFalse);
      expect(status.shouldShowRationale, isTrue);
      expect(status.version, 13);
    });

    test('requestShizukuPermission parses structured outcomes and legacy bool', () async {
      Future<ShizukuPermissionRequestResult> invokeWith(
        Future<Object?> Function(MethodCall call) handler,
      ) async {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, handler);
        return AndroidUpdaterBridge.requestShizukuPermission();
      }

      final granted = await invokeWith(
        (_) async => <String, Object?>{
          'granted': true,
          'status': 'granted',
          'message': 'Shizuku permission granted.',
        },
      );
      expect(granted.granted, isTrue);
      expect(granted.status, 'granted');
      expect(granted.message, 'Shizuku permission granted.');

      final rationale = await invokeWith(
        (_) async => <String, Object?>{
          'granted': false,
          'status': 'rationale_required',
          'message':
              'Shizuku permission was previously denied. Open Shizuku → Authorized applications to allow Kikite.',
        },
      );
      expect(rationale.granted, isFalse);
      expect(rationale.isRationaleRequired, isTrue);
      expect(rationale.message, contains('Authorized applications'));

      final timeout = await invokeWith(
        (_) async => <String, Object?>{
          'granted': false,
          'status': 'timeout',
          'message': 'Shizuku permission prompt timed out.',
        },
      );
      expect(timeout.granted, isFalse);
      expect(timeout.isTimeout, isTrue);
      expect(timeout.message, contains('timed out'));

      final mapError = await invokeWith(
        (_) async => <String, Object?>{
          'granted': false,
          'status': 'error',
          'message': 'Binder failure',
        },
      );
      expect(mapError.granted, isFalse);
      expect(mapError.isError, isTrue);
      expect(mapError.message, 'Binder failure');

      final thrownError = await invokeWith(
        (_) async => throw PlatformException(code: 'ERR', message: 'IPC failed'),
      );
      expect(thrownError.granted, isFalse);
      expect(thrownError.isError, isTrue);
      expect(thrownError.message, contains('IPC failed'));

      final legacyTrue = await invokeWith((_) async => true);
      expect(legacyTrue.granted, isTrue);
      expect(legacyTrue.status, 'granted');

      final legacyFalse = await invokeWith((_) async => false);
      expect(legacyFalse.granted, isFalse);
      expect(legacyFalse.isDenied, isTrue);
    });

    test('openShizukuApp invokes channel and handles success/failure', () async {
      var callCount = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            expect(call.method, 'openShizukuApp');
            callCount++;
            if (callCount == 1) return true;
            if (callCount == 2) return false;
            throw PlatformException(code: 'NO_ACTIVITY');
          });

      expect(await AndroidUpdaterBridge.openShizukuApp(), isTrue);
      expect(await AndroidUpdaterBridge.openShizukuApp(), isFalse);
      expect(await AndroidUpdaterBridge.openShizukuApp(), isFalse);
      expect(callCount, 3);
    });
  });
}
