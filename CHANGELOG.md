# Changelog

All notable changes to Kikite are documented in this file. Release versions follow the `v0.0.x` tags published on GitHub Releases.

## [Unreleased]

- Repository documentation (`AGENTS.md`, `README.md`, `CHANGELOG.md`, `PRIVACY.md`) and `.editorconfig` / `.gitignore` hygiene updates.

## [0.0.30] - 2026-12-14

### Fixed
- Eliminated background/layout transition pause+reset race conditions during playback.
- Hardened Android `VisualizerPlugin` to ignore `sessionId == 0` and serialize visualizer attach/detach operations.
- Prevented Linux `libmpv` segfaults during shuffle/queue mutations via `prefetch-playlist=no` and serialized `_runPlaylistMutation`.

## [0.0.24] – [0.0.29]

### Added
- **Discord RPC & QR Upgrades:** Improved Discord Rich Presence integration and QR code sharing flows.
- **Full-Page Player Layouts Submenu:** Dedicated Settings submenu for managing unified player layouts and presets.

### Fixed
- Eliminated listen-along session echo playback interruptions and hardened resilient reconnection.
- Fixed Android back-swipe (`PopScope`) handling, ambient lighting regressions, and media notification icons.
- Fixed Android Shizuku permission UX, fallback behavior, and R8 rules for the in-app APK updater.
- Clarified lyrics sidecar labels and expanded UI bugfix test coverage with `FakePlayerService`.

## [0.0.23]

### Added
- **Unified Player Layouts & Visual Editor:** Configurable Now Playing layouts with built-in presets (`Streamline`, `Pocket`, `Deck`, `Immersive`, `Docked + Specs`, `Studio`, `Lyrics Focus`, `Audio Engineer`, `Minimal`), per-tile styling, composable Layout Switch & Back buttons, `_`-prefixed sub-layouts, synced account preset CRUD, aspect-ratio preview frames (`9:16`, `1:1`, `16:9`, `21:9`), cycle-safe Base64 clipboard import/export, and pull-out Up Next queue drawer.

## [0.0.21] – [0.0.22]

### Added
- **Android Shizuku + PackageInstaller Self-Updater:** In-app APK download and silent/guided installation via Shizuku with automatic PackageInstaller fallback, plus OS hostname/device-name defaults.
- **Local-First SWR Cache:** Stale-while-revalidate caching layer for faster library/home rendering and offline resilience.
- **Self-Service Account & Invite UI:** In-app account management and invite redemption flows for Onzoku.

### Fixed
- Fixed release-mode Ambience crash and completed multi-platform stability audit fixes.

## [0.0.19] – [0.0.20]

### Added
- **Federated Listen-Along Sessions:** Real-time multi-device and cross-server listening sessions with NTP clock offset estimation, adaptive RTT-scheduled `startAtMs` playback, periodic drift correction, synced queues, and Discord `Join Listen-Along` invites (locking playback speed to `1.0x` in multi-device sessions and skipping server `playQueue` overwrites).
- **Server-Side Discord Gateway Presence & Status UI:** Configure server-side Discord presence and view live status directly in Kikite.
- **KDE Connect MPRIS Handoff & Install-Aware Auto-Updater:** Improved Linux desktop media integration and platform-aware update notifications.
- **User Rename & Synced Per-User Preferences:** Rename accounts (including admin/self) and sync theme/layout preferences across devices via Onzoku.

### Fixed
- Fixed instant boot theme loading, Web visualizer initialization races, empty-state lyrics actions, and `ServerBrandIcon` tinting.

## [0.0.17] – [0.0.18]

### Added
- **Synced Lyrics Editor:** Built-in LRCLIB-style editor supporting Plain, Line-Synced, and Word-Synced lyrics authoring plus per-track static timing offsets saved directly to Onzoku.
- **Web Audio `AnalyserNode` Visualizer:** Real-time FFT frequency spectrum visualization on Web alongside native Desktop (`media_kit`), Android (`Visualizer`), and iOS (`MTAudioProcessingTap`) implementations.
- **Sonic Analyzer Admin Tab:** Dedicated Onzoku Sonic Analyzer dashboard with worker controls and library stats.

### Fixed
- Fixed iOS `MTAudioProcessingTap` ARC memory management, Windows `IMusicDisplayProperties2` SMTC builds, Linux ARM64 CI builds, Ambience retry timer disposal, and 25+ multi-platform audit bugs.

## [0.0.1] – [0.0.16]

### Added
- **Cross-Platform Playback Core:** `media_kit` on Desktop & Web and `just_audio` + `audio_service` on Android & iOS with deterministic shuffle/restore, repeat modes, crossfade, ReplayGain, gapless playback, sleep timer, playback speed (`0.5x`–`2.0x`), Desktop 10-band EQ & audio output selector, scrobbling, and server `playQueue` sync.
- **Apple & Automotive Support:** Native macOS `.dmg`, iOS `.ipa`, Android Auto, Apple CarPlay, and Siri voice playback (`INPlayMediaIntent`).
- **Desktop & Mobile Experience:** 8 curated multi-tone themes, Foldable Book & Tabletop modes, frameless custom desktop titlebar, Command Palette (`Ctrl+K` / `Cmd+K`), keyboard shortcuts overlay (`?`), Chromecast casting with local offline HTTP Range relay, offline `.part` downloads with LRU storage cap, streaming folder/archive uploads, Listening Stats & Recap, Smart Playlists, Visual Beets Tagger Admin tab, and Web SPA + Docker deployment.
