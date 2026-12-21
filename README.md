<div align="center">
  <img src="assets/icons/kikite-github-icon.svg" alt="Kikite" width="84" height="84" />
  <h1>Kikite</h1>
  <p><strong>A unified, cross-platform OpenSubsonic music player built with Flutter — for Desktop, Mobile, TV, Foldables, Web, and the Car, and the official companion client for <a href="https://github.com/Pulsar-DT/onzoku">Onzoku</a>.</strong></p>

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
    <a href="#downloads"><strong>Downloads</strong></a> •
    <a href="#showcase">Showcase</a> •
    <a href="#highlights">Highlights</a> •
    <a href="https://github.com/Pulsar-DT/kikite/wiki"><strong>Wiki</strong></a> •
    <a href="docs/README.md">Docs</a> •
    <a href="#building-from-source">Build</a> •
    <a href="https://github.com/Pulsar-DT/onzoku">Onzoku Server</a> •
    <a href="PRIVACY.md">Privacy</a>
  </p>
</div>

<p align="center">
  <img src="docs/images/desktop-hero.png" alt="Kikite Desktop Home & Quick Picks" width="100%" />
</p>

---

## Downloads

Pre-built installers and packages are published automatically on **[GitHub Releases](https://github.com/Pulsar-DT/kikite/releases)**:

| Platform | Direct Download (Latest Release) | Notes |
|---|---|---|
| **Windows** | [`.exe` Installer](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-windows-x64-setup.exe) · [`.zip` Portable](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-windows-x64.zip) | x64 Inno Setup installer & portable archive |
| **macOS** | [`.dmg`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-macos.dmg) · [`.zip`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-macos.zip) | Apple Silicon native app bundle |
| **Linux** | [`x64 .deb`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.deb) · [`x64 .rpm`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.rpm) · [`x64 .pkg.tar.zst`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.pkg.tar.zst) · [`x64 .AppImage`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.AppImage) · [`x64 .tar.gz`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.tar.gz)<br>[`ARM64 .deb`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.deb) · [`ARM64 .rpm`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.rpm) · [`ARM64 .pkg.tar.zst`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.pkg.tar.zst) · [`ARM64 .AppImage`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.AppImage) · [`ARM64 .tar.gz`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.tar.gz) | Native Wayland + Vulkan + Impeller (zero GTK/OpenGL/X11); Debian/Ubuntu, Fedora/openSUSE, Arch, Denial OS, Flatpak & Nix Flake |
| **Android** | [`arm64 .apk`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-android-arm64.apk) · [`armv7 .apk`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-android-armv7.apk) | Android Auto (with auto-resume), **Android TV / Google TV / Fire TV** (Leanback 10-foot UI), Home Screen Widget, 10-band EQ, Chromecast & Foldables |
| **iOS** | [`.ipa` (Unsigned)](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-ios-unsigned.ipa) | Apple CarPlay & Siri voice playback |
| **Web** | [`.tar.gz` Static SPA](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-web.tar.gz) · [`ghcr.io/pulsar-dt/kikite`](https://github.com/Pulsar-DT/kikite/pkgs/container/kikite) | Also **bundled out of the box** in [`ghcr.io/pulsar-dt/onzoku`](https://github.com/Pulsar-DT/onzoku) |

Works with **any OpenSubsonic / Subsonic server** ([Onzoku](https://github.com/Pulsar-DT/onzoku), Navidrome, Gonic, Subsonic) — or join a friend's Onzoku Listen-Along directly with **zero server setup** using [Temporary Guest Mode](docs/listen-along-and-discord-rpc.md).

---

## Showcase

### Modular Now Playing Layouts (Desktop & Mobile)

<p align="center">
  <img src="docs/images/layout-immersive.png" alt="Kikite Immersive Default Player Layout" width="100%" />
  <sub><strong><code>Immersive</code> — Default Ambient Player</strong> · Full-bleed cover-art gradient ambience, rounded artwork, inline audio specs, and distraction-free transport controls.</sub>
</p>

<p align="center">
  <img src="docs/images/mobile-layouts-showcase.png" alt="Kikite Mobile Portrait Layouts: Immersive, Lumina, Pulse, Horizon, Wave, and Turntable" width="100%" />
  <sub><strong>Built-In Mobile Layouts (<code>Immersive</code>, <code>Lumina</code>, <code>Pulse</code>, <code>Horizon</code>, <code>Wave</code> &amp; <code>Turntable</code>)</strong> · 23 rearrangeable atomic modules, 10 v8 presets, Live Preset Preview, and customizable pullout drawers.</sub>
</p>

<details>
  <summary><strong>More Desktop Player Layouts (<code>Console</code>, <code>Lumina</code>, <code>Turntable</code>, <code>Horizon</code>, <code>Hi-Res</code> &amp; <code>Wave</code>)</strong></summary>
  <br />
  <p align="center">
    <img src="docs/images/layout-console.png" alt="Kikite Console Player Layout" width="100%" />
    <sub><strong><code>Console</code></strong> · Heat-gradient LED spectrum analyzer, live 10-band EQ, Audio Specs, and docked Queue.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-lumina.png" alt="Kikite Lumina Borderless Ambient Lyrics Layout" width="100%" />
    <sub><strong><code>Lumina</code></strong> · Dynamic cover-art ambience with real-time synced lyrics and one-tap <code>_Queue</code> switch.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-turntable.png" alt="Kikite Turntable Vinyl Lounge Player Layout" width="100%" />
    <sub><strong><code>Turntable</code></strong> · Spinning vinyl artwork inside a radial audio visualizer with spotlight lyrics and clock.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-horizon.png" alt="Kikite Horizon Player Layout" width="100%" />
    <sub><strong><code>Horizon</code></strong> · Multi-panel dashboard pairing cover art, signal path, spotlight lyrics, and quick actions.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-hires.png" alt="Kikite Hi-Res Audiophile Player Layout" width="100%" />
    <sub><strong><code>Hi-Res</code></strong> · Codec, bitrate, quality profile &amp; ReplayGain signal path paired with queue and precision transport.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/layout-wave.png" alt="Kikite Wave Player Layout" width="100%" />
    <sub><strong><code>Wave</code></strong> · Expressive artwork paired with a smooth area spectrum visualizer and <code>_Lyrics</code> / <code>_Queue</code> actions.</sub>
  </p>
</details>

### Themes & Material You

<p align="center">
  <img src="docs/images/themes-editorial.png" alt="Kikite Themes: Midnight, Light, Espresso, Sakura & Material You (Dynamic)" width="100%" />
  <sub><strong>10 Themes (8 Curated Palettes + Material You &amp; Material You AMOLED)</strong> · Auto Light/Dark system theme pair, desktop window transparency, <code>matugen</code> (<code>~/.config/kikite/colors.json</code> &amp; GTK4/GTK3 CSS), XDG Portal, Android 12+ <code>CorePalette</code>, and live hot-reload.</sub>
</p>

<details>
  <summary><strong>More App Screens (Listen-Along Sessions, Synced Lyrics Editor, Mobile Browse &amp; Beets Tagger)</strong></summary>
  <br />
  <p align="center">
    <img src="docs/images/modular-sessions.png" alt="Federated Listen-Along Sessions & Live Synced Queue" width="100%" />
    <sub><strong>Federated &amp; Guest Listen-Along Sessions</strong> · Cross-server &amp; temporary guest sessions with NTP/RTT sync, synced queues, and Discord Join invites.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/lyrics-editor.png" alt="Synced Lyrics Editor" width="100%" />
    <sub><strong>Synced Lyrics Editor</strong> · Plain, Line-Synced, and Word-Synced authoring with per-track timing offsets and two-tap Re-fetch.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/mobile-shell.png" alt="Kikite Mobile Experience: Home, Album Detail & Up Next Queue" width="100%" />
    <sub><strong>Mobile Experience</strong> · Native iOS &amp; Android with offline downloads, Chromecast, Android Auto, Apple CarPlay, and Siri.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/tagger-uploads.png" alt="Streaming Folder Uploads & Native Onzoku Beets Tagger" width="100%" />
    <sub><strong>Streaming Uploads, In-App Tag Editor &amp; Onzoku Admin</strong> · Folder/archive uploads, direct tag editing, Sonic Analyzer, and Visual Beets Tagger.</sub>
  </p>
</details>

---

## Highlights

- **Modular Player Layout Engine v2** — 23 atomic rearrangeable modules, 10 presets, Portrait/Landscape buckets, overlapping/bleed tiles, draft/undo/redo, keyboard shortcuts, Live Preset Preview, and Base64 sharing. ([Guide →](docs/player-layouts-and-editor.md))
- **Instant Skips, Dual-Deck Crossfade & 7-Style FFT Visualizer** — 500 MiB integrity-checked audio & cover caches with next-2-tracks + lyrics prefetch, SQLite offline scrobble queue, 10-band EQ (Desktop & Android), ReplayGain, dual-deck overlapping crossfade, and 7-style FFT visualizer (`bars`, `area`, `led`, `mirrored`, `line`, `radial`, `waveform`). ([Guide →](docs/audio-visualizer-and-playback.md))
- **Listen-Along, QR Sharing & Discord RPC** — Multi-device, federated cross-server, and zero-setup **Temporary Guest** sessions (`guestToken`) with QR sharing, smooth `seekRevision` sync, plus client & server-side Discord RPC. ([Guide →](docs/listen-along-and-discord-rpc.md))
- **10 Themes + Auto Light/Dark + Transparency** — 8 curated palettes plus **Material You** & **Material You AMOLED** with Auto Light/Dark theme pairing, `matugen`/GTK/OS live hot-reload, and desktop window transparency. ([Guide →](docs/themes-and-customization.md))
- **Onzoku Manager, Library Browsing & Smart Playlists** — Unified `/onzoku` workspace for uploads, Beets tagging, 96-dim Sonic analysis & **Acoustic Bridge**, synced lyrics editor, Genres/Decades/Folders tabs, Multi-Select bulk actions, Smart Playlist preview, and `.m3u8` import/export. ([Guide →](docs/lyrics-metadata-and-uploads.md))
- **Android TV / Google TV / Fire TV & Toggleable 10-Foot TV Mode** — Auto-detected Leanback D-pad interface (or manually toggled via **Settings → Appearance → TV / 10-Foot Mode** on any platform), horizontal shelves, zero-typing QR/code pairing with Onzoku, OLED burn-in pixel shift screensaver, and Always-Ready Listen-Along target handoff. ([Guide →](docs/getting-started.md#android-tv--google-tv--fire-tv-10-foot-tv-mode))
- **Desktop, Mobile, Foldable & Automotive Polish** — System tray & always-on-top mini-player, Windows SMTC artwork/timeline/seek, Android home screen widget, Wayland/X11/macOS/Win32 titlebars, `Ctrl+K` Command Palette, Foldables, Chromecast, Android Auto, CarPlay, and Siri. ([Guide →](docs/getting-started.md))

---

## Documentation & Wiki

Full guides live on the **[Kikite GitHub Wiki](https://github.com/Pulsar-DT/kikite/wiki)** and in-repo under [`docs/`](docs/README.md):

| Guide | Topics |
|---|---|
| **[Getting Started](docs/getting-started.md)** | Platforms, Android TV / 10-foot TV Mode & QR pairing, server setup, Guest Listen-Along, titlebars, shortcuts |
| **[Player Layouts & Editor](docs/player-layouts-and-editor.md)** | 23 atomic modules, 10 v8 presets, `_Lyrics`/`_Queue` sub-layouts, grid density & sharing |
| **[Audio Visualizer & Playback](docs/audio-visualizer-and-playback.md)** | 7-style FFT visualizer, 500 MiB caches, offline scrobble queue, 10-band EQ (Desktop/Android), dual-deck crossfade |
| **[Listen-Along & Discord RPC](docs/listen-along-and-discord-rpc.md)** | Shared/Federated/Guest sessions, QR invites, `seekRevision` sync, Client & Onzoku Manager Discord RPC |
| **[Lyrics, Metadata & Uploads](docs/lyrics-metadata-and-uploads.md)** | Onzoku Manager (`/onzoku`), Genres/Decades/Folders, Multi-Select, Acoustic Bridge, Smart Playlists & `.m3u8` |
| **[Themes & Customization](docs/themes-and-customization.md)** | 10 themes (`Material You AMOLED`), Auto Light/Dark pair, `matugen` template, window transparency & tray |
| **[Troubleshooting & FAQ](docs/troubleshooting-and-faq.md)** | Streaming/transcoding, clearing caches, desktop tips, diagnostics & privacy |

---

## Building from Source

Requires **Flutter 3.50+** (Dart SDK `^3.14.0`).

```bash
git clone https://github.com/Pulsar-DT/kikite.git
cd kikite
flutter pub get
flutter build linux --release --dart-define=KIKITE_VERSION=0.0.73
```

<details>
  <summary><strong>Other build targets, Drift codegen, Docker Web &amp; tests</strong></summary>

```bash
# Regenerate Drift bindings after schema changes
dart run build_runner build --delete-conflicting-outputs

# Desktop / Mobile / Web builds
flutter build macos --release --dart-define=KIKITE_VERSION=0.0.73
flutter build windows --release --dart-define=KIKITE_VERSION=0.0.73
flutter build apk --release --split-per-abi --dart-define=KIKITE_VERSION=0.0.73
flutter build ios --release --no-codesign --dart-define=KIKITE_VERSION=0.0.73
flutter build web --release --dart-define=KIKITE_VERSION=0.0.73

# Standalone Web Docker container
cp web/settings.example.js web/settings.js
docker build -f web/Dockerfile -t kikite-web .
docker run -p 8080:80 kikite-web

# Verify
flutter analyze && flutter test
```

</details>

- Companion server: **[Onzoku](https://github.com/Pulsar-DT/onzoku)** · Contributor guide: [`AGENTS.md`](AGENTS.md) · Privacy: [`PRIVACY.md`](PRIVACY.md) · Changelog: [`CHANGELOG.md`](CHANGELOG.md) · License: [`LICENSE`](LICENSE)
