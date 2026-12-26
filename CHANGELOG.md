# Changelog

All notable changes to Kikite are documented in this file. Release versions follow the `v0.0.x` tags published on GitHub Releases.

## [Unreleased]

## [0.2.0] - 2026-12-26

### Added
- **Native Android Software DSP (`KikiteDspAudioProcessor`), Limiter & Night Mode DRC:** Added a native software 10-band parametric EQ, mono downmix, and stereo balance processor on Android alongside a soft-knee true-peak limiter (`-0.5 dBFS`) and **Night Mode DRC** across both Android and the desktop `libmpv` filter chain.
- **Fallback ReplayGain Pre-Amp for Untagged Tracks:** Added a configurable fallback ReplayGain pre-amp (default `-4.0 dB`) applied to tracks without ReplayGain tags so untagged music stays volume-matched with tagged albums.
- **Album-Aware Smart Crossfade:** Automatically keeps transitions gapless between consecutive tracks of the same album while engaging crossfade across different albums, playlists, and shuffled queues.
- **Throughput-Aware Adaptive Quality:** Automatically downgrades streaming quality during sustained low throughput and recovers smoothly with hysteresis once bandwidth stabilizes.
- **Audiobook / Long-Form Engine & Enhanced Sleep Timer:** Added automatic position bookmarking and pause-duration-scaled smart-rewind for long-form audio/audiobooks, plus `+5m` / `+15m` quick extensions and an **End of Album** mode for the Sleep Timer.
- **Queue Replacement Undo Ring Buffer:** Added a 5-snapshot undo ring buffer so accidental queue replacements or clears can be rolled back across multiple steps.
- **Lifecycle-Aware Background Power Mode:** Automatically suspends visualizers and relaxes background timers when minimized or backgrounded while keeping audio uninterrupted, and caps the desktop visualizer to 60 Hz (`16 ms`).
- **Dedicated Compact Desktop Mini-Player Surface:** Added a standalone compact mini-player window (~340×480 with an ultra-compact strip down to 300×180), always-on-top pin toggle, and integrated Up Next drawer.
- **Desktop Drag-and-Drop to Queue & Sidebar Playlists:** Drag tracks and albums directly onto the docked Queue or sidebar playlists on desktop.
- **Expanded Player Touch Gestures & Enhanced Seekbar:** Added artwork swipe-to-skip and double-tap `±10s` seek gestures, plus seekbar hover scrub previews, bookmark ticks, and A-B loop brackets.
- **Unified Search with Offline Fallback:** Extended search across **Playlists** and **Genres** with seamless automatic fallback to the local offline library when disconnected.
- **Resilient Downloads & "Keep Synced Offline":** Added exponential-backoff auto-retry, **Retry All Failed**, configurable download concurrency (`1×`–`6×`), **Verify & Repair**, and per-collection **"Keep Synced Offline"** two-way pruning with shared-track reference counting.
- **Durable Offline Mutation Queue & Outbox UI:** Unified offline stars, ratings, playlist edits, and scrobbles into a persistent coalescing mutation queue with an inspectable **Outbox** UI.
- **LAN mDNS Server Discovery & QR Login Import:** Automatically discovers OpenSubsonic/Onzoku servers on the local network via mDNS and supports importing server credentials via QR code on the connect screen.
- **Auth-Expired Banner & SWR Reconnect Revalidation:** Displays an actionable banner when server credentials expire and automatically revalidates SWR caches on offline-to-online recovery.
- **Overhauled Manage Uploads View:** Redesigned the Manage Uploads sheet to show live **Beets Tagging Queue** status alongside **Music Libraries** with one-click **Scan**, **Force Rescan**, and **Browse** actions.
- **Expanded CarPlay & Android Auto Browsing:** Added live **"Up Next"** queue, **Genres**, **Internet Radio**, and **Podcasts** sections to both Apple CarPlay and Android Auto.
- **Cross-Repo Onzoku Client Support:** Added `Authorization: Bearer` header authentication, real-time SSE user event streaming (`UserEventsClient`), **Sonic Mix**, **Acoustic Radio**, **Freeze Smart Playlist**, collaborative playlist roles (`viewer` / `editor`) with conflict-safe playlist patching, and ListenBrainz-compatible multi-target scrobbling.

## [0.0.75] - 2026-12-19

### Added
- **Android TV / Google TV / Fire TV Support & 10-Foot TV Mode:** Added a full 10-foot Leanback interface (`TvShell`, `TvNowPlayingScreen`, `TvPairScreen`, and D-pad focus widgets) with Android `LEANBACK_LAUNCHER` manifest support, a dedicated `tv_banner` drawable, and automatic Android TV detection (`UiModeManager.UI_MODE_TYPE_TELEVISION` / `PackageManager.FEATURE_LEANBACK`) via `TvPlatformDetector`.
- **Toggleable TV / 10-Foot Mode Setting:** Added **Settings → Appearance → TV / 10-Foot Mode** (`Auto`, `On`, `Off`) so any device (Desktop, Mobile, Tablet, or Web) can preview or use the 10-foot D-pad interface, plus **Exit TV Mode** in **TV Settings**.
- **Zero-Typing QR & 6-Character TV Device Pairing:** Added `TvPairScreen` (`POST /rest/onzoku/devicePair/start` & `GET /rest/onzoku/devicePair/poll`), **Settings → Server & Account → Pair a TV / Device** approval dialog (`POST /rest/onzoku/devicePair/approve`), and `/pair/:code` (`kikite://pair/<CODE>`) deep-link approval flow so TVs receive a personal API key without typing passwords on a remote.
- **TV Screensaver, OLED Burn-In Shift & Always-Ready Target:** Added configurable **Screensaver Delay** (`Off`, `15s`, `20s`, `30s`, `60s`), **OLED Burn-In Pixel Shift**, and **Always-Ready TV Target Session** auto-advertising for Listen-Along handoff in **TV Settings**.

## [0.0.73] - 2026-12-18

### Added
- **Android 10-Band Equalizer:** Wired native `AndroidEqualizer` parameters on Android with smooth 10-band interpolation matching the desktop parametric EQ presets and custom bands.
- **Dual-Deck Overlapping Crossfade:** Implemented true dual-deck equal-power overlapping crossfade playback on desktop (`media_kit`), eliminating hard cuts between tracks.
- **Desktop System Tray & Always-On-Top Mini-Player:** Added native **Minimize to system tray** support, tray playback controls, and a compact always-on-top **Mini-Player** mode across Linux, macOS, and Windows.
- **Windows SMTC Artwork, Timeline & Seek:** Added live album artwork, timeline duration/position reporting, and seek scrubbing support to Windows System Media Transport Controls (SMTC).
- **Android Now Playing Home Screen Widget:** Added a native Android home screen widget (`KikiteMediaWidgetProvider`) displaying artwork, track info, and Play/Pause/Previous/Next transport controls.
- **SQLite Offline Scrobble Queue (`PendingScrobbles`):** Persisted failed or offline playback scrobbles in SQLite and automatically flushed them when connectivity returns.
- **Secure Credential Storage:** Added platform-native secure storage (`SecureCredentialStore`) for saved server credentials and API keys.
- **Auto Light/Dark System Theme Pair:** Added **Follow system light/dark** in **Settings → Appearance** with independent Light and Dark theme selectors.
- **QR Sharing for Sessions & Shares:** Added scannable QR code modals for Listen-Along session invites and public share links.
- **Full-Catalog Library Views & Multi-Select:** Added **Genres**, **Decades**, and **Folders** browse tabs, full-catalog library sorting and filtering, and **Multi-Select** bulk track actions (Play, Queue, Add to Playlist, Download, Star).
- **Transcode Cache Admin UI:** Added live transcode cache file count, disk usage, and one-click **Clear Cache** inside **Server admin → Transcoding**.
- **Acoustic Bridge (Sonic Path) UI:** Added the interactive **Acoustic Bridge (Sonic Path)** dialog (`sonic_path_dialog`) to build smooth transition queues and playlists between any two tracks.
- **Enhanced Smart Playlists & M3U8 Import/Export:** Added expanded rule fields/operators, nested rule groups, live **Smart Playlist Preview**, and `.m3u8` playlist import & export.
- **Layout Editor Draft, Undo/Redo & Keyboard Shortcuts:** Added local draft isolation with Save/Discard protection, Undo/Redo history (`Ctrl+Z` / `Ctrl+Shift+Z` / `Ctrl+Y`), and keyboard shortcuts (`Ctrl+S`, `Ctrl+D`, Arrow nudge, `Shift+Arrow` resize, `Delete`/`Backspace`, `Escape`).
- **Command Palette, Stats & Search Upgrades:** Added Top Genres breakdown in Stats, Acoustic Bridge & Equalizer commands in the Command Palette, and improved search interactions.

### Changed
- **Desktop Media Playback Speed:** Synchronized playback speed state across desktop `media_kit` and OS media controls (MPRIS, macOS, Windows SMTC).

### Fixed
- **Audio Stream Cache Integrity & Timeouts:** Hardened `AudioStreamCache` file completeness checks, atomic writes, and fetch timeouts to prevent partial or corrupt cached streams.
- **iOS Visualizer Pause Freeze:** Fixed native `VisualizerPlugin.swift` tap/buffer handling when pausing or swiping away on iOS.

## [0.0.72] - 2026-12-18

### Fixed
- **Android Auto Queue Persistence & Auto-Resume:** Persisted local playback queues across process restarts and automatically resumed Android Auto `MediaSession` state on reconnect.

## [0.0.71] - 2026-12-18

### Fixed
- **Windows `lavfi` Audio Filter Fallback & Frameless Window Dragging:** Added graceful fallback when `libmpv` `lavfi` equalizer filters are unsupported on Windows and fixed frameless titlebar window dragging.

## [0.0.70] - 2026-12-17

### Added
- **Desktop Window Transparency & Opacity Slider:** Added **Transparent window** toggle and **Window opacity** slider (`20%–95%`) across Linux, macOS, and Windows.

## [0.0.69] - 2026-12-17

### Changed
- Updated settings hub test assertions for Server admin navigation.

## [0.0.68] - 2026-12-17

### Added
- **Dedicated Onzoku Manager (`/onzoku`):** Consolidated Uploads & Ingest, Tagging & Beets, Sonic Analysis, Lyrics & Sync, Integrations, Server-Side Discord Presence, and API Keys into a unified workspace accessible from Settings and navigation.
- **Material You AMOLED Theme:** Added `Material You AMOLED` pairing true-black `#000000` surfaces with live system/matugen dynamic colors.

## [0.0.67] - 2026-12-17

### Fixed
- **Audio Specs, Seekbar Alignment & Beets Diffs:** Fixed transcoded audio spec badges, edge-to-edge modular seekbar alignment, and per-track Beets metadata diff previews.

## [0.0.66] - 2026-12-16

### Fixed
- **Mobile Visualizer AGC & Pause/Swipe Freeze:** Scaled mobile visualizer AGC to per-band peaks and fixed playback/visualizer freezes after pausing and swiping off on Android and iOS.

## [0.0.65] - 2026-12-16

### Fixed
- **Mobile FFT DSP Parity:** Switched Android and iOS native visualizer plugins to Hann-windowed Parseval band-integrated FFT.

## [0.0.64] - 2026-12-16

### Fixed
- **ActionBar Layout Switch & Editor Backdrop Parity:** Unified `ActionBar` layout-switch items and matched Visual Layout Editor theme backdrops to the live player.

## [0.0.63] - 2026-12-16

### Fixed
- **Android Auto Hardening:** Hardened cold-start media browsing, recent queue resumption, patchy-signal offline fallbacks, and `MediaSession` transport controls (plus live emulator instrumentation tests).

## [0.0.62] - 2026-12-15

### Added
- **Desktop Search Quick Actions:** Added right-click Quick Action Menu (QAM) and inline queue/radio buttons to desktop search results.

## [0.0.61] - 2026-12-15

### Fixed
- **User Preset Protection & Lyrics Cache Keys:** Protected `userModified` presets from default migrations and keyed L2 SQLite lyrics cache entries by `enhanced`/structured mode.

## [0.0.60] - 2026-12-15

### Fixed
- **Seekbar/Volume Accent Tint & Buffer Indicator:** Tinted seekbar and volume tracks with the active accent color, added a playback buffer indicator, and revealed Up Next near track end.

## [0.0.59] - 2026-12-15

### Fixed
- **Queue Cover Art Aspect Ratio:** Removed `ListTile` leading height clamping so queue cover thumbnails stay true 1:1 squares.

## [0.0.58] - 2026-12-15

### Added
- **Bidirectional Stack Groups & Expand-When-Panel-Hidden Primitives:** Added new modular layout primitives and migrated `Immersive` to v13.

## [0.0.57] - 2026-12-15

### Added
- **Inactivity Auto-Hide, Queue Density & Collapsible Side Panel:** Added per-tile inactivity auto-hide, Queue row density modes, and OG `Immersive` collapsible side panel.

## [0.0.56] - 2026-12-15

### Fixed
- **Playback Startup & Android Session Recovery:** Optimized playback startup latency, fixed Android session recovery and visualizer DSP parity, and fixed headless CI tests.

## [0.0.55] - 2026-12-15

### Added
- **Cover Blur Backdrop & Fullscreen Lyrics Surface Hiding:** Added `Cover Blur` ambience/backdrop mode, `hideBgInFullscreen` for lyrics tiles, and independent lyrics tab backgrounds.

## [0.0.54] - 2026-12-15

### Changed
- Removed cover-art drop shadows from all default player presets (v11).

## [0.0.53] - 2026-12-15

### Changed
- Ported legacy `Immersive` pixel-perfectly to modular layout v10 and removed the legacy bypass.

## [0.0.52] - 2026-12-15

### Changed
- Unified `QueuePanel` buttons into the modular `queue` tile and restored `Immersive` `_Lyrics` & `_Queue` sub-layouts (v9).

## [0.0.51] - 2026-12-15

### Changed
- Switched GitHub Release asset filenames to stable unversioned names for direct latest-release download links.

## [0.0.50] - 2026-12-15

### Added
- **Material You System Dynamic Theme:** Added automatic Material You palette detection (`~/.config/kikite/colors.json`, GTK4/GTK3 CSS, XDG Desktop Portal, Android 12+ `CorePalette`, Windows/macOS accents) with live hot-reload and authentic rendered README screenshots.

## [0.0.49] - 2026-12-15

### Fixed
- Decoupled `trackLyricsProvider` from `MediaKit` via `guestSessionCredentialsProvider` so Temporary Guest lyrics work cleanly across platforms.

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
