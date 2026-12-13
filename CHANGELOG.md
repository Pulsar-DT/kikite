# Changelog

## [Unreleased]

### Added
- **iOS & macOS Support:** Full Apple platform builds including native macOS `.dmg` installer and iOS `.ipa` package.
- **Android Auto, Apple CarPlay & Siri:** In-car browseable media trees (Now Playing, Quick Picks, Playlists, Offline Downloads, Library) and Siri voice playback (`INPlayMediaIntent`).
- **Real-Time FFT Audio Visualizer:** Native real-audio spectrum analysis replacing simulated bars.
- **Desktop 10-Band Equalizer & Audio Output Device Selector:** Parametric EQ presets/custom sliders and live audio output routing on desktop.
- **Crossfade Engine:** Configurable smooth crossfade transitions between tracks.
- **Sleep Timer & Playback Speed:** Quick presets (15m / 30m / 60m / end of track) and 0.5x–2.0x speed selector in the expanded player.
- **Desktop Command Palette & Shortcuts Overlay:** Instant search and navigation with `Ctrl+K` / `Cmd+K` and full keyboard shortcut cheat sheet via `?`.
- **Frameless Custom Desktop Titlebar:** Optional borderless window chrome with integrated controls on Linux, macOS, and Windows.
- **Listening Stats & Recap:** Per-period listening hours, play counts, top artists, top albums, top tracks, and daily activity chart.
- **Smart Playlists UI:** Create, edit, and play rule-based Onzoku smart playlists with visual sparkle badges.
- **Beets Tagger Admin Tab:** Manage Onzoku's optional MusicBrainz/Beets auto-tagger and approve matches directly inside Kikite's Admin panel.
- **Offline Mode Upgrades:** Configurable storage cap with LRU eviction, Wi-Fi-only download gating, and automatic downloading of starred tracks.
- **Native Desktop Installers:** Automated release builds for macOS (`.dmg`), Windows (`-setup.exe` Inno Setup), and Linux (`.AppImage`).
- **In-App Update Checker:** Non-intrusive dismissible update banner checking GitHub Releases.

### Fixed
- Fixed Discord Rich Presence swapped track title / artist display.
- Kept playlists visible even when the desktop sidebar is collapsed/compact.
- Reset synced lyrics scroll position to the top when advancing to a new track.
- Fixed transcoded playback seek-to-zero and stalled-buffering issues on weak connections.

## [1.0.0] - 2026-12-08

### Added
- **Playback core & queue:** `media_kit` (Desktop/Web) and `just_audio` + `audio_service` (Android) playback, deterministic shuffle/restore, repeat off/all/one, ReplayGain, gapless toggle, auto-extend queue, server playQueue sync, ScrobbleTracker (`nowPlaying` + 50%/240s submission), and live buffered/cache progress indicators on mini/desktop/expanded seek bars.
- **Library & OpenSubsonic features:** Home hub, Library browser (Albums/Artists/Playlists/Genres/Tracks with sorting and A–Z scrubber), Instant Mix / Radio, Sharing, Uploading, Onzoku native admin dashboard, synced/unsynced + LRC/TTML word-level lyrics, and App logs viewer (with uncaught Flutter/platform error hooks).
- **Desktop layer:** Global keyboard shortcuts (`Space`, `F`, `M`, arrows), Discord Rich Presence (`server` / `mbz_caa` cover resolver), system media controls (MPRIS/SMTC), wake lock toggle, and GitHub Releases self-updater (`rapidfuge/kikite`).
- **Mobile & Chromecast:** Background media notification with transparent monochrome status icon, optional **Dynamic app icon** matching the 6 `AppAccent` presets, directional `QueueTrackPager` cover swipes, haptics, `kikite://` / `kikitedev://` deep links, offline HTTP Range `.part` download manager with storage cap + auto-lyrics, and Chromecast casting (live & offline `LocalCastServer` relay + bidirectional handoff).
- **Web target:** Static SPA bundle (`flutter build web`), `web/Dockerfile` + `web/nginx.conf` deployment setup, `window.__KIKITE_SETTINGS__` server-lock/auto-login support, browser autoplay handling, and preloaded-next-track buffering when gapless is enabled.

### Web Playback Notes
- Web browsers block cross-origin Web Audio API frequency analysis without explicit CORS headers, so no synthetic visualizer is shown on Web.
- Browser `<audio>` lacks sample-accurate decoder gapless across arbitrary formats; Kikite mitigates track transitions by preloading the next stream URL when Gapless playback is enabled.
