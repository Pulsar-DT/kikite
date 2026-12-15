# Changelog

All notable changes to Kikite are documented in this file. Release versions follow the `v0.0.x` tags published on GitHub Releases.

## [Unreleased]

## [0.0.48] - 2026-12-15

### Added
- **Modular Player Layout Engine v2 (23 Atomic Modules):** Split monolithic controls and metadata into 13 new atomic rearrangeable modules (`trackInfo`, `seekbar` with `slider`/`thick_pill`/`waveform`/`minimal_line`, `playbackButtons`, `volumeSlider`, `actionBar`, `actionButton`, `upNextPreview`, `signalPath`, `rating`, `quickChips`, `albumTracklist`, `clock`, `spacer`) plus spinning `vinyl` artwork, `edgeFade`, and `radial`/`waveform` visualizer styles.
- **Universal Per-Tile Colors, Icons & Pullout Drawer Styling:** Added per-tile `fgColor`, `accentColor`, `iconColor`, `borderColor`, and ~40 custom Lucide icons, per-layout `headerStyle` (`standard`/`minimal`/`hidden`) and `bottomDrawerMode` (`auto`/`always`/`never`), customizable pullout bar & queue drawer colors/opacity/radius, and a categorized, context-aware Layout Editor inspector.
- **10 Redesigned Reference Player Presets (v8):** Replaced default presets with 10 visually verified v2 presets (`Immersive` matching the classic mobile layout 1:1, `Lumina`, `Pulse`, `Horizon`, `Wave`, `Hi-Res`, `Prism`, `Aura`, `Console`, `Turntable`) plus shared `_Lyrics` and `_Queue` sub-layouts and a new 6-phone side-by-side README mobile showcase banner.
- **Temporary Guest Listen-Along Mode:** Clients without an Onzoku server configured (or without federation enabled) can now join any Onzoku Listen-Along directly via `kikite://session/<CODE>?server=<url>` or the Guest Join prompt using a temporary session-scoped `guestToken`, with automatic cleanup on leave/end.

### Fixed
- **Full-Bleed Ambient Header Seam:** Painted modular preset backgrounds edge-to-edge behind the status bar, top header, and bottom area so there is no hard dark seam above the gradient.
- **Smooth Listen-Along Sync:** Removed periodic mid-song drift pauses/seeks; playback now only repositions mid-song on explicit user seeks (`seekRevision`) and resyncs cleanly on join and track starts.
- **Session UI Readability:** Resolved an opaque root theme for `showSessionsSheet` so the Listen-Along modal/sheet is always crisp and high-contrast when opened from transparent modular layouts.
- **Adaptive Mobile Data Streaming Quality Picker:** Player UI streaming quality sheet now reads and updates `mobileAudioQuality` (with a `"Mobile Data (Adaptive)"` badge) when network-adaptive transcoding is active on cellular data.
- **Discord RPC Listen-Along Thumbnails & Guest Queue Hydration:** Isolated federated track cover lookups from local album IDs in `DiscordCoverResolver` and retried track hydration instead of sticking on `"Unknown Track"`.

## [0.0.47] - 2026-12-15

### Added
- **Unified Queue Drag-to-Reorder & Quick Remove (`SharedQueueList`):** Extracted a single shared queue list widget used by both `QueuePanel` and modular layout `_QueueModule` tiles, bringing drag-to-reorder handles, always-accessible 1-tap `×` remove buttons (including compact rows), swipe-to-dismiss, right-click/long-press context menus, and `Clear` with `Undo` everywhere.
- **Session Deep-Link Polish:** Added Android `/session/` HTTPS intent-filter, Web `Uri.base.origin` fallback for `/session/:code`, and prevented duplicate deep-link joins on Web.

### Fixed
- **Redundant Queue Pull-Up Bar:** Hidden the expanded player's bottom "Up Next" pull-up bar (`_ModularBottomDrawerBar`) whenever the active modular layout already includes a `queue` tile on screen.
- **Empty Queue Sheet Dragging:** Attached `ScrollController` to empty and filtered-empty states in `SharedQueueList` so bottom-sheet drag gestures continue to work reliably.

## [0.0.46] - 2026-12-15

### Added
- **Restored Classic `Immersive` Preset:** Brought back the pure 4-tile zero-clutter `Immersive` preset for both Portrait (mobile) and Landscape (desktop) with floating cover-art elevation (`shadow: true`), generous negative space, and light translucent `Lyrics`/`Queue` pills.

## [0.0.45] - 2026-12-15

### Added
- **Integrated Per-Tile Lyrics Modes & Edge Fade:** Added `Scrolling` (with smooth vertical `ShaderMask` edge fade), `Spotlight` (3-line floating window), and `Caption` (single active line) lyrics styles, plus per-tile alignment, text scale, karaoke toggle, and tap-to-open-lyrics support in the Layout Editor inspector.
- **Bespoke Per-Layout Sub-Layouts:** Restored visually cohesive sub-layouts for distinct presets (`_Console Lyrics`, `_Spectrum Lyrics`/`_Queue`, `_Wave Lyrics`/`_Queue` with inline `Spotlight`, `_Prism Lyrics`/`_Queue` with portrait inline `Caption`, and `_Hi-Res Lyrics`/`_Queue`), while keeping `_Lyrics`/`_Queue` shared across similar borderless ambient presets.
- **Live Preset Preview:** Added an interactive full-screen Preview button (`eye`) on every preset card in Settings → Player Layouts with `<`/`>` (and arrow-key) cycling, live sub-layout navigation, and one-tap **Use Layout**.

## [0.0.44] - 2026-12-14

### Added
- **Overlapping Tiles, Z-Order & Normalized Snap Grid:** Added `allowOverlap`, per-tile `zIndex` layering, full-bleed tiles (`bleed`), per-tile opacity/corner-radius overrides, canvas padding/gap/radius tokens, and a 1×–4× normalized snap grid density where switching density never shifts existing tiles.
- **9 Redesigned Borderless Player Presets:** Replaced legacy presets with 9 transparent, borderless layouts (`Lumina`, `Spectrum`, `Wave`, `Hi-Res`, `Aura`, `Prism`, `Stage`, `Console`, `Velvet`) plus shared `_Lyrics` and `_Queue` sub-layouts for Portrait (`6×12`) and Landscape (`12×8`).
- **AudioMotion-Inspired Real-Time Visualizer:** Added 5 visualizer styles (`bars`, `area`, `led`, `mirrored`, `line`), 3 color modes (`accent`, `spectrum`, `heat`), gravity peak-hold physics, bottom reflection, 16-band desktop FFT extraction, and per-layout/per-tile visualizer customization.
- **Full-Width README Showcase:** Replaced small half-width mockups with crisp full-width real Flutter-rendered player layout previews and a 3-up mobile portrait gallery.

## [0.0.43] - 2026-12-14

### Added
- **Full Artist Discography Controls:** Enabled full artist Top Songs, Play, and Shuffle across an artist's entire discography.
- **Flush Fitts'-Law Titlebar Buttons:** Refined custom desktop titlebar window controls to sit flush against the window edge for effortless corner targeting.

## [0.0.42] - 2026-12-14

### Fixed
- **Linux Wayland Titlebar Switching & Resize:** Prevented black screens when toggling between native and custom CSD titlebars on Wayland and enabled native-mode window edge resizing.

## [0.0.41] - 2026-12-14

### Added
- **Fast Pre-Caching:** Added a 500 MiB LRU audio stream cache with next-2-tracks prefetch and live cache upgrade, a 500 MiB cover art disk cache with cross-bucket reuse, upcoming lyrics pre-loading, and an L2 SQLite server cache.

### Fixed
- **Gapless, Crossfade & Skip Speed:** Eliminated gapless/crossfade stutters and significantly accelerated track skips.

## [0.0.40] - 2026-12-14

### Added
- **Per-User Integrations & Live MusicBrainz Progress:** Added per-user Integrations settings with live per-library MusicBrainz enrichment progress.
- **1024-Band Configurable Visualizer:** Expanded spectrum visualizer band configuration up to 1024 log-spaced bands.

### Fixed
- Fixed word-synced lyrics seeking drift, Linux Impeller rendering issues, and ambient gradient banding/cutoffs.

## [0.0.39] - 2026-12-14

### Added
- **Self-Service User Settings:** Added Tagging (including Beets re-tagging for existing tracks), per-user Lyrics provider rankings, Sonic analysis, ListenBrainz scrobbling, and personal API keys directly in user Settings.

## [0.0.38] - 2026-12-14

### Added
- **In-App Tag Editor:** Added song, album, and artist metadata tag editor UI for Onzoku libraries.

### Fixed
- Restored Android media controls, added Player UI window drag/chrome, and hardened desktop `mpv` playback & diagnostics.
- Fixed word-synced lyrics overflow, Android MediaSession favorite/churn races, SSE disconnect exceptions, macOS LAN plist/warnings, and unattributed local `.lrc` sidecar labels.

## [0.0.37] - 2026-12-14

### Fixed
- Fixed desktop ambient scrim hard cutoffs and expanded visualizer dynamic range.
- Switched Linux Wayland frameless windows to a 0px CSD titlebar with capture-phase drag gestures.
- Prevented max-quality profile fake-playing states, fixed Win32 frameless window borders, and migrated application IDs to `com.pulsar.kikite`.

## [0.0.35] – [0.0.36] - 2026-12-14

### Added
- **Portrait & Landscape Layout Buckets:** Simplified player layouts to Portrait (`6×12`) and Landscape (`12×8`) buckets with transparent, borderless default presets.
- Added Linux AppStream metadata and satisfied strict `appstreamcli` validation for AppImage CI builds.

### Fixed
- Hardened Linux `mpv_shim` symbol resolution fallback and disabled unused `mpv` 0.42 built-in Lua scripts and input bindings.

## [0.0.33] – [0.0.34] - 2026-12-14

### Fixed
- Eliminated desktop max-quality `libmpv` direct-stream stalls and added `mpv` LuaJIT shim support.
- Fixed linear dB ReplayGain math, PipeWire audio filter handling, listen-along queue/seek sync, Wayland decorations, home carousel prefetch, and auth caching.
- Migrated repository/org references to `Pulsar-DT` and wired automatic Onzoku rebuild dispatch from web Docker releases.

## [0.0.31] – [0.0.32] - 2026-12-14

### Added
- **Unified Full-CRUD Player Layouts & Visual Editor:** Reworked the Player Layouts gallery and Visual Layout Editor with per-preset coloring, a dedicated Settings category hub, AirPlay picker, solo session card, and live `PublicURL` display.

### Fixed
- Fixed desktop lyrics/ambience layering, mobile keep-alive stability, and heart/Android media notification icons.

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
