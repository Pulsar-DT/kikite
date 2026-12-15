# AGENTS.md — Kikite

Kikite is a cross-platform Flutter OpenSubsonic music player (Desktop, Mobile, Web) and the official companion client for [Onzoku](https://github.com/Pulsar-DT/onzoku).

## Repository Map

- `lib/main.dart` — App bootstrap, error hooks, native channel wiring, and `ProviderScope`.
- `lib/app/` — App-level wiring: `providers.dart` (Riverpod graph), `router.dart` (`go_router`), `shell.dart` (adaptive desktop/mobile/foldable shell), `splash.dart`.
- `lib/core/` — Shared domain & infrastructure:
  - `api/` — OpenSubsonic + Onzoku HTTP clients and models.
  - `audio/` — Playback engines, queue/shuffle/repeat, ReplayGain, crossfade, equalizer, visualizer bridge.
  - `cache/` — Local-first SWR cache, 500 MiB `AudioStreamCache` (with next-2-tracks prefetch), 500 MiB `CoverDiskCache`, and L2 SQLite `ServerCache`.
  - `cast/` — Chromecast & local offline HTTP Range relay.
  - `desktop/` — Frameless titlebar, MPRIS/SMTC, Discord Rich Presence, shortcuts.
  - `downloads/` — Resumable `.part` offline downloader & LRU eviction.
  - `logging/`, `lyrics/`, `mix/`, `mobile/`, `persistence/` (Drift SQLite DB), `platform/`, `routing/`, `sessions/` (federated & temporary guest `guestToken` listen-along with NTP/RTT/`seekRevision` sync), `theme/` (8 multi-tone themes, responsive 4K/HiDPI `AppScale`, Modular Player Layout Engine v2 with 23 atomic modules & 10 v8 presets), `updates/` (GitHub Releases + Android Shizuku/PackageInstaller self-updater), `utils/`, `version.dart`, `web/` (Web Audio `AnalyserNode` visualizer & settings).
- `lib/features/` — Feature UIs: `admin/`, `auth/`, `detail/`, `downloads/`, `home/`, `library/`, `logs/`, `lyrics/`, `player/` (expanded player, 7-style visualizer, `SharedQueueList`), `playlists/`, `search/`, `sessions/`, `settings/`, `shares/`, `stats/`, `upload/`, `workspace/`.
- `android/`, `ios/`, `linux/`, `macos/`, `windows/`, `web/` — Platform runners & native plugins (e.g., `VisualizerPlugin.kt`, `VisualizerPlugin.swift`, Shizuku installer, CarPlay/Android Auto).
- `test/` — Unit & widget tests (`test/helpers/fake_player_service.dart`).

## Toolchain & Conventions

- **SDK:** Flutter `3.50.3` / Dart `^3.14.0` (`pubspec.yaml`).
- **UI package:** Uses the split `package:material_ui/material_ui.dart` package (`material_ui: ^1.1.0`).
- **State management:** Manual Riverpod (`Provider`, `Notifier`, `AsyncNotifier`, `StreamProvider`) — **no** `riverpod_generator` and **no** `freezed`.
- **Static analysis (`analysis_options.yaml`):** Strict rules on top of `flutter_lints`:
  - `always_declare_return_types`
  - `avoid_empty_else`
  - `cancel_subscriptions`
  - `close_sinks`
  - `prefer_single_quotes`
  - `unawaited_futures`
  - `use_super_parameters`

## Code Generation (Drift)

Only `lib/core/persistence/app_database.g.dart` is generated (via `drift_dev`). After modifying Drift tables/queries, regenerate with:

```bash
dart run build_runner build --delete-conflicting-outputs
```

## Audio Architecture by Platform

- **Desktop (Linux, macOS, Windows) & Web:** `media_kit` (+ `media_kit_libs_audio`).
  - **Linux libmpv safety:** `prefetch-playlist=no` is required and playlist mutations **must** stay serialized through `_runPlaylistMutation` to prevent `libmpv` segfaults during rapid queue/shuffle operations.
  - **Web visualizer:** Uses Web Audio API `AnalyserNode` (`lib/core/web/`).
- **Android & iOS:** `just_audio` + `audio_service` (+ `audio_session`).
  - **Android visualizer (`VisualizerPlugin.kt`):** Must only attach when `sessionId > 0`, and all visualizer attach/detach/capture operations must remain serialized to avoid race conditions and native crashes.
  - **iOS visualizer (`VisualizerPlugin.swift`):** Uses `MTAudioProcessingTap`.

## Testing Rules

Always run both before finishing a change:

```bash
flutter analyze   # must report 0 issues
flutter test
```

- **Widget tests:** Must override `playerServiceProvider` with `FakePlayerService` (`test/helpers/fake_player_service.dart`) so native audio plugins are never instantiated in headless test runs.
- **Disk cache in tests:** `CoverDiskCache` automatically disables disk I/O when `FLUTTER_TEST` is set.

## Platform Build Quirks

- **Version embedding:** Always pass `--dart-define=KIKITE_VERSION=x.y.z` for release builds (read by `lib/core/version.dart`).
- **Android:**
  - Debug builds install side-by-side with release (`com.pulsar.kikite.dev`, deep link scheme `kikitedev://`).
  - Release builds enforce release signing (`android/key.properties` / keystore). For local unsigned release verification, pass `-PkikiteAllowDebugReleaseSigning=true` to Gradle (or `flutter build apk --release` with that Gradle property).
  - Headless Linux Android emulator requires `-gpu swiftshader_indirect`.
- **iOS:**
  - CI runs `flutter config --no-enable-swift-package-manager` and builds with `flutter build ios --release --no-codesign`.
- **Web:**
  - Requires `web/settings.js` (gitignored) — copy from `web/settings.example.js` before building or running Docker.
- **Linux:**
  - System build/runtime dependencies: `libmpv-dev`, `mpv`, `libgtk-3-dev`, `libsqlite3-dev`, `clang`, `cmake`, `ninja-build`.

## Release & Verification Rules

- **Release order (Kikite before Onzoku):** When releasing both repos, always tag and release **Kikite first** and wait for its `docker_web` job to finish publishing `ghcr.io/pulsar-dt/kikite:latest` before tagging Onzoku (Onzoku's release embeds the web UI from that image). After pushing the web image, `docker_web` automatically dispatches a `kikite-web-updated` `repository_dispatch` event to `Pulsar-DT/onzoku` (when `ORG_DISPATCH_TOKEN` / `ACTIONS_TOKEN` is configured) to trigger an Onzoku Web UI rebuild.
- **Never force-update git tags** — always increment `vX.Y.Z` for a new release.
- Before tagging or merging:
  1. Verify `flutter analyze` passes with 0 issues.
  2. Verify `flutter test` passes.
  3. If any Android Kotlin/Gradle files changed, verify an Android APK build succeeds locally.
