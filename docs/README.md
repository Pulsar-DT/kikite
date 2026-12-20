# Kikite Documentation

Welcome to the official documentation for **Kikite** (`v0.0.73`), a unified, cross-platform OpenSubsonic music player built with Flutter and the official companion client for [Onzoku](https://github.com/Pulsar-DT/onzoku).

![Kikite Desktop Home and Quick Picks](./images/desktop-hero.png)

---

## Guides

| Guide | What You'll Learn |
|---|---|
| **[Getting Started](./getting-started.md)** | Supported platforms (Android, iOS, macOS, Windows, Linux, Web), connecting to Onzoku or OpenSubsonic servers, secure credential storage, Guest Listen-Along, desktop window chrome/tray/mini-player, and 4K/HiDPI `AppScale`. |
| **[Player Layouts & Visual Editor](./player-layouts-and-editor.md)** | Modular Player Layout Engine v2, all 23 atomic modules, the 10 built-in presets, `_Lyrics` & `_Queue` sub-layouts, Live Preset Preview, 1×–4× normalized grid density, draft/undo/redo, keyboard shortcuts, per-tile colors/icons, pullout drawer styling, and JSON/Base64 import & export. |
| **[Audio Visualizer & Playback](./audio-visualizer-and-playback.md)** | 7-style real-time FFT audio visualizer (including Hann-windowed Parseval mobile DSP), gapless playback & dual-deck overlapping crossfade, integrity-checked 500 MiB `AudioStreamCache` with next-2-tracks prefetch, 500 MiB `CoverDiskCache`, L2 SQLite `ServerCache`, SQLite offline scrobble queue (`PendingScrobbles`), 10-band EQ (Desktop & Android), ReplayGain, Sleep Timer, Playback Speed, and `SharedQueueList`. |
| **[Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md)** | Shared Sessions, Federated Listen-Along, Temporary Guest Mode (`guestToken`), QR sharing for Sessions & Shares, NTP/RTT/`seekRevision` sync, peer-track routing, Client IPC Discord RPC (`Settings → Discord`), Server-Side Discord Presence (**Onzoku Manager (`/onzoku`) → Discord Presence**), and `kikite://session/<CODE>` deep links. |
| **[Lyrics, Metadata & Uploads](./lyrics-metadata-and-uploads.md)** | **Onzoku Manager (`/onzoku`)** workspace, synced lyrics & editor, inline tag editor, streaming uploads & Beets re-tagging, Genres/Decades/Folders library tabs, Multi-Select bulk actions, **Acoustic Bridge (Sonic Path)**, Smart Playlists with live preview & `.m3u8` import/export, Android home screen widget, and CarPlay / Android Auto / MPRIS / Windows SMTC. |
| **[Themes & Customization](./themes-and-customization.md)** | 10 themes (8 curated multi-tone themes + **Material You** & **Material You AMOLED**), **Auto Light/Dark** system theme pair, 6 accent palettes, dynamic album-art ambience, desktop window transparency & opacity slider, minimize to system tray / mini-player, foldables, and synced per-user preferences. |
| **[Desktop IPC Protocol](./ipc.md)** | Cross-platform local HTTP/JSON + SSE bridge (Linux, macOS, Windows + optional Unix socket) for compositor widgets, status bars, Stream Deck, Raycast, Rainmeter, OBS overlays, and CLI wrappers. |
| **[Troubleshooting & FAQ](./troubleshooting-and-faq.md)** | Common questions, raw streaming vs. server transcoding, **Server admin → Transcoding** cache clearing, clearing local audio/cover/metadata caches, desktop window/audio tips, Android Auto auto-resume, privacy, and guest session cleanup. |

---

## Quick Links

- **GitHub Wiki:** [github.com/Pulsar-DT/kikite/wiki](https://github.com/Pulsar-DT/kikite/wiki)
- **Releases & Downloads:** [github.com/Pulsar-DT/kikite/releases](https://github.com/Pulsar-DT/kikite/releases)
- **Companion Server (Onzoku):** [github.com/Pulsar-DT/onzoku](https://github.com/Pulsar-DT/onzoku)
- **Privacy Policy:** [PRIVACY.md](../PRIVACY.md)
- **Changelog:** [CHANGELOG.md](../CHANGELOG.md)
