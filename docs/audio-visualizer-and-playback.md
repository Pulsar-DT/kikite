# Audio Visualizer & Playback

Kikite combines native platform audio engines with aggressive multi-tier caching and an AudioMotion-inspired real-time FFT visualizer for instant skips and smooth high-refresh rendering.

![Kikite Wave Layout with Area Visualizer](./images/layout-wave.png)

---

## Playback Engines by Platform

- **Desktop (Linux, macOS, Windows) & Web:** Powered by `media_kit` (`libmpv` on native desktop, HTML5 audio on Web) with serialized playlist mutations for rock-solid queue and shuffle stability.
- **Android & iOS:** Powered by `just_audio` + `audio_service` (+ `audio_session`) with full background playback, lock-screen controls, and sliding-window MediaSession sync (safe for 10,000+ track queues).

---

## Real-Time Audio Visualizer (7 Styles)

Kikite renders true low-latency FFT spectrum data across **every platform**:
- **Desktop:** 16-band real-time FFT extraction
- **Web:** Web Audio API `AnalyserNode`
- **Android:** Native Android `Visualizer` API (`VisualizerPlugin.kt`)
- **iOS:** Native `MTAudioProcessingTap` (`VisualizerPlugin.swift`)

Animations are `dt`-normalized so they feel equally fluid on **60 Hz, 120 Hz, 240 Hz, and 480 Hz** displays.

### Visualizer Styles & Configuration

Configure defaults globally in **Settings → Playback** or override them per-layout / per-tile inside the [Visual Layout Editor](./player-layouts-and-editor.md):

- **7 Styles:** `bars`, `area`, `led`, `mirrored`, `line`, `radial`, `waveform`
- **3 Color Modes:**
  - `accent` — Follows your active theme or tile accent color
  - `spectrum` — Rainbow frequency gradient across bands
  - `heat` — AudioMotion-inspired heat gradient (green → amber → red)
- **Band Count:** Log-spaced stops from **`12` to `1024`** (`12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024`; default `24`)
- **Fine-Tuning:**
  - `sensitivity`: `0.5×` – `2.0×` (default `1.0×`)
  - `smoothing`: `0.0` – `1.0` (default `0.5`)
  - `barGap`: `0.0` – `6.0 px` (default `3.0 px`)
  - `peakHold`: Gravity peak-hold physics toggle
  - `reflection`: Soft bottom mirror reflection toggle

---

## Multi-Tier Caching & Zero-Stutter Skips

Kikite uses three coordinated cache layers on native platforms (Android, iOS, macOS, Windows, Linux) so skipping tracks and browsing large libraries feels instantaneous:

| Cache Layer | Default Budget | How It Works |
|---|---|---|
| **`AudioStreamCache`** | **500 MiB** LRU | Stored in `<app_cache>/kikite_audio_cache/`, keyed by SHA-256 of `(serverId, trackId, format, maxBitRate)`. Automatically **prefetches the next 2 tracks** in your queue and upgrades streams seamlessly to local files on hit. |
| **`CoverDiskCache`** | **500 MiB** LRU | Stored in `<app_cache>/kikite_cover_cache/` across `128`, `256`, `384`, and `640 px` buckets with cross-bucket reuse. Strips volatile Subsonic auth query params (`s`, `t`, `p`, `u`, `v`, `c`, `f`, `apiKey`) so artwork stays cached across restarts and salt rotations. |
| **L2 SQLite `ServerCache`** | In-memory + Drift SQLite | Server-namespaced TTL + LRU cache (up to 2,500 hot entries in memory backed by local SQLite UI cache) with tailored TTLs: Lyrics (`24h`), Details (`60m`), Metadata (`30m`), Playlists (`15m`), Stats (`10m`), Search (`5m`). |

You can inspect cache usage and clear each cache independently in **Settings → Downloads & Storage**.

---

## Streaming Quality & Adaptive Mobile Data Picker

Configure separate quality targets for **Wi-Fi / Ethernet** and **Mobile Data** in **Settings → Playback**:

- **Built-In Presets (all OpenSubsonic servers):**
  - `Max (Original)` — Raw original lossless/source file
  - `High · 320 MP3` — 320 kbps MP3
  - `Balanced · 192 OPUS` — 192 kbps Opus
  - `Data Saver · 192 MP3` — 192 kbps MP3
- **Onzoku Server Transcode Profiles:** When connected to an Onzoku server, Kikite automatically discovers and lists your server's enabled transcode profiles right alongside `Max (Original)`.
- **Adaptive In-Player Mobile Data Picker:** When streaming over cellular data, Kikite surfaces a quick streaming quality picker directly in the player UI so you can step bitrate up or down without leaving the Now Playing screen.

---

## Audio Processing & Playback Controls

### Gapless Playback & Crossfade
- **Gapless Playback:** Hardened gapless transitions between consecutive album tracks.
- **Crossfade:** Configurable smooth crossfade duration between tracks in **Settings → Playback**.

### 10-Band Parametric Equalizer (Desktop)
Available in **Settings → Playback** or embedded directly inside layouts like `Console`:
- **10 ISO Center Frequencies:** `32 Hz`, `64 Hz`, `125 Hz`, `250 Hz`, `500 Hz`, `1 kHz`, `2 kHz`, `4 kHz`, `8 kHz`, `16 kHz`
- **Gain Range:** `-12.0 dB` to `+12.0 dB` per band
- **7 Built-In Presets + Custom:** `Flat`, `Bass Boost`, `Vocal`, `Electronic`, `Rock`, `Acoustic`, `Late Night`, plus `Custom`.
- **Audio Output Routing (Desktop):** Switch active audio output devices live without restarting playback.

### ReplayGain Loudness Normalization
- Modes: **`Off`**, **`Track`**, **`Album`**, and **`Auto`** (uses Album gain when playing sequentially through an album, Track gain otherwise).
- Supports configurable **Pre-Amp gain (dB)** and linear dB loudness scaling.

### Sleep Timer & Playback Speed
- **Sleep Timer:** Quick presets (`15m`, `30m`, `60m`, or **End of track**) with a smooth equal-power fade-out window before pausing.
- **Playback Speed:** Adjustable from **`0.5×` to `2.0×`**.

---

## Unified Queue (`SharedQueueList`)

Whether you view your queue in the Expanded Player drawer, the desktop sidebar, or a modular `queue` tile, Kikite uses the same unified `SharedQueueList`:

- **Drag-to-Reorder:** Grab the handle to reorder upcoming tracks smoothly.
- **1-Tap Remove & Swipe-to-Dismiss:** Remove individual tracks instantly.
- **Clear Up Next with Undo:** Clearing upcoming tracks displays an **Undo** snackbar so accidental clears can be restored in one tap.
- **Server `playQueue` Sync:** Syncs queue state with OpenSubsonic servers (including duplicate-safe `indexBasedQueue` when supported).

---

## Offline Downloads & Chromecast

- **Smart Offline Mode:** Resumable `.part` downloads, configurable storage cap with LRU eviction, Wi-Fi-only gating, auto-download starred tracks, and offline lyrics caching (**Settings → Downloads & Storage**).
- **Chromecast (Android & iOS):** Native Google Cast with Cast-safe codec transcoding, local offline HTTP Range relay for downloaded files, bidirectional queue/playback handoff, and a persistent casting status bar.
