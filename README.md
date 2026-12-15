<div align="center">
  <img src="assets/icons/kikite-github-icon.svg" alt="Kikite" width="84" height="84" />
  <h1>Kikite</h1>
  <p><strong>A unified, cross-platform OpenSubsonic music player built with Flutter — designed for desktop, mobile, foldables, web, and the car, and the official companion frontend for <a href="https://github.com/Pulsar-DT/onzoku">Onzoku</a>.</strong></p>

  <p>
    <a href="https://github.com/Pulsar-DT/onzoku"><img src="https://img.shields.io/badge/Companion%20Server-Onzoku-2dd4bf?style=flat-square&logo=go&logoColor=white" alt="Companion Server: Onzoku" /></a>
    <a href="https://github.com/Pulsar-DT/kikite/releases"><img src="https://img.shields.io/github/v/release/Pulsar-DT/kikite?include_prereleases&style=flat-square&color=2dd4bf" alt="Release" /></a>
    <a href="https://github.com/Pulsar-DT/kikite/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/Pulsar-DT/kikite/release.yml?style=flat-square&label=CI" alt="CI" /></a>
    <img src="https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux%20%7C%20Windows%20%7C%20Web-2dd4bf?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/OpenSubsonic-1.16.1-2dd4bf?style=flat-square" alt="OpenSubsonic" />
    <a href="LICENSE"><img src="https://img.shields.io/github/license/Pulsar-DT/kikite?style=flat-square" alt="License" /></a>
  </p>

  <p>
    <a href="https://github.com/Pulsar-DT/onzoku"><strong>Onzoku Server (Backend)</strong></a> •
    <a href="#documentation--wiki">Docs &amp; Wiki</a> •
    <a href="#showcase">Showcase</a> •
    <a href="#features">Features</a> •
    <a href="#downloads">Downloads</a> •
    <a href="#building-from-source">Build</a> •
    <a href="PRIVACY.md">Privacy</a>
  </p>
</div>

<p align="center">
  <img src="docs/images/desktop-hero.png" alt="Kikite Desktop Home & Quick Picks" width="100%" />
</p>

---

## Documentation & Wiki

Full user guides are available on the **[Kikite GitHub Wiki](https://github.com/Pulsar-DT/kikite/wiki)** and mirrored in-repo under [`docs/`](docs/README.md):

- **[Getting Started](docs/getting-started.md)** — Platforms, server setup, Temporary Guest Listen-Along, desktop titlebar & 4K/HiDPI `AppScale`
- **[Player Layouts & Visual Editor](docs/player-layouts-and-editor.md)** — Modular Player Layout Engine v2, 23 atomic modules, 10 v8 presets, `_Lyrics`/`_Queue` sub-layouts, Live Preset Preview & sharing
- **[Audio Visualizer & Playback](docs/audio-visualizer-and-playback.md)** — 7-style FFT visualizer, 500 MiB audio/cover caches, adaptive Mobile Data picker, 10-band EQ, ReplayGain & `SharedQueueList`
- **[Listen-Along & Discord RPC](docs/listen-along-and-discord-rpc.md)** — Shared/Federated/Guest Listen-Along sessions, NTP/RTT/`seekRevision` sync, Client & Server-Side Discord Rich Presence
- **[Lyrics, Metadata & Uploads](docs/lyrics-metadata-and-uploads.md)** — Synced lyrics & editor, inline tag editor, streaming uploads & Beets re-tagging, CarPlay/Android Auto/MPRIS/SMTC
- **[Themes & Customization](docs/themes-and-customization.md)** — 9 themes (8 curated multi-tone palettes + live **Material You** system dynamic theme), dynamic album-art palettes, full-bleed backdrops & window chrome
- **[Troubleshooting & FAQ](docs/troubleshooting-and-faq.md)** — Transcoding vs. raw streaming, cache management, desktop tips & guest session privacy

---

## Showcase

### Modular Now Playing Layouts (Desktop & Landscape)

<p align="center">
  <img src="docs/images/layout-immersive.png" alt="Kikite Immersive Default Player Layout" width="100%" />
  <sub><strong><code>Immersive</code> — Default Ambient Player</strong> · Full-bleed cover-art gradient ambience with crisp rounded artwork, inline audio specs, and distraction-free transport controls.</sub>
</p>

<p align="center">
  <img src="docs/images/layout-console.png" alt="Kikite Console Player Layout with LED Heat Visualizer, 10-Band EQ, Audio Specs, and Queue" width="100%" />
  <sub><strong><code>Console</code> — Studio Workstation</strong> · AudioMotion-inspired heat-gradient LED spectrum analyzer, live 10-band parametric EQ, codec/bitrate/ReplayGain Audio Specs, and docked Queue.</sub>
</p>

<details>
  <summary><strong>More Built-In Desktop Player Layouts (<code>Lumina</code>, <code>Turntable</code>, <code>Horizon</code>, <code>Hi-Res</code> &amp; <code>Wave</code>)</strong></summary>
  <br />
  <p align="center">
    <img src="docs/images/layout-lumina.png" alt="Kikite Lumina Borderless Ambient Lyrics Layout" width="100%" />
    <sub><strong><code>Lumina</code> — Borderless Ambient Lyrics</strong> · Dynamic cover-art ambience with real-time synced lyrics, volume slider, and one-tap <code>_Queue</code> sub-layout switch.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-turntable.png" alt="Kikite Turntable Vinyl Lounge Player Layout with Radial Visualizer" width="100%" />
    <sub><strong><code>Turntable</code> — Vinyl Lounge</strong> · Spinning vinyl artwork centered inside a radial audio visualizer with spotlight lyrics and clock.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-horizon.png" alt="Kikite Horizon Player Layout with Inline Lyrics and Queue" width="100%" />
    <sub><strong><code>Horizon</code> — Rich Split Dashboard</strong> · Balanced multi-panel layout pairing cover art, signal path, spotlight lyrics, and quick actions.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-hires.png" alt="Kikite Hi-Res Audiophile Player Layout" width="100%" />
    <sub><strong><code>Hi-Res</code> — Audiophile Focus</strong> · Codec, bitrate, quality profile &amp; ReplayGain signal path paired with queue and precision transport bar.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-wave.png" alt="Kikite Wave Player Layout with Area Waveform Visualizer" width="100%" />
    <sub><strong><code>Wave</code> — Ambient Waveform</strong> · Expressive artwork paired with a smooth area spectrum visualizer and quick-access <code>_Lyrics</code> &amp; <code>_Queue</code> actions.</sub>
  </p>
</details>

### Mobile & Portrait Layouts

<p align="center">
  <img src="docs/images/mobile-layouts-showcase.png" alt="Kikite Mobile Portrait Layouts: Immersive, Lumina, Pulse, Horizon, Wave, and Turntable" width="100%" />
  <sub><strong>Built-In Mobile Layouts (<code>Immersive</code>, <code>Lumina</code>, <code>Pulse</code>, <code>Horizon</code>, <code>Wave</code> &amp; <code>Turntable</code>)</strong> · Rearrangeable atomic portrait modules with waveform &amp; thick-pill seekbars, spinning vinyl radial visualizers, Up Next previews, inline ratings, and customizable pullout drawers.</sub>
</p>

### Platform & Power Features

<p align="center">
  <img src="docs/images/modular-sessions.png" alt="Federated Listen-Along Sessions & Live Synced Queue" width="100%" />
  <sub><strong>Federated Listen-Along Sessions</strong> — Real-time multi-device &amp; cross-server listen-along sessions with NTP clock offset estimation, adaptive RTT-scheduled playback, synced queues, and Discord Join invites.</sub>
</p>

<p align="center">
  <img src="docs/images/lyrics-editor.png" alt="Synced Lyrics Editor & Enhanced Now Playing" width="100%" />
  <sub><strong>Synced Lyrics Editor</strong> — Built-in Plain, Line-Synced, and Word-Synced lyrics editor with per-track timing offsets, sync-kind badges, and inline two-tap Re-fetch.</sub>
</p>

<details>
  <summary><strong>More Feature Showcases (Mobile &amp; Automotive, Themes &amp; Foldables, Uploads &amp; Server Admin)</strong></summary>
  <br />
  <p align="center">
    <img src="docs/images/mobile-shell.png" alt="Kikite Mobile Experience: Home, Album Detail & Up Next Queue" width="100%" />
    <sub><strong>Mobile Experience (Home, Album Detail &amp; Queue)</strong> — Native iOS &amp; Android experience with offline downloads, Chromecast, Android Auto, Apple CarPlay, and Siri voice playback.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/themes-editorial.png" alt="Kikite Themes: Midnight, Light, Espresso, Sakura & Material You (Dynamic)" width="100%" />
    <sub><strong>9 Multi-Tone &amp; Material You Themes</strong> — 8 curated palettes (Dark, Light, AMOLED, Midnight, Nordic, Espresso, Sakura, Forest) plus live-reloading <strong>Material You</strong> system dynamic theming (<code>~/.config/kikite/colors.json</code>, GTK4/GTK3 CSS, XDG Portal, Android 12+ <code>CorePalette</code>, Windows/macOS accent) and Book &amp; Tabletop foldable layouts.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/tagger-uploads.png" alt="Streaming Folder Uploads & Native Onzoku Beets Tagger" width="100%" />
    <sub><strong>Streaming Uploads, In-App Tag Editor &amp; Server Admin</strong> — Stream folders &amp; archives with live progress, edit track/album/artist tags in-app, and manage Onzoku's Sonic Analyzer, MusicBrainz enrichment, and Visual Beets Tagger.</sub>
  </p>
</details>

---

## Features

### Audio, Caching & Playback
- **Cross-Platform Playback Engines** — `media_kit` on Desktop & Web; `just_audio` + `audio_service` on Android & iOS with background playback, lock-screen controls, and hardened gapless/crossfade transitions.
- **Fast Pre-Caching & Instant Skips** — 500 MiB LRU audio stream cache with next-2-tracks prefetch & live cache upgrade, 500 MiB cover art disk cache with cross-bucket reuse, upcoming lyrics pre-loading, and an L2 SQLite server cache for instant library browsing and zero-stutter skips.
- **AudioMotion-Inspired Real-Time Visualizer** — True low-latency FFT spectrum visualization across **Desktop, Web, Android, and iOS** (`MTAudioProcessingTap` on iOS, `Visualizer` on Android, `AnalyserNode` on Web, and 16-band FFT extraction on Desktop), `dt`-normalized for 60 / 120 / 240 / 480 Hz displays. Features **7 styles** (`bars`, `area`, `led`, `mirrored`, `line`, `radial`, `waveform`), **3 color modes** (`accent`, `spectrum`, `heat`), **12–1024 log-spaced bands**, gravity peak-hold physics, bottom reflection, and per-layout/per-tile customization.
- **Shared, Federated & Temporary Guest Listen-Along Sessions** — Host or join real-time multi-device and cross-server listening sessions from the sidebar or opaque, high-contrast Sessions sheet, with **Temporary Guest Listen-Along Mode** (join any Onzoku Listen-Along directly via `kikite://session/<CODE>?server=<url>` using a session-scoped `guestToken` even without an Onzoku server or federation configured), federated peer-track routing, NTP clock offset estimation, adaptive RTT-scheduled `startAtMs` playback with smooth track-start & explicit `seekRevision` mid-song sync, federated queue thumbnails & lyrics, and Discord Rich Presence `Join Listen-Along` button & Listen-Along thumbnails.
- **Onzoku Server Transcode Profiles & Adaptive Mobile Data Picker** — Automatically discovers and displays your Onzoku server's enabled transcode profiles in Streaming Quality and Mobile Data Quality settings (with seamless fallback to built-in presets on other OpenSubsonic servers), plus an adaptive mobile data streaming quality picker directly in the player UI when on cellular data.
- **Desktop 10-Band Equalizer & Output Routing** — Parametric EQ presets/custom bands and live audio output device switching.
- **Crossfade, ReplayGain & Gapless** — Smooth configurable crossfades, linear dB track/album ReplayGain loudness normalization, and hardened gapless playback.
- **Sleep Timer & Playback Speed** — Quick sleep timer presets (`15m`, `30m`, `60m`, end of track) and `0.5x`–`2.0x` playback speed control.
- **Smart Offline Mode** — Resumable `.part` downloads, configurable storage cap with LRU eviction, Wi-Fi-only gating, auto-download starred tracks, and offline lyrics caching.
- **Built for Scale & High-Refresh Smoothness** — Virtualized large playlists/libraries/queues with fixed extents, sliding-window Android MediaSession sync (safe for 10,000+ track queues), O(1) offline cover lookups, off-isolate JSON parsing, monotonic microsecond lyrics timing, and Android high-refresh display mode selection.
- **Chromecast (Android & iOS)** — Native Google Cast with Cast-safe codec transcoding, local offline HTTP Range relay, bidirectional queue/playback handoff, and persistent mobile casting status bar.
- **Streaming Uploads** — Stream single files, whole folders (preserving relative paths + `cover.jpg`/`.lrc`), and `.zip`/`.tar.*` archives directly from disk with live byte progress, cancel, and Beets album batching.

### Modular Player Layouts, Design & Desktop Polish
- **Modular Player Layout Engine v2 & Visual Editor** — Craft your ideal Now Playing screen in **Settings → Player Layouts** with dedicated **Portrait (`6×12`)** and **Landscape (`12×8`)** aspect buckets, **23 atomic rearrangeable modules** (`artwork` with `vinyl`/`circle`/`edgeFade`/`shadow`, `trackInfo`, `seekbar` with `waveform`/`thick_pill`/`minimal_line` styles, `playbackButtons`, `volumeSlider`, `actionBar`, `actionButton`, `upNextPreview`, `signalPath`, `rating`, `quickChips`, `albumTracklist`, `clock`, `spacer`, `visualizer` with 7 styles including `radial`/`waveform`, `lyrics` with `scrolling`/`spotlight`/`caption` & edge fade, `queue` via unified `SharedQueueList` with drag-to-reorder & 1-tap remove, `equalizer`, `audioSpecs`, `sessions`, `library`, `layoutSwitch`, `transport`), **universal per-tile colors & icons**, per-layout **`headerStyle`** (`standard`/`minimal`/`hidden`) & **`bottomDrawerMode`** with a customizable **pullout drawer**, **overlapping tiles (`allowOverlap`)**, **per-tile z-order (`zIndex`)**, **1×–4× normalized snap grid density** (switching density never shifts existing tiles), **full-bleed tiles (`bleed`)**, per-tile opacity/corner-radius/surface overrides, canvas padding/gap/radius tokens, and an interactive full-screen **Live Preset Preview** modal. Ships with **10 v8 default presets** (`Immersive`, `Lumina`, `Pulse`, `Horizon`, `Wave`, `Hi-Res`, `Prism`, `Aura`, `Console`, `Turntable`) plus bespoke & shared `_Lyrics` / `_Queue` sub-layouts, synced account preset CRUD, and cycle-safe Base64 clipboard sharing.
- **8 Curated Multi-Tone Themes & Synced Per-User Preferences** — `Dark`, `Light`, `AMOLED`, `Midnight`, `Nordic`, `Espresso`, `Sakura`, and `Forest` palettes with 6 accent presets, dynamic cover-art ambience (`Blur`, `Gradient`, `Solid`, `None`), and automatic per-user preference sync on Onzoku while keeping hardware/device settings local.
- **Full Artist Discography & Desktop Polish** — Complete artist **Top Songs**, **Play**, and **Shuffle** across full discographies, flush Fitts'-law custom titlebar buttons, and frameless/native desktop window chrome on Linux (including live Wayland CSD/native titlebar switching & edge resize), macOS, and Windows (Win32 DWM + edge resize).
- **Foldables, 4K/HiDPI & Unconventional Displays** — Native `MediaQuery.displayFeaturesOf` support for **Book mode** (hinge-aligned split panes in Expanded Player & Server Admin), **Tabletop / Flex mode** (top artwork/lyrics + bottom controls), responsive **4K/HiDPI `AppScale`**, ultra-narrow cover screens (`< 340dp`), and ultra-wide monitors (`>= 1920dp`).
- **Command Palette & Keyboard Navigation** — Instant fuzzy search and navigation via `Ctrl+K` / `Cmd+K` and full shortcut reference via `?`.
- **System Integrations** — Desktop Discord Rich Presence (with listen-along party & Join button), **Server-Side Discord Gateway Presence** configuration (updates Discord from any device), Web Media Session API, MPRIS (Linux) & SMTC (Windows) media keys, wake lock toggle, and in-app GitHub Releases updater (with Android **Shizuku + PackageInstaller** self-update support).

### Mobile & Automotive
- **Android Auto & Apple CarPlay** — Glanceable in-car browsing for Now Playing, Quick Picks, Playlists, Offline Downloads, and Library.
- **Siri Voice Playback** — Native `INPlayMediaIntent` support on iOS.
- **Cross-Platform Deep Links & Mobile Polish** — `kikite://` and `onzoku://` custom URL schemes across Android, iOS, macOS, Windows, and Linux (bundled `.desktop` + installer script), swipeable cover-art queue pager, haptics, and dynamic app icons matching your accent color.

### OpenSubsonic, Per-User Integrations & Onzoku Power Features
- **Full OpenSubsonic Support** — Works with any OpenSubsonic/Subsonic server (Onzoku, Navidrome, Gonic, Subsonic) with multi-server switching, Instant Mix / Radio, sonic similarity, server `playQueue` sync, and scrobbling.
- **Per-User Integrations & Self-Service Settings** — Configure per-user **ListenBrainz** scrobbling, per-library **MusicBrainz** metadata enrichment with live progress, **Tagging & Beets** re-tagging for existing tracks, per-user **Lyrics provider rankings**, **Sonic analysis**, and **personal API keys** directly inside Settings.
- **In-App Song, Album & Artist Tag Editor** — Edit track, album, and artist metadata tags directly inside Kikite for Onzoku libraries.
- **Synced Lyrics & Built-In Lyrics Editor** — LRC and TTML karaoke-style line/word-synced lyrics with sync-kind indicator, inline two-tap **Re-fetch**, and a full **Synced Lyrics Editor** supporting Plain, Line-Synced, and Word-Synced authoring plus static timing offsets saved directly to your Onzoku server.
- **Listening Stats & Recap** — Track your listening hours, play counts, top artists/albums/tracks, and daily activity trends.
- **Smart Playlists** — Create, edit, and play dynamic rule-based Onzoku smart playlists directly from Kikite.
- **Built-In Onzoku Server Admin** — Editorial dashboard to manage libraries, scans, users (including renaming admin/self), API keys, **Sonic Analyzer** (with worker count & library stats), **Visual Beets MusicBrainz Tagger**, transcode profiles/cache, lyrics providers, runtime server settings, and server logs right inside Kikite.

---

## Downloads

Pre-built installers and packages are published automatically on [GitHub Releases](https://github.com/Pulsar-DT/kikite/releases):

| Platform | Package Format | Notes |
|---|---|---|
| **macOS** | `.dmg` | Apple Silicon native app bundle |
| **Windows** | `-setup.exe` / `.zip` | Inno Setup installer & portable archive |
| **Linux** | `.AppImage` / `.tar.gz` | x86_64 & ARM64 AppImage & tarball (Wayland & X11 + `.desktop` deep-link installer) |
| **Android** | `.apk` (`--split-per-abi`: `arm64` + `armv7`) | Includes Android Auto, Chromecast, Foldables & Shizuku/PackageInstaller self-updater |
| **iOS** | `.ipa` | Includes Apple CarPlay & Siri support |
| **Web** | Static SPA / Docker | Also **bundled out of the box** in [`ghcr.io/pulsar-dt/onzoku`](https://github.com/Pulsar-DT/onzoku) |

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
git clone https://github.com/Pulsar-DT/kikite.git
cd kikite
flutter pub get

# Regenerate Drift database bindings when modifying persistence tables/queries
dart run build_runner build --delete-conflicting-outputs
```

Run or build for your target platform (pass `--dart-define=KIKITE_VERSION=x.y.z` to embed a release version):

```bash
# Desktop
flutter build linux --release --dart-define=KIKITE_VERSION=0.0.48
flutter build macos --release --dart-define=KIKITE_VERSION=0.0.48
flutter build windows --release --dart-define=KIKITE_VERSION=0.0.48

# Mobile (pass -PkikiteAllowDebugReleaseSigning=true via Gradle for local unsigned Android release builds)
flutter build apk --release --split-per-abi --dart-define=KIKITE_VERSION=0.0.48
flutter build ios --release --no-codesign --dart-define=KIKITE_VERSION=0.0.48

# Web SPA
flutter build web --release --dart-define=KIKITE_VERSION=0.0.48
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
- Changelog: [`CHANGELOG.md`](CHANGELOG.md)

---

## Companion Server

Looking for a fast, self-hosted OpenSubsonic server with federated listen-along sessions, server-side Discord presence, a multi-worker sonic analyzer, real-time watching, smart playlists, EBU R128 ReplayGain, visual Beets tagging, and Kikite Web built in? Check out **[Onzoku](https://github.com/Pulsar-DT/onzoku)**.

## License

Licensed under the terms in [`LICENSE`](LICENSE).
