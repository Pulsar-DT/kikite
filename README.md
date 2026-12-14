<div align="center">
  <img src="assets/icons/kikite-github-icon.svg" alt="Kikite" width="84" height="84" />
  <h1>Kikite</h1>
  <p><strong>A unified, cross-platform OpenSubsonic music player built with Flutter — designed for desktop, mobile, foldables, web, and the car, and the official companion frontend for <a href="https://github.com/RapidFuge/onzoku">Onzoku</a>.</strong></p>

  <p>
    <a href="https://github.com/RapidFuge/onzoku"><img src="https://img.shields.io/badge/Companion%20Server-Onzoku-2dd4bf?style=flat-square&logo=go&logoColor=white" alt="Companion Server: Onzoku" /></a>
    <a href="https://github.com/RapidFuge/kikite/releases"><img src="https://img.shields.io/github/v/release/RapidFuge/kikite?include_prereleases&style=flat-square&color=2dd4bf" alt="Release" /></a>
    <a href="https://github.com/RapidFuge/kikite/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/RapidFuge/kikite/release.yml?style=flat-square&label=CI" alt="CI" /></a>
    <img src="https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux%20%7C%20Windows%20%7C%20Web-2dd4bf?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/OpenSubsonic-1.16.1-2dd4bf?style=flat-square" alt="OpenSubsonic" />
    <a href="LICENSE"><img src="https://img.shields.io/github/license/RapidFuge/kikite?style=flat-square" alt="License" /></a>
  </p>

  <p>
    <a href="https://github.com/RapidFuge/onzoku"><strong>Onzoku Server (Backend)</strong></a> •
    <a href="#showcase">Showcase</a> •
    <a href="#features">Features</a> •
    <a href="#downloads">Downloads</a> •
    <a href="#building-from-source">Build</a> •
    <a href="PRIVACY.md">Privacy</a>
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
      <img src="docs/images/player-layouts.jpg" alt="Built-in Player Layout Presets across Desktop & Mobile" width="100%" />
      <p align="center"><sub><strong>Built-In Player Layout Presets</strong> — Switch seamlessly between <code>Streamline</code>, <code>Pocket</code>, <code>Deck</code>, <code>Immersive</code>, <code>Studio</code>, and more — each tailored for <code>9:16</code>, <code>1:1</code>, <code>16:9</code>, and <code>21:9</code> displays with a pull-out Up Next queue drawer.</sub></p>
    </td>
    <td width="50%">
      <img src="docs/images/layout-editor.jpg" alt="Visual Player Layout Editor in Settings" width="100%" />
      <p align="center"><sub><strong>Visual Player Layout Editor</strong> — Customize tiles, per-tile colors &amp; styles, composable Layout Switch &amp; Back buttons, <code>_</code>-prefixed sub-layouts, named CRUD presets synced to your account, and cycle-safe Base64 clipboard sharing.</sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/images/modular-sessions.jpg" alt="Federated Listen-Along Sessions & Live Synced Queue" width="100%" />
      <p align="center"><sub><strong>Federated Listen-Along Sessions</strong> — Real-time multi-device &amp; cross-server listen-along sessions with NTP clock offset estimation, adaptive RTT-scheduled playback, synced queues, and Discord Join invites.</sub></p>
    </td>
    <td width="50%">
      <img src="docs/images/lyrics-editor.jpg" alt="Synced Lyrics Editor & Enhanced Now Playing" width="100%" />
      <p align="center"><sub><strong>Synced Lyrics Editor &amp; Now Playing</strong> — Built-in Plain, Line-Synced, and Word-Synced lyrics editor with timing offset controls, sync-kind badge, inline two-tap Re-fetch, and low-latency FFT spectrum visualizer.</sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/images/player-lyrics.jpg" alt="Expanded Now Playing, Real FFT Visualizer & Synced Lyrics" width="100%" />
      <p align="center"><sub><strong>Expanded Now Playing</strong> — Dynamic cover-art ambience, real-time FFT spectrum visualizer across all platforms, ReplayGain, sleep timer, playback speed, and word-level synced lyrics.</sub></p>
    </td>
    <td width="50%">
      <img src="docs/images/mobile-auto.jpg" alt="Kikite Mobile, Android Auto & Apple CarPlay" width="100%" />
      <p align="center"><sub><strong>Mobile &amp; Automotive</strong> — Native iOS &amp; Android experience with offline downloads, Chromecast, Android Auto, Apple CarPlay, and Siri voice playback.</sub></p>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/images/themes-editorial.jpg" alt="8 Multi-Tone Curated Themes & Foldable Book Mode" width="100%" />
      <p align="center"><sub><strong>8 Multi-Tone Themes &amp; Foldables</strong> — Curated palettes (Dark, Light, AMOLED, Midnight, Nordic, Espresso, Sakura, Forest) with per-user synced preferences plus Book &amp; Tabletop foldable layouts.</sub></p>
    </td>
    <td width="50%">
      <img src="docs/images/tagger-uploads.jpg" alt="Streaming Folder Uploads & Native Onzoku Beets Tagger" width="100%" />
      <p align="center"><sub><strong>Streaming Uploads &amp; Native Server Admin</strong> — Stream folders &amp; archives with live progress, plus manage Onzoku's Sonic Analyzer, runtime settings, and Visual Beets Tagger directly inside Kikite.</sub></p>
    </td>
  </tr>
</table>

---

## Features

### Audio & Playback
- **Cross-Platform Playback Engines** — `media_kit` on Desktop & Web; `just_audio` + `audio_service` on Android & iOS with background playback, lock-screen controls, and next-track preloading.
- **Shared & Federated Listen-Along Sessions** — Host or join real-time multi-device and cross-server listening sessions right from the sidebar or fullscreen player, with NTP clock offset estimation, adaptive RTT-scheduled `startAtMs` playback, periodic drift correction, federated queue thumbnails & lyrics, and Discord Rich Presence `Join Listen-Along` invites.
- **Low-Latency Real-Time FFT Visualizer** — True frequency spectrum visualization driven by actual audio output across **Desktop, Web, Android, and iOS** (using `MTAudioProcessingTap` on iOS, `Visualizer` on Android, `AnalyserNode` on Web, and low-latency mpv buffers on Desktop), `dt`-normalized for arbitrary refresh rates (60 / 120 / 240 / 480 Hz).
- **Onzoku Server Transcode Profiles** — Automatically discovers and displays your Onzoku server's enabled transcode profiles in Streaming Quality and Mobile Data Quality settings (with seamless fallback to built-in presets on other OpenSubsonic servers).
- **Desktop 10-Band Equalizer & Output Routing** — Parametric EQ presets/custom bands and live audio output device switching.
- **Crossfade, ReplayGain & Gapless** — Smooth configurable crossfades, track/album ReplayGain loudness normalization, and gapless playback.
- **Sleep Timer & Playback Speed** — Quick sleep timer presets (`15m`, `30m`, `60m`, end of track) and `0.5x`–`2.0x` playback speed control.
- **Smart Offline Mode** — Resumable `.part` downloads, configurable storage cap with LRU eviction, Wi-Fi-only gating, auto-download starred tracks, and offline lyrics caching.
- **Built for Scale & High-Refresh Smoothness** — Virtualized large playlists/libraries/queues with fixed extents, sliding-window Android MediaSession sync (safe for 10,000+ track queues), O(1) offline cover lookups, off-isolate JSON parsing, monotonic microsecond lyrics timing, and Android high-refresh display mode selection.
- **Chromecast (Android & iOS)** — Native Google Cast with Cast-safe codec transcoding, local offline HTTP Range relay, bidirectional queue/playback handoff, and persistent mobile casting status bar.
- **Streaming Uploads** — Stream single files, whole folders (preserving relative paths + `cover.jpg`/`.lrc`), and `.zip`/`.tar.*` archives directly from disk with live byte progress, cancel, and Beets album batching.

### Design, Themes & Adaptive Topologies
- **Unified Player Layouts & Visual Editor** — Configure your Now Playing experience in **Settings → Player Layout** with built-in presets (`Streamline`, `Pocket`, `Deck`, `Immersive`, `Docked + Specs`, `Studio`, `Lyrics Focus`, `Audio Engineer`, `Minimal`), per-tile styling (transparent/frosted/solid/accent/custom hex, borders, title overlay modes, lyrics-only view), composable **Layout Button** tiles (swap to any layout or pop back `N` levels), `_`-prefixed sub-layouts, full named preset CRUD synced to your account across devices, high-DPI aspect-ratio preview frames (`9:16`, `1:1`, `16:9`, `21:9`), cycle-safe Base64 clipboard import/export, and a pull-out Up Next queue drawer.
- **8 Curated Multi-Tone Themes & Synced Per-User Preferences** — `Dark`, `Light`, `AMOLED`, `Midnight`, `Nordic`, `Espresso`, `Sakura`, and `Forest` palettes with 6 accent presets, dynamic cover-art ambience (`Blur`, `Gradient`, `Solid`, `None`), and automatic per-user preference sync on Onzoku while keeping hardware/device settings local.
- **Adaptive Desktop & Mobile Settings** — Two-pane desktop settings layout and clean flat mobile settings list.
- **Foldables & Unconventional Displays** — Native `MediaQuery.displayFeaturesOf` support for **Book mode** (hinge-aligned split panes in Expanded Player & Server Admin), **Tabletop / Flex mode** (top artwork/lyrics + bottom controls), ultra-narrow cover screens (`< 340dp`), and ultra-wide monitors (`>= 1920dp`).
- **Frameless Custom Desktop Titlebar** — Optional borderless window chrome on Linux (Wayland & X11), macOS, and Windows (Win32 DWM + edge resize).
- **Command Palette & Keyboard Navigation** — Instant fuzzy search and navigation via `Ctrl+K` / `Cmd+K` and full shortcut reference via `?`.
- **System Integrations** — Desktop Discord Rich Presence (with listen-along party & Join button), **Server-Side Discord Gateway Presence** configuration (updates Discord from any device), Web Media Session API, MPRIS (Linux) & SMTC (Windows) media keys, wake lock toggle, and in-app GitHub Releases updater (with Android **Shizuku + PackageInstaller** self-update support).

### Mobile & Automotive
- **Android Auto & Apple CarPlay** — Glanceable in-car browsing for Now Playing, Quick Picks, Playlists, Offline Downloads, and Library.
- **Siri Voice Playback** — Native `INPlayMediaIntent` support on iOS.
- **Cross-Platform Deep Links & Mobile Polish** — `kikite://` and `onzoku://` custom URL schemes across Android, iOS, macOS, Windows, and Linux (bundled `.desktop` + installer script), swipeable cover-art queue pager, haptics, and dynamic app icons matching your accent color.

### OpenSubsonic & Onzoku Power Features
- **Full OpenSubsonic Support** — Works with any OpenSubsonic/Subsonic server (Onzoku, Navidrome, Gonic, Subsonic) with multi-server switching, Instant Mix / Radio, sonic similarity, server `playQueue` sync, and scrobbling.
- **Synced Lyrics & Built-In Lyrics Editor** — LRC and TTML karaoke-style line/word-synced lyrics with sync-kind indicator, inline two-tap **Re-fetch**, and a full **Synced Lyrics Editor** supporting Plain, Line-Synced, and Word-Synced authoring plus static timing offsets saved directly to your Onzoku server.
- **Listening Stats & Recap** — Track your listening hours, play counts, top artists/albums/tracks, and daily activity trends.
- **Smart Playlists** — Create, edit, and play dynamic rule-based Onzoku smart playlists directly from Kikite.
- **Built-In Onzoku Server Admin** — Editorial dashboard to manage libraries, scans, users (including renaming admin/self), API keys, **Sonic Analyzer** (with worker count & library stats), **Visual Beets MusicBrainz Tagger**, transcode profiles/cache, lyrics providers, runtime server settings, and server logs right inside Kikite.

---

## Downloads

Pre-built installers and packages are published automatically on [GitHub Releases](https://github.com/RapidFuge/kikite/releases):

| Platform | Package Format | Notes |
|---|---|---|
| **macOS** | `.dmg` | Apple Silicon native app bundle |
| **Windows** | `-setup.exe` / `.zip` | Inno Setup installer & portable archive |
| **Linux** | `.AppImage` / `.tar.gz` | x86_64 & ARM64 AppImage & tarball (Wayland & X11 + `.desktop` deep-link installer) |
| **Android** | `.apk` (`--split-per-abi`: `arm64` + `armv7`) | Includes Android Auto, Chromecast, Foldables & Shizuku/PackageInstaller self-updater |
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

Requires **Flutter 3.50+** (Dart SDK `^3.14.0`).

```bash
git clone https://github.com/RapidFuge/kikite.git
cd kikite
flutter pub get

# Regenerate Drift database bindings when modifying persistence tables/queries
dart run build_runner build --delete-conflicting-outputs
```

Run or build for your target platform (pass `--dart-define=KIKITE_VERSION=x.y.z` to embed a release version):

```bash
# Desktop
flutter build linux --release --dart-define=KIKITE_VERSION=0.0.30
flutter build macos --release --dart-define=KIKITE_VERSION=0.0.30
flutter build windows --release --dart-define=KIKITE_VERSION=0.0.30

# Mobile (pass -PkikiteAllowDebugReleaseSigning=true via Gradle for local unsigned Android release builds)
flutter build apk --release --split-per-abi --dart-define=KIKITE_VERSION=0.0.30
flutter build ios --release --no-codesign --dart-define=KIKITE_VERSION=0.0.30

# Web SPA
flutter build web --release --dart-define=KIKITE_VERSION=0.0.30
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

- Contributor & agent guide: [`AGENTS.md`](AGENTS.md)
- Privacy policy: [`PRIVACY.md`](PRIVACY.md)
- Technical specification: [`docs/tech-spec.md`](docs/tech-spec.md)
- Changelog: [`CHANGELOG.md`](CHANGELOG.md)

---

## Companion Server

Looking for a fast, self-hosted OpenSubsonic server with federated listen-along sessions, server-side Discord presence, a multi-worker sonic analyzer, real-time watching, smart playlists, EBU R128 ReplayGain, visual Beets tagging, and Kikite Web built in? Check out **[Onzoku](https://github.com/RapidFuge/onzoku)**.

## License

Licensed under the terms in [`LICENSE`](LICENSE).
