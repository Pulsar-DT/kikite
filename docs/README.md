# Kikite Documentation

Welcome to the official documentation for **Kikite** (`v0.0.48`), a unified, cross-platform OpenSubsonic music player built with Flutter and the official companion client for [Onzoku](https://github.com/Pulsar-DT/onzoku).

![Kikite Desktop Home and Quick Picks](./images/desktop-hero.png)

---

## Guides

| Guide | What You'll Learn |
|---|---|
| **[Getting Started](./getting-started.md)** | Supported platforms (Android, iOS, macOS, Windows, Linux, Web), connecting to Onzoku or OpenSubsonic servers, joining a Listen-Along as a Temporary Guest without a server, desktop window bar, and 4K/HiDPI `AppScale`. |
| **[Player Layouts & Visual Editor](./player-layouts-and-editor.md)** | Modular Player Layout Engine v2, all 23 atomic modules, the 10 built-in v8 default presets, `_Lyrics` & `_Queue` sub-layouts, Live Preset Preview, 1×–4× normalized grid density, per-tile colors/icons, pullout drawer styling, `headerStyle`/`bottomDrawerMode`, and JSON/Base64 import & export. |
| **[Audio Visualizer & Playback](./audio-visualizer-and-playback.md)** | 7-style real-time FFT audio visualizer, gapless playback & crossfade, 500 MiB `AudioStreamCache` with next-2-tracks prefetch, 500 MiB `CoverDiskCache`, L2 SQLite `ServerCache`, adaptive Wi-Fi & Mobile Data quality picker, 10-band EQ, ReplayGain, Sleep Timer, Playback Speed, and the unified `SharedQueueList`. |
| **[Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md)** | Shared Sessions, Federated Listen-Along, Temporary Guest Mode (`guestToken`), NTP/RTT clock sync with smooth track-start & explicit `seekRevision` mid-song sync, peer-track routing, opaque high-contrast Sessions UI, Client & Server-Side Discord Rich Presence with Join invites, and `kikite://session/<CODE>` deep links. |
| **[Lyrics, Metadata & Uploads](./lyrics-metadata-and-uploads.md)** | Plain, line-synced, and word-synced lyrics, upcoming track lyrics pre-loading, built-in Synced Lyrics Editor, per-layout lyrics modules, inline tag editor, streaming uploads & Beets re-tagging, library browsing & smart playlists, and CarPlay / Android Auto / MPRIS / SMTC. |
| **[Themes & Customization](./themes-and-customization.md)** | 9 themes (8 curated multi-tone themes + live Material You system dynamic theme), 6 accent palettes, dynamic album-art ambience & color palettes, full-bleed edge-to-edge backdrops, custom vs. native desktop titlebar, foldables, and synced per-user preferences. |
| **[Troubleshooting & FAQ](./troubleshooting-and-faq.md)** | Common questions, raw streaming vs. server transcoding, clearing audio/cover/metadata caches, desktop window & audio engine tips, privacy, and guest session cleanup. |

---

## Quick Links

- **GitHub Wiki:** [github.com/Pulsar-DT/kikite/wiki](https://github.com/Pulsar-DT/kikite/wiki)
- **Releases & Downloads:** [github.com/Pulsar-DT/kikite/releases](https://github.com/Pulsar-DT/kikite/releases)
- **Companion Server (Onzoku):** [github.com/Pulsar-DT/onzoku](https://github.com/Pulsar-DT/onzoku)
- **Privacy Policy:** [PRIVACY.md](../PRIVACY.md)
- **Changelog:** [CHANGELOG.md](../CHANGELOG.md)
