<p align="center">
  <strong>English</strong> | <a href="README.zh-CN.md">简体中文</a>
</p>

<div align="center">
  <img src="assets/icons/kikite-github-icon.svg" alt="Kikite" width="84" height="84" />
  <h1>Kikite</h1>
  <p><strong>A unified, cross-platform music player for OpenSubsonic, <a href="https://github.com/Pulsar-DT/onzoku">Onzoku</a>, and standalone Local Folders — built with Flutter for Desktop, Mobile, TV, Foldables, Web, and the Car.</strong></p>

  <p>
    <a href="https://github.com/Pulsar-DT/onzoku"><img src="https://img.shields.io/badge/Companion%20Server-Onzoku-0f766e?style=flat-square&logo=go&logoColor=white" alt="Companion Server: Onzoku" /></a>
    <a href="https://github.com/Pulsar-DT/kikite/releases"><img src="https://img.shields.io/github/v/release/Pulsar-DT/kikite?include_prereleases&style=flat-square&color=0f766e" alt="Release" /></a>
    <a href="https://github.com/Pulsar-DT/kikite/actions/workflows/release.yml"><img src="https://img.shields.io/github/actions/workflow/status/Pulsar-DT/kikite/release.yml?style=flat-square&label=CI" alt="CI" /></a>
    <img src="https://img.shields.io/badge/Flutter-3.50%2B-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux%20%7C%20Windows%20%7C%20Web-0f766e?style=flat-square" alt="Platforms" />
    <img src="https://img.shields.io/badge/OpenSubsonic-1.16.1-0f766e?style=flat-square" alt="OpenSubsonic" />
    <a href="LICENSE"><img src="https://img.shields.io/github/license/Pulsar-DT/kikite?style=flat-square&color=334155" alt="License" /></a>
  </p>

  <p>
    <a href="#downloads"><strong>Downloads</strong></a> •
    <a href="#showcase">Showcase</a> •
    <a href="#highlights">Highlights</a> •
    <a href="https://github.com/Pulsar-DT/kikite/wiki"><strong>Wiki</strong></a> •
    <a href="docs/README.md">Docs</a> •
    <a href="https://github.com/Pulsar-DT/kikite-integrations">Integrations</a> •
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
| **Windows** | [`.exe` Installer](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-windows-x64-setup.exe) · [`.zip` Portable](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-windows-x64.zip) | x64 Inno Setup installer & portable archive; SMTC, IPC v1, 10-band EQ/DSP |
| **macOS** | [`.dmg`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-macos.dmg) · [`.zip`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-macos.zip) | Apple Silicon native app bundle; IPC v1, 10-band EQ/DSP |
| **Linux** | [`x64 .deb`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.deb) · [`x64 .rpm`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.rpm) · [`x64 .pkg.tar.zst`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.pkg.tar.zst) · [`x64 .AppImage`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.AppImage) · [`x64 .tar.gz`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.tar.gz)<br>[`ARM64 .deb`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.deb) · [`ARM64 .rpm`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.rpm) · [`ARM64 .pkg.tar.zst`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.pkg.tar.zst) · [`ARM64 .AppImage`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.AppImage) · [`ARM64 .tar.gz`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.tar.gz) | **Native Wayland + Vulkan + Impeller** (zero GTK, zero OpenGL, zero X11); Debian/Ubuntu, Fedora/openSUSE, Arch, [Flatpak](linux/packaging/flatpak/README.md), [Nix Flake](flake.nix), and [Denial OS](linux/packaging/denial/README.md) |
| **Android** | [`arm64 .apk`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-android-arm64.apk) · [`armv7 .apk`](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-android-armv7.apk) | Android Auto (Up Next, Genres, Radio, Podcasts & auto-resume), **Android TV / Google TV / Fire TV** (Leanback 10-foot UI), Home Screen Widget, native software 10-band EQ/DSP & Night Mode DRC, Chromecast & Foldables |
| **iOS** | [`.ipa` (Unsigned)](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-ios-unsigned.ipa) | Apple CarPlay (Up Next, Genres, Radio & Podcasts) & Siri voice playback |
| **Web** | [`.tar.gz` Static SPA](https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-web.tar.gz) · [`ghcr.io/pulsar-dt/kikite`](https://github.com/Pulsar-DT/kikite/pkgs/container/kikite) | Web Audio API 10-band EQ/DSP & volume-invariant visualizer; **bundled out of the box** in [`ghcr.io/pulsar-dt/onzoku`](https://github.com/Pulsar-DT/onzoku) |

Works with **any OpenSubsonic / Subsonic server** ([Onzoku](https://github.com/Pulsar-DT/onzoku), Navidrome, Gonic, Subsonic), completely offline with **[Local Folder(s) Mode](docs/getting-started.md#local-folders-mode-offline--no-server-required)**, or join a friend's Onzoku Listen-Along directly with **zero server setup** using [Temporary Guest Mode](docs/listen-along-and-discord-rpc.md).

---

## Showcase

### Modular Now Playing Layouts (Desktop & Mobile)

<p align="center">
  <img src="docs/images/layout-immersive.png" alt="Kikite Immersive Default Player Layout" width="100%" />
  <sub><strong><code>Immersive</code> — Default Ambient Player</strong> · Full-bleed Material Color Utilities (Celebi/Score/HCT) cover-art ambience, rounded artwork, inline audio specs, and distraction-free transport controls.</sub>
</p>

<p align="center">
  <img src="docs/images/mobile-layouts-showcase.png" alt="Kikite Mobile Portrait Layouts: Immersive, Lumina, Pulse, Horizon, Wave, and Turntable" width="100%" />
  <sub><strong>Built-In Mobile Layouts (<code>Immersive</code>, <code>Lumina</code>, <code>Pulse</code>, <code>Horizon</code>, <code>Wave</code> &amp; <code>Turntable</code>)</strong> · 23 rearrangeable atomic modules, 10 presets, Live Preset Preview, and customizable pullout drawers.</sub>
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

### Themes, Local Folders, 10-Foot TV Mode & Audio DSP

<p align="center">
  <img src="docs/images/themes-editorial.png" alt="Kikite Themes: Midnight, Light, Espresso, Sakura & Material You (Dynamic)" width="100%" />
  <sub><strong>10 Themes (8 Curated Palettes + Material You &amp; Material You AMOLED)</strong> · Auto Light/Dark pair, Material Color Utilities (Celebi/Score/HCT) cover-art extraction, desktop window transparency &amp; opacity slider, <code>matugen</code>/GTK/XDG Portal live hot-reload.</sub>
</p>

<p align="center">
  <img src="docs/images/tv-mode.png" alt="Kikite 10-Foot Android TV Leanback Mode" width="100%" />
  <sub><strong>10-Foot Android TV / Leanback Mode</strong> · Auto-detected on Android TV / Google TV / Fire TV (or toggleable on any device) with D-pad shelves, ambient karaoke screensaver, OLED pixel shift, and zero-typing QR pairing.</sub>
</p>

<p align="center">
  <img src="docs/images/local-folders.png" alt="Kikite Local Folder(s) Mode" width="100%" />
  <sub><strong>Local Folder(s) Mode (No Server Required)</strong> · Pure-Dart incremental tag scanner for 20+ formats, embedded &amp; folder artwork, ReplayGain, M3U/M3U8 playlists, and sidecar <code>.lrc</code> editing completely offline.</sub>
</p>

<p align="center">
  <img src="docs/images/eq-dsp.png" alt="Kikite 10-Band EQ, Audiophile DSP and Dual-Deck Crossfade" width="100%" />
  <sub><strong>10-Band EQ, Audiophile DSP &amp; Dual-Deck Crossfade</strong> · Preamp, custom presets, Mono Downmix, Stereo Balance, Skip Silence, Pitch Shift, Exclusive Mode, A-B Loop, soft-knee true-peak limiter, Night Mode DRC, and album-aware dual-deck crossfade.</sub>
</p>

<p align="center">
  <img src="docs/images/desktop-mini-player.png" alt="Kikite Compact Desktop Mini-Player (Portrait PiP & Ultra-Compact Strip)" width="100%" />
  <sub><strong>Compact Desktop Mini-Player</strong> · Dedicated ~340×480 portrait PiP window &amp; 320×180 horizontal strip with always-on-top pin, blurred cover ambience, scrubbable seekbar, and toggleable Up Next queue drawer.</sub>
</p>

<details>
  <summary><strong>More App Screens (Listen-Along Sessions, Synced Lyrics Editor, Mobile Browse &amp; Picard-Style MusicBrainz Tagger)</strong></summary>
  <br />
  <p align="center">
    <img src="docs/images/modular-sessions.png" alt="Federated Listen-Along Sessions & Live Synced Queue" width="100%" />
    <sub><strong>Federated &amp; Guest Listen-Along Sessions</strong> · Cross-server &amp; temporary guest sessions with NTP/RTT coordinated start, PLL micro-sync, loop sync, fast "Listen on this device", and Discord Join invites.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/lyrics-editor.png" alt="Synced Lyrics Editor" width="100%" />
    <sub><strong>Synced Lyrics Editor</strong> · Drag-and-drop multi-format import/export (<code>.lrc</code>, <code>.elrc</code>, <code>.srt</code>, <code>.vtt</code>, <code>.ttml</code>, <code>.ass</code>, <code>.txt</code>), direct LRCLIB publishing, and session-safe editing for Onzoku &amp; Local Folders.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/mobile-shell.png" alt="Kikite Mobile Experience: Home, Album Detail & Up Next Queue" width="100%" />
    <sub><strong>Mobile Experience</strong> · Native iOS &amp; Android with offline downloads, Chromecast, Android Auto, Apple CarPlay, Siri, and swipe-down collapsible mini-player.</sub>
  </p>
  <br />
  <p align="center">
    <img src="docs/images/tagger-uploads.png" alt="Streaming Folder Uploads & Picard-Style MusicBrainz Tagger" width="100%" />
    <sub><strong>Picard-Style MusicBrainz Tagger &amp; Onzoku Manager</strong> · Visual candidate picker, per-track diffs, Search/MBID dialog, Browser <code>[Tagger]</code> <code>tport</code> listener, always-POST Release &amp; Recording seeding, and 1-click MetaBrainz OAuth2 login.</sub>
  </p>
</details>

---

## Highlights

- **Native Linux Wayland + Vulkan + Impeller & Full Packaging Suite** — Custom standalone Linux runner with **zero GTK, zero GLib, zero OpenGL, and zero X11**, frame-paced Vulkan resizing, Wayland SNI tray, XDG Portals, and packages for `.deb`, `.rpm`, `.pkg.tar.zst` (Arch), `.AppImage`, `.tar.gz`, Flatpak, Nix Flake, and Denial OS. ([Guide →](docs/getting-started.md#linux-native-wayland--vulkan--impeller--packaging))
- **Standalone Local Folder(s) Mode** — Use Kikite completely offline with zero server setup: pure-Dart incremental tag scanner (20+ formats), ReplayGain, folder & embedded cover art, M3U/M3U8 import/export, and sidecar `.lrc` / `.lyricsfile.yaml` editing. ([Guide →](docs/getting-started.md#local-folders-mode-offline--no-server-required))
- **Cross-Platform Desktop IPC v1 & Integrations Ecosystem** — Uniform local HTTP/JSON + SSE (+ Unix socket on Linux/macOS) bridge with discovery file, `/search`, `/cover`, `/lyrics`, and playback controls. Ready-made plugins live in **[`kikite-integrations`](https://github.com/Pulsar-DT/kikite-integrations)** for **Waybar, Polybar, Hyprland, KDE Plasma, Denial, SketchyBar, macOS MenuBar, Windows, OBS, `kikite-ctl`, and the Go SDK**. ([Protocol →](docs/ipc.md))
- **10-Band EQ, Audiophile DSP, Smart Crossfade & Volume-Invariant Visualizers** — 10-band EQ with preamp & custom presets (Desktop `libmpv`, native Android software `KikiteDspAudioProcessor`, Web), soft-knee true-peak limiter (`-0.5 dBFS`) & Night Mode DRC, Mono Downmix, Stereo Balance, Skip Silence, Pitch Shift, Exclusive Mode, A-B Loop, fallback ReplayGain pre-amp for untagged tracks (`-4.0 dB` default), **album-aware smart crossfade** (gapless within albums, equal-power dual-deck crossfade across albums/playlists/shuffle), throughput-aware **adaptive quality** auto-downgrade/recovery, **audiobook/long-form auto-bookmarking & smart-rewind**, enhanced sleep timer (`+5m`/`+15m`, **End of Album**), queue replacement **5-snapshot undo ring buffer**, lifecycle-aware **background power mode** (60 Hz desktop visualizer cap), and **volume-invariant 7-style FFT visualizers on every platform**. ([Guide →](docs/audio-visualizer-and-playback.md))
- **Desktop Mini-Player, Drag-and-Drop, Touch Gestures & Offline Resilience** — Dedicated compact desktop mini-player (~340×480 & ultra-compact 300×180 strip) with always-on-top pin and Up Next drawer; desktop drag-and-drop to docked Queue & sidebar playlists; artwork swipe-to-skip & double-tap `±10s` gestures; seekbar hover scrub preview, bookmark ticks & A-B loop brackets; unified search across Playlists & Genres with offline fallback; resilient downloads (exponential backoff auto-retry, Retry All Failed, 1×–6× concurrency, Verify & Repair) & per-collection **"Keep Synced Offline"** two-way pruning with shared-track reference counting; durable **offline mutation queue** with coalescing & Outbox UI; **LAN mDNS** auto-discovery & QR login import; actionable auth-expired banner & automatic SWR reconnect revalidation. ([Getting Started →](docs/getting-started.md) · [Layouts →](docs/player-layouts-and-editor.md))
- **Precision Listen-Along Sync & Discord RPC** — Shared, Federated, and zero-setup Temporary Guest sessions with NTP/RTT coordinated start, **PLL micro-sync**, **loop sync**, fast **"Listen on this device"** handoff, QR sharing, and client & server-side Discord RPC. ([Guide →](docs/listen-along-and-discord-rpc.md))
- **Picard-Style MusicBrainz Tagger, Overhauled Uploads & Multi-Format Lyrics Editor** — Visual candidate picker with per-track diffs, Search/MBID lookup, Browser `[Tagger]` `tport` loopback listener, always-POST Release (`/release/add`) & Standalone Recording (`/recording/create`) seeding, 1-click MetaBrainz OAuth2 (PKCE), and an overhauled **Manage Uploads** view with live Beets Tagging Queue status & Music Libraries (Scan / Force Rescan / Browse); plus a session-safe Lyrics Editor with drag-and-drop multi-format import/export and **LRCLIB publishing**. ([Guide →](docs/lyrics-metadata-and-uploads.md))
- **Modular Player Layout Engine v2 & 10 Themes** — 23 atomic rearrangeable modules, 10 presets, Portrait/Landscape buckets, draft/undo/redo, layout clipboard sharing, **Material You AMOLED**, **Material Color Utilities (Celebi/Score/HCT)** cover-art palettes, desktop window transparency & opacity slider, frameless Settings/Manager titlebars, and swipe-down collapsible mini-player. ([Layouts →](docs/player-layouts-and-editor.md) · [Themes →](docs/themes-and-customization.md))
- **Onzoku Client Integration, Android TV 10-Foot Mode & Automotive** — `Authorization: Bearer` auth, real-time SSE user events (`UserEventsClient`), **Sonic Mix**, **Acoustic Radio**, **Freeze Smart Playlist**, collaborative playlist roles (`viewer`/`editor`) & conflict-safe patching, ListenBrainz-compatible multi-target scrobbling, Leanback 10-foot Android TV mode with QR pairing, Foldables, Chromecast, and expanded **CarPlay & Android Auto** (live Up Next queue, Genres, Internet Radio, and Podcasts). ([Guide →](docs/getting-started.md#android-tv--google-tv--fire-tv--10-foot-tv-mode))

---

## Documentation & Wiki

Full guides live on the **[Kikite GitHub Wiki](https://github.com/Pulsar-DT/kikite/wiki)** and in-repo under [`docs/`](docs/README.md):

| Guide | Topics |
|---|---|
| **[Getting Started](docs/getting-started.md)** | Platforms, Linux Wayland+Vulkan packaging, Local Folder(s) Mode, Android TV 10-foot Mode & QR pairing, Guest Listen-Along, shortcuts |
| **[Player Layouts & Editor](docs/player-layouts-and-editor.md)** | 23 atomic modules, 10 presets, `_Lyrics`/`_Queue` sub-layouts, grid density, undo/redo & clipboard sharing |
| **[Audio Visualizer & Playback](docs/audio-visualizer-and-playback.md)** | Volume-invariant 7-style FFT visualizers (all platforms), 10-band EQ & DSP, dual-deck crossfade, fast startup & caches |
| **[Listen-Along & Discord RPC](docs/listen-along-and-discord-rpc.md)** | Shared/Federated/Guest sessions, coordinated start, PLL micro-sync, loop sync, fast "Listen on this device", QR & Discord RPC |
| **[Lyrics, Metadata & Uploads](docs/lyrics-metadata-and-uploads.md)** | Multi-format Lyrics Editor & LRCLIB publishing, Picard-style MusicBrainz Tagger (`tport`, seeding, OAuth2), Onzoku Manager, Genres/Decades/Folders |
| **[Themes & Customization](docs/themes-and-customization.md)** | 10 themes (`Material You AMOLED`), Celebi/Score/HCT cover palettes, Auto Light/Dark, `matugen`, window transparency & frameless chrome |
| **[Desktop IPC Protocol (v1)](docs/ipc.md)** | Cross-platform HTTP/JSON + SSE (+ Unix socket) IPC, `/search`, `/cover`, `/lyrics`, `/control`, discovery file & [`kikite-integrations`](https://github.com/Pulsar-DT/kikite-integrations) |
| **[Troubleshooting & FAQ](docs/troubleshooting-and-faq.md)** | Streaming/transcoding, clearing caches, Linux Wayland/Vulkan deps, Local Folders, MusicBrainz `tport`, IPC & diagnostics |

---

## Building from Source

Requires **Flutter 3.50+** (Dart SDK `^3.14.0`).

```bash
git clone https://github.com/Pulsar-DT/kikite.git
cd kikite
flutter pub get

# Native Linux Wayland + Vulkan + Impeller bundle (zero GTK, zero OpenGL)
KIKITE_VERSION=0.0.93 ./linux/wayland_vulkan/build.sh
```

<details>
  <summary><strong>Other build targets, Drift codegen, Docker Web &amp; tests</strong></summary>

```bash
# Regenerate Drift bindings after schema changes
dart run build_runner build --delete-conflicting-outputs

# Desktop / Mobile / Web builds
flutter build macos --release --dart-define=KIKITE_VERSION=0.0.93
flutter build windows --release --dart-define=KIKITE_VERSION=0.0.93
flutter build apk --release --split-per-abi --dart-define=KIKITE_VERSION=0.0.93
flutter build ios --release --no-codesign --dart-define=KIKITE_VERSION=0.0.93
flutter build web --release --dart-define=KIKITE_VERSION=0.0.93

# Standalone Web Docker container
cp web/settings.example.js web/settings.js
docker build -f web/Dockerfile -t kikite-web .
docker run -p 8080:80 kikite-web

# Verify
flutter analyze && flutter test
```

</details>

- Companion server: **[Onzoku](https://github.com/Pulsar-DT/onzoku)** · Desktop integrations: **[kikite-integrations](https://github.com/Pulsar-DT/kikite-integrations)** · Contributor guide: [`AGENTS.md`](AGENTS.md) · Privacy: [`PRIVACY.md`](PRIVACY.md) · Changelog: [`CHANGELOG.md`](CHANGELOG.md) · License: [`LICENSE`](LICENSE)
