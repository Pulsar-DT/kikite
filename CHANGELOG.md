# Changelog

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
