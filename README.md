<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/icons/kikite-icon-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/icons/kikite-icon-light.svg">
    <img src="assets/icons/kikite-icon-dark.svg" width="112" height="112" alt="Kikite">
  </picture>

  <h1>Kikite</h1>

  <p><strong>Unified Flutter music player for OpenSubsonic &amp; <a href="https://github.com/rapidfuge/onzoku">Onzoku</a> across Android, Linux, Windows, and Web.</strong></p>

  <p>
    <a href="https://github.com/rapidfuge/kikite/releases">Releases</a> &bull;
    <a href="#features">Features</a> &bull;
    <a href="#web-deployment-docker">Docker Web</a> &bull;
    <a href="CHANGELOG.md">Changelog</a> &bull;
    <a href="docs/tech-spec.md">Tech Spec</a>
  </p>
</div>

<hr>

## Overview

Kikite is a cross-platform OpenSubsonic client designed as the companion player for [**Onzoku**](https://github.com/rapidfuge/onzoku), while remaining compatible with standard Subsonic / OpenSubsonic v1.16.1 servers. One codebase targets **Android**, **Linux**, **Windows**, and **Web**, backed by persistent SQLite / Drift caching and engine-native audio backends.

---

## Features

- **Adaptive playback engines** — `just_audio` + `audio_service` on Android (media notifications, lock-screen controls, `audio_session` focus handling) and `media_kit` (`libmpv`) on Desktop & Web, with live stream buffer/cache indicators on every seek bar.
- **Queue, shuffle & scrobbling** — deterministic shuffle with unshuffle restore, Repeat Off / All / One, ReplayGain, gapless playback toggle, auto-extend similar tracks, server play-queue sync, and `nowPlaying` + scrobble tracking.
- **Library, search & discovery** — Home hub (Quick Picks, Recent, Most Played, Newest), Library browser (Albums, Artists with A–Z scrubber, Playlists, Genres, Tracks), full search, Instant Mix / Radio, Sharing, and media Upload.
- **Enhanced & word-synced lyrics** — classic, line-synced LRC, and word-level TTML / QRC cues with multi-agent duet formatting, provider tracing, and offline lyrics caching.
- **Offline downloads (Mobile)** — resumable HTTP Range (`.part`) downloader for tracks, albums, and playlists, LRU storage-cap eviction, cached covers, auto-synced lyrics, and dedicated `DOWNLOADED` playback indicator.
- **Chromecast support** — device discovery, remote queue/seek/volume control, bidirectional Local ↔ Cast handoff, and offline local-file + cover streaming via an embedded HTTP Range `LocalCastServer`.
- **Desktop integration** — global keyboard shortcuts (`Space`, `F`, `M`, arrows), Discord Rich Presence (server or MusicBrainz + Cover Art Archive art fallback), MPRIS / SMTC media controls, wake lock, and GitHub Releases update checker.
- **Theming & personalization** — Dark, Light, and AMOLED themes, 6 accent colors, dynamic cover-art ambience (Blur, Gradient, Solid, None), and an optional Android **Dynamic app icon** toggle matching the active accent.
- **Onzoku native admin** — built-in management tabs for scans, libraries, users/API keys, lyrics providers, scrobble accounts, transcoding, shares, and server logs.

---

## Platforms & Client IDs

| Platform | Subsonic `c=` client | Audio engine | Deep link / entry |
| --- | --- | --- | --- |
| **Android** | `Kikite Mobile` | `just_audio` + `audio_service` | `kikite://...` (`kikitedev://...` debug) |
| **Linux / Windows** | `Kikite Desktop` | `media_kit` (`libmpv`) | `kikite://...` CLI/OS URI |
| **Web** | `Kikite Web` | `media_kit` + `<audio>` preload | `https://<host>/?deeplink=...` |

Supported deep-link actions: `play/<id>`, `album/<id>`, `artist/<id>`, `playlist/<id>`, `search?q=...`, and `add?url=...`.

---

## Installation

### Prebuilt Releases

Download Android APKs, Linux tarballs, Windows zips, and Web bundles from [**GitHub Releases**](https://github.com/rapidfuge/kikite/releases).

### Web Deployment (Docker)

Run the static nginx SPA image from GHCR or build locally:

```sh
docker run -d --name kikite-web \
  -p 8080:80 \
  ghcr.io/rapidfuge/kikite:latest
```

To lock Kikite Web to a single server or prefill credentials, mount a custom [`settings.js`](web/settings.example.js):

```sh
docker run -d --name kikite-web \
  -p 8080:80 \
  -v "$(pwd)/web/settings.example.js:/usr/share/nginx/html/settings.js:ro" \
  ghcr.io/rapidfuge/kikite:latest
```

Local image build:

```sh
docker build -f web/Dockerfile -t kikite-web .
```

<details>
<summary><strong>Web runtime configuration &amp; playback notes</strong></summary>

- [`web/nginx.conf`](web/nginx.conf) disables caching for `/settings.js` and `/index.html`, gzips JS/WASM assets, and routes SPA paths via `try_files $uri $uri/ /index.html`.
- Browser `<audio>` does not expose cross-origin Web Audio frequency analysis without CORS headers and cannot guarantee decoder-accurate gapless transitions across all codecs; when **Gapless playback** is enabled, Kikite preloads the upcoming stream URL in the last 12 seconds to reduce gaps.
- Browser autoplay policies on direct link open pause cleanly until user interaction.

</details>

---

## Building from Source

Prerequisites: [Flutter SDK](https://flutter.dev) (stable), plus `clang cmake ninja-build pkg-config libgtk-3-dev libsqlite3-dev libmpv-dev mpv` on Linux, Visual Studio C++ toolchain on Windows, or Android SDK + Java 17 for Android.

```sh
flutter pub get
flutter analyze
flutter test
```

Release builds:

```sh
flutter build apk --release
flutter build linux --release
flutter build windows --release
flutter build web --release
```

---

## Documentation

- [`docs/tech-spec.md`](docs/tech-spec.md) — full architecture, milestone plan, and UI/API specification
- [`CHANGELOG.md`](CHANGELOG.md) — release notes
- Companion server: [**Onzoku**](https://github.com/rapidfuge/onzoku)
