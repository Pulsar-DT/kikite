# Kikite Documentation

Welcome to the official documentation for **Kikite** (`v0.0.93`), a unified, cross-platform music player for **OpenSubsonic**, **[Onzoku](https://github.com/Pulsar-DT/onzoku)**, and standalone **Local Folders**, built with Flutter.

![Kikite Desktop Home and Quick Picks](./images/desktop-hero.png)

---

## Guides

| Guide | What You'll Learn |
|---|---|
| **[Getting Started](./getting-started.md)** | Supported platforms, native Linux **Wayland + Vulkan + Impeller** runner & packaging (`.deb`, `.rpm`, `.pkg.tar.zst`, `.AppImage`, Flatpak, Nix, Denial OS), standalone **Local Folder(s) Mode**, **Android TV / 10-Foot Mode** with ambient karaoke screensaver & QR pairing, server setup, Guest Listen-Along, frameless window chrome, swipe-down collapsible mini-player, and shortcuts. |
| **[Player Layouts & Visual Editor](./player-layouts-and-editor.md)** | Modular Player Layout Engine v2, all 23 atomic modules, the 10 built-in presets, `_Lyrics` & `_Queue` sub-layouts, Live Preset Preview, 1×–4× normalized grid density, draft/undo/redo, keyboard shortcuts, per-tile colors/icons, pullout drawer styling, and JSON/Base64 clipboard sharing. |
| **[Audio Visualizer & Playback](./audio-visualizer-and-playback.md)** | Volume-invariant 7-style real-time FFT audio visualizers across **every platform** (Android, iOS, macOS, Linux, Windows, Web), 10-band EQ with preamp & custom presets, Audiophile DSP (Mono Downmix, Stereo Balance, Skip Silence, Pitch Shift, Exclusive Mode, A-B Loop), dual-deck overlapping crossfade, fast playback startup & queue switching, 500 MiB caches, offline downloads & scrobble queue. |
| **[Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md)** | Shared Sessions, Federated Listen-Along, Temporary Guest Mode (`guestToken`), QR sharing, NTP/RTT coordinated start, **PLL micro-sync**, **loop sync**, fast **"Listen on this device"** handoff, Client IPC Discord RPC (`Settings → Discord`), Server-Side Discord Presence (**Onzoku Manager (`/onzoku`) → Discord Presence**), and `kikite://session/<CODE>` deep links. |
| **[Lyrics, Metadata & Uploads](./lyrics-metadata-and-uploads.md)** | Multi-format drag-and-drop **Synced Lyrics Editor** (`.lrc`, `.elrc`, `.srt`, `.vtt`, `.ttml`, `.ass`, `.txt`), **LRCLIB publishing**, sidecar `.lrc` editing in Local Folders, **Picard-style MusicBrainz Tagger** (visual candidate picker, per-track diffs, Search/MBID dialog, Browser `[Tagger]` `tport` listener, always-POST `/release/add` & `/recording/create` seeding, 1-click MetaBrainz OAuth2 PKCE), **Onzoku Manager (`/onzoku`)**, Genres/Decades/Folders, Multi-Select, Acoustic Bridge, Smart Playlists, and Automotive/OS media integrations. |
| **[Themes & Customization](./themes-and-customization.md)** | 10 themes (8 curated multi-tone themes + **Material You** & **Material You AMOLED**), **Material Color Utilities (Celebi + Score + HCT)** cover-art extraction, **Auto Light/Dark** system theme pair, `matugen`/GTK/XDG Portal live hot-reload, frameless main/Settings/Manager titlebars, desktop window transparency & opacity slider, Wayland SNI tray, swipe-down collapsible mini-player, foldables, and synced preferences. |
| **[Desktop IPC Protocol (v1)](./ipc.md)** | Cross-platform local HTTP/JSON + SSE (+ Unix socket on Linux/macOS) bridge with discovery file, `/search`, `/cover`, `/lyrics`, and `/control` — plus the official **[kikite-integrations](https://github.com/Pulsar-DT/kikite-integrations)** suite (Waybar, Polybar, Hyprland, KDE Plasma, Denial, SketchyBar, macOS MenuBar, Windows, OBS, `kikite-ctl`, Go SDK). |
| **[Troubleshooting & FAQ](./troubleshooting-and-faq.md)** | Streaming/transcoding quality, clearing local & server caches, native Linux Wayland + Vulkan dependencies & legacy vault migration, Local Folder(s) Mode, MusicBrainz `tport`/OAuth2, Desktop IPC, Discord RPC, privacy, and diagnostics. |

---

## Quick Links

- **GitHub Wiki:** [github.com/Pulsar-DT/kikite/wiki](https://github.com/Pulsar-DT/kikite/wiki)
- **Releases & Downloads:** [github.com/Pulsar-DT/kikite/releases](https://github.com/Pulsar-DT/kikite/releases)
- **Desktop Integrations & Go SDK:** [github.com/Pulsar-DT/kikite-integrations](https://github.com/Pulsar-DT/kikite-integrations)
- **Companion Server (Onzoku):** [github.com/Pulsar-DT/onzoku](https://github.com/Pulsar-DT/onzoku)
- **Privacy Policy:** [PRIVACY.md](../PRIVACY.md)
- **Changelog:** [CHANGELOG.md](../CHANGELOG.md)
