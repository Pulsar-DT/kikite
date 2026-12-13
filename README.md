<div align="center">
  <img src="assets/icons/kikite.png" alt="Kikite" width="84" height="84" />
  <h1>Kikite</h1>
  <p><strong>A unified, cross-platform OpenSubsonic music player built with Flutter — designed for desktop, mobile, web, and the car.</strong></p>

  <p>
    <a href="https://github.com/RapidFuge/kikite/releases"><img src="https://img.shields.io/github/v/release/RapidFuge/kikite?include_prereleases&style=flat-square&color=2dd4bf" alt="Release" /></a>
    <a href="https://github.com/RapidFuge/kikite/actions"><img src="https://img.shields.io/github/actions/workflow/status/RapidFuge/kikite/release.yml?style=flat-square&label=CI" alt="CI" /></a>
    <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux%20%7C%20Windows%20%7C%20Web-2dd4bf?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/OpenSubsonic-1.16.1-2dd4bf?style=flat-square" alt="OpenSubsonic" />
    <a href="LICENSE"><img src="https://img.shields.io/github/license/RapidFuge/kikite?style=flat-square" alt="License" /></a>
  </p>

  <p>
    <a href="#showcase">Showcase</a> •
    <a href="#features">Features</a> •
    <a href="#downloads">Downloads</a> •
    <a href="#building-from-source">Build</a> •
    <a href="https://github.com/RapidFuge/onzoku">Onzoku Server</a>
  </p>
</div>

<p align="center">
  <img src="docs/images/desktop-hero.jpg" alt="Kikite Desktop Home & Quick Picks" width="100%" />
</p>

---

## Showcase

<table>
  <tr>
    <td width="50%">
      <img src="docs/images/player-lyrics.jpg" alt="Expanded Now Playing, Real FFT Visualizer & Synced Lyrics" width="100%" />
      <p align="center"><sub><strong>Expanded Now Playing</strong> — Dynamic cover-art ambience, real-time FFT spectrum visualizer, ReplayGain, sleep timer, playback speed, and word-level synced lyrics.</sub></p>
    </td>
    <td width="50%">
      <img src="docs/images/mobile-auto.jpg" alt="Kikite Mobile, Android Auto & Apple CarPlay" width="100%" />
      <p align="center"><sub><strong>Mobile & Automotive</strong> — Native iOS & Android experience with offline downloads, Chromecast, Android Auto, Apple CarPlay, and Siri voice playback.</sub></p>
    </td>
  </tr>
  <tr>
    <td colspan="2">
      <img src="docs/images/tagger-uploads.jpg" alt="Streaming Folder Uploads & Native Onzoku Beets Tagger" width="100%" />
      <p align="center"><sub><strong>Streaming Uploads & Native Server Admin</strong> — Stream entire folders & archives with live byte progress and cancel, plus manage Onzoku's Visual Beets MusicBrainz Tagger directly inside Kikite.</sub></p>
    </td>
  </tr>
</table>

---

## Features

### Audio & Playback
- **Cross-Platform Playback Engines** — `media_kit` on Desktop & Web; `just_audio` + `audio_service` on Android & iOS with background playback and lock-screen controls.
- **Real-Time FFT Audio Visualizer** — Live frequency spectrum visualization driven by actual audio output.
- **Desktop 10-Band Equalizer & Output Routing** — Parametric EQ presets/custom bands and live audio output device switching.
- **Crossfade, ReplayGain & Gapless** — Smooth configurable crossfades, track/album ReplayGain loudness normalization, and gapless playback.
- **Sleep Timer & Playback Speed** — Quick sleep timer presets (`15m`, `30m`, `60m`, end of track) and `0.5x`–`2.0x` playback speed control.
- **Smart Offline Mode** — Resumable `.part` downloads, configurable storage cap with LRU eviction, Wi-Fi-only gating, auto-download starred tracks, and offline lyrics caching.
- **Built for Scale & 60/120fps Smoothness** — Virtualized large playlists/libraries/queues with fixed extents, sliding-window Android MediaSession sync (safe for 10,000+ track queues), O(1) offline cover lookups, off-isolate JSON parsing for large payloads, and zero-jank playback ticks.
- **Chromecast (Android & iOS)** — Native Google Cast with Cast-safe codec transcoding, local offline HTTP Range relay, bidirectional queue/playback handoff, and persistent mobile casting status bar.
- **Streaming Uploads** — Stream single files, whole folders (preserving relative paths + `cover.jpg`/`.lrc`), and `.zip`/`.tar.*` archives directly from disk with live byte progress, cancel, and Beets album batching.

### Design & Desktop Ergonomics
- **Adaptive Craft** — Dark, Light, and AMOLED themes with 6 accent presets (default Teal `#2DD4BF`), dynamic cover-art ambience (Blur / Gradient / Solid), and customizable Home layout.
- **Frameless Custom Desktop Titlebar** — Optional borderless window chrome on Linux, macOS, and Windows.
- **Command Palette & Keyboard Navigation** — Instant fuzzy search and navigation via `Ctrl+K` / `Cmd+K` and full shortcut reference via `?`.
- **Compact Sidebar with Persistent Playlists** — Playlists stay accessible even when the desktop sidebar is collapsed.
- **System Integrations** — Discord Rich Presence, MPRIS (Linux) & SMTC (Windows) media keys, wake lock toggle, and a non-intrusive in-app GitHub Releases update banner.

### Mobile & Automotive
- **Android Auto & Apple CarPlay** — Glanceable in-car browsing for Now Playing, Quick Picks, Playlists, Offline Downloads, and Library.
- **Siri Voice Playback** — Native `INPlayMediaIntent` support on iOS.
- **Mobile Polish** — Swipeable cover-art queue pager, haptics, dynamic app icons matching your accent color, and `kikite://` deep links.

### OpenSubsonic & Onzoku Power Features
- **Full OpenSubsonic Support** — Works with any OpenSubsonic/Subsonic server (Onzoku, Navidrome, Gonic, Subsonic) with multi-server switching, Instant Mix / Radio, server `playQueue` sync, and scrobbling.
- **Word-Level Synced Lyrics** — LRC and TTML karaoke-style synced lyrics with automatic scroll-to-top on track change.
- **Listening Stats & Recap** — Track your listening hours, play counts, top artists/albums/tracks, and daily activity trends.
- **Smart Playlists** — Create, edit, and play dynamic rule-based Onzoku smart playlists directly from Kikite.
- **Built-In Onzoku Admin Dashboard** — Manage libraries, users, transcode cache, lyrics providers, and the **Visual Beets MusicBrainz Tagger** right inside Kikite.

---

## Downloads

Pre-built installers and packages are published automatically on [GitHub Releases](https://github.com/RapidFuge/kikite/releases):

| Platform | Package Format | Notes |
|---|---|---|
| **macOS** | `.dmg` | Universal / Apple Silicon native app bundle |
| **Windows** | `-setup.exe` / `.zip` | Inno Setup installer & portable archive |
| **Linux** | `.AppImage` / `.tar.gz` | x86_64 AppImage & tarball |
| **Android** | `.apk` | Includes Android Auto & Chromecast |
| **iOS** | `.ipa` | Includes Apple CarPlay & Siri support |
| **Web** | Static SPA / Docker | Also **bundled out of the box** in [`ghcr.io/rapidfuge/onzoku`](https://github.com/RapidFuge/onzoku) |

---

## Keyboard Shortcuts (Desktop)

| Shortcut | Action |
|---|---|
| `Ctrl+K` / `Cmd+K` | Open Command Palette |
| `?` | Show Keyboard Shortcuts Overlay |
| `Space` | Play / Pause |
| `←` / `→` | Seek Backward / Forward |
| `Shift+←` / `Shift+→` | Previous / Next Track |
| `↑` / `↓` | Volume Up / Down |
| `M` | Mute / Unmute |
| `F` | Toggle Expanded Now Playing |

---

## Building from Source

Requires **Flutter 3.41+** (Dart SDK `^3.14.0`).

```bash
git clone https://github.com/RapidFuge/kikite.git
cd kikite
flutter pub get
```

Run or build for your target platform:

```bash
# Desktop
flutter build linux --release
flutter build macos --release
flutter build windows --release

# Mobile
flutter build apk --release
flutter build ios --release --no-codesign

# Web SPA
flutter build web --release
```

### Web Deployment (Standalone Docker)

```bash
cp web/settings.example.js web/settings.js
# Optionally configure serverLock / serverUrl in web/settings.js
docker build -f web/Dockerfile -t kikite-web .
docker run -p 8080:80 kikite-web
```

---

## Development & Verification

```bash
# Static analysis (must be 0 issues)
flutter analyze

# Unit & widget test suite
flutter test
```

- Technical specification: [`docs/tech-spec.md`](docs/tech-spec.md)
- Changelog: [`CHANGELOG.md`](CHANGELOG.md)

---

## Companion Server

Looking for a fast, self-hosted OpenSubsonic server with real-time watching, smart playlists, EBU R128 ReplayGain, visual Beets tagging, and Kikite Web built in? Check out **[Onzoku](https://github.com/RapidFuge/onzoku)**.

## License

Licensed under the terms in [`LICENSE`](LICENSE).
