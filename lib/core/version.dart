/// Application version injected at build time via
/// `--dart-define=KIKITE_VERSION=x.y.z` (set automatically in release CI).
///
/// Falls back to `'0.0.0-dev'` for local uninjected dev builds so semver update
/// checks always recognize real releases as newer.
const String kAppVersion = String.fromEnvironment(
  'KIKITE_VERSION',
  defaultValue: '0.0.0-dev',
);
