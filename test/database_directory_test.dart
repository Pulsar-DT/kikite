import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kikite/core/persistence/database_directory_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void main() {
  group('resolveAppDatabaseDirectory', () {
    late Directory tempRoot;
    late Directory supportDir;
    late Directory docsDir;

    setUp(() {
      tempRoot = Directory.systemTemp.createTempSync('kikite_db_dir_test_');
      supportDir = Directory(p.join(tempRoot.path, 'support'));
      docsDir = Directory(p.join(tempRoot.path, 'documents'));
    });

    tearDown(() {
      if (tempRoot.existsSync()) {
        tempRoot.deleteSync(recursive: true);
      }
    });

    test(
      'Linux succeeds when xdg-user-dirs / documents directory is unavailable',
      () async {
        final resolved = await resolveAppDatabaseDirectory(
          isLinuxOverride: true,
          getSupportDirectory: () async => supportDir,
          getDocumentsDirectory: () async => throw MissingPlatformDirectoryException(
            'Unable to get application documents directory',
          ),
        );

        expect(resolved.path, supportDir.path);
        expect(resolved.existsSync(), isTrue);
      },
    );

    test(
      'Linux migrates existing database and WAL/SHM sidecars from documents dir',
      () async {
        docsDir.createSync(recursive: true);
        File(p.join(docsDir.path, kAppDatabaseFileName))
            .writeAsStringSync('sqlite-main-data');
        File(p.join(docsDir.path, '$kAppDatabaseFileName-wal'))
            .writeAsStringSync('sqlite-wal-data');
        File(p.join(docsDir.path, '$kAppDatabaseFileName-shm'))
            .writeAsStringSync('sqlite-shm-data');

        final resolved = await resolveAppDatabaseDirectory(
          isLinuxOverride: true,
          getSupportDirectory: () async => supportDir,
          getDocumentsDirectory: () async => docsDir,
        );

        expect(resolved.path, supportDir.path);
        expect(
          File(p.join(supportDir.path, kAppDatabaseFileName)).readAsStringSync(),
          'sqlite-main-data',
        );
        expect(
          File(p.join(supportDir.path, '$kAppDatabaseFileName-wal'))
              .readAsStringSync(),
          'sqlite-wal-data',
        );
        expect(
          File(p.join(supportDir.path, '$kAppDatabaseFileName-shm'))
              .readAsStringSync(),
          'sqlite-shm-data',
        );
        expect(File(p.join(docsDir.path, kAppDatabaseFileName)).existsSync(), isFalse);
        expect(
          File(p.join(docsDir.path, '$kAppDatabaseFileName-wal')).existsSync(),
          isFalse,
        );
        expect(
          File(p.join(docsDir.path, '$kAppDatabaseFileName-shm')).existsSync(),
          isFalse,
        );
      },
    );

    test(
      'Linux does not overwrite an existing database in the support directory',
      () async {
        supportDir.createSync(recursive: true);
        docsDir.createSync(recursive: true);
        File(p.join(supportDir.path, kAppDatabaseFileName))
            .writeAsStringSync('new-db');
        File(p.join(docsDir.path, kAppDatabaseFileName))
            .writeAsStringSync('old-db');

        var docsQueried = false;
        final resolved = await resolveAppDatabaseDirectory(
          isLinuxOverride: true,
          getSupportDirectory: () async => supportDir,
          getDocumentsDirectory: () async {
            docsQueried = true;
            return docsDir;
          },
        );

        expect(resolved.path, supportDir.path);
        expect(docsQueried, isFalse);
        expect(
          File(p.join(supportDir.path, kAppDatabaseFileName)).readAsStringSync(),
          'new-db',
        );
      },
    );

    test('Non-Linux platforms keep using the documents directory', () async {
      docsDir.createSync(recursive: true);
      final resolved = await resolveAppDatabaseDirectory(
        isLinuxOverride: false,
        getSupportDirectory: () async => supportDir,
        getDocumentsDirectory: () async => docsDir,
      );

      expect(resolved.path, docsDir.path);
      expect(supportDir.existsSync(), isFalse);
    });
  });
}
