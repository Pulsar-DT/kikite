# Kikite Documentation

Welcome to the official documentation for **Kikite** (`v0.0.93`), a unified, cross-platform music player for **OpenSubsonic**, **[Onzoku](https://github.com/Pulsar-DT/onzoku)**, and standalone **Local Folders**, built with Flutter.

![Kikite Desktop Home and Quick Picks](./images/desktop-hero.png)

---

## Guides

| Guide | What You'll Learn |
|---|---|
| **[Getting Started](./getting-started.md)** | Supported platforms, native Linux **Wayland + Vulkan + Impeller** runner & packaging, standalone **Local Folder(s) Mode**, **LAN mDNS auto-discovery & QR login import**, **Android TV / 10-Foot Mode**, Guest Listen-Along, compact desktop **Mini-Player**, drag-and-drop to Queue/Playlists, auth-expired banner & SWR reconnect revalidation, and shortcuts. |
| **[Player Layouts & Visual Editor](./player-layouts-and-editor.md)** | Modular Player Layout Engine v2, all 23 atomic modules, the 10 built-in presets, `_Lyrics` & `_Queue` sub-layouts, artwork touch gestures (swipe-to-skip, double-tap `±10s`), seekbar hover scrub preview / bookmark ticks / A-B loop brackets, compact desktop Mini-Player, Live Preset Preview, 1×–4× normalized grid density, draft/undo/redo, and clipboard sharing. |
| **[Audio Visualizer & Playback](./audio-visualizer-and-playback.md)** | Volume-invariant 7-style real-time FFT audio visualizers across **every platform**, lifecycle-aware background power mode (60 Hz desktop cap), 10-band EQ & native Android software DSP (`KikiteDspAudioProcessor`), true-peak limiter (`-0.5 dBFS`) & Night Mode DRC, fallback ReplayGain pre-amp (`-4.0 dB`), album-aware smart crossfade, adaptive quality, audiobook auto-bookmarking & smart-rewind, enhanced sleep timer, 5-snapshot queue undo ring buffer, resilient downloads, "Keep Synced Offline", and durable offline mutation queue & Outbox UI. |
| **[Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md)** | Shared Sessions, Federated Listen-Along, Temporary Guest Mode (`guestToken`), QR sharing, NTP/RTT coordinated start, **PLL micro-sync**, **loop sync**, fast **"Listen on this device"** handoff, Client IPC Discord RPC (`Settings → Discord`), Server-Side Discord Presence (**Onzoku Manager (`/onzoku`) → Discord Presence**), and `kikite://session/<CODE>` deep links. |
| **[Lyrics, Metadata & Uploads](./lyrics-metadata-and-uploads.md)** | Multi-format **Synced Lyrics Editor** & **LRCLIB publishing**, **Picard-style MusicBrainz Tagger**, overhauled **Manage Uploads** view (live Beets Tagging Queue & Music Libraries), **Onzoku Manager (`/onzoku`)**, real-time SSE user events (`UserEventsClient`), **Sonic Mix**, **Acoustic Radio**, **Freeze Smart Playlist**, collaborative playlists (`viewer`/`editor`) & conflict-safe patching, ListenBrainz-compatible multi-target scrobbling, unified search (Playlists, Genres & offline fallback), and expanded **CarPlay & Android Auto**. |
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
