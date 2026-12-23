import 'database_directory_io.dart'
    if (dart.library.js_interop) 'database_directory_stub.dart' as impl;

/// Resolves the directory where Drift stores `kikite_db.sqlite`.
///
/// On Linux this uses [getApplicationSupportDirectory] (`$XDG_DATA_HOME/…` /
/// `~/.local/share/…`) so Kikite never depends on `xdg-user-dirs` (`xdg-user-dir
/// DOCUMENTS`) and keeps its database out of `~/Documents`. Any pre-existing
/// Linux database in the legacy Documents directory is migrated automatically.
Future<Object> resolveAppDatabaseDirectory() =>
    impl.resolveAppDatabaseDirectory();
