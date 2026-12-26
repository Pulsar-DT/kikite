# Audio Visualizer & Playback

Kikite combines native platform audio engines, fast playback startup, audiophile 10-band EQ/DSP, aggressive multi-tier caching, and volume-invariant real-time FFT visualizers across **every platform**.

![Kikite 10-Band EQ, Audiophile DSP and Crossfade](./images/eq-dsp.png)

---

## Playback Engines by Platform

- **Desktop (Linux, macOS, Windows) & Web:** Powered by `media_kit` (`libmpv` on native desktop, HTML5 audio + Web Audio API DSP graph on Web) with fast direct-stream startup, serialized queue mutations, and smooth queue switching.
- **Android & iOS:** Powered by `just_audio` + `audio_service` (+ `audio_session`) with full background playback, lock-screen controls, and sliding-window MediaSession sync (safe for 10,000+ track queues).

---

## Volume-Invariant Real-Time Audio Visualizer (7 Styles)

Kikite renders true low-latency, **volume-invariant** FFT spectrum data across **all 6 platforms** (Android, iOS, macOS, Linux, Windows, and Web) so visualizers stay lively and consistent whether you are listening quietly at night or at full volume:

- **Desktop (Linux, macOS, Windows):** Pre-volume `libmpv` 16-band multi-band FFT extraction (`MediaKitPlayerService`) integrated seamlessly into the audio filter chain alongside EQ and DSP.
- **Android:** Pure-Kotlin `VisualizerDsp` (`VisualizerPlugin.kt`) using Hann-windowed Parseval band-integrated FFT with a **strictly output-volume-invariant dB envelope** — cancels AudioFlinger post-volume attenuation, tracks `AudioManager.STREAM_MUSIC` volume ramps in lockstep so volume-button changes never dip or trigger fake beat spikes, and bridges brief AudioFlinger capture dropouts smoothly.
- **iOS:** Native `MTAudioProcessingTap` (`VisualizerPlugin.swift`) using pre-volume Hann-windowed Parseval band-integrated FFT with clean pause/swipe-off recovery.
- **Web:** Volume-invariant Web Audio API `AudioContext` + `AnalyserNode` (coupled with Web EQ/DSP nodes and automatic CORS-safe gating so non-CORS third-party Subsonic servers never mute).

Animations are `dt`-normalized so they feel equally fluid on **60 Hz, 120 Hz, 240 Hz, and 480 Hz** displays, while desktop visualizer extraction is capped to **60 Hz (`16 ms`)** to keep CPU overhead low.

### Lifecycle-Aware Background Power Mode

When Kikite is minimized, hidden to the system tray, or backgrounded, its **Power Lifecycle** controller automatically switches into a low-power state:
- Suspends active FFT visualizers and canvas repaints until the window returns to the foreground.
- Relaxes non-essential background polling timers while keeping audio playback, media controls, and active Listen-Along sessions uninterrupted.

![Kikite Wave Layout with Area Visualizer](./images/layout-wave.png)

### Visualizer Styles & Configuration

Configure defaults globally in **Settings → Playback & Audio** or override them per-layout / per-tile inside the [Visual Layout Editor](./player-layouts-and-editor.md):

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

## Fast Playback Startup, Queue Switching & Multi-Tier Caching

Kikite optimizes both cold starts and track skips across streaming servers and local folders:

- **Fast Playback Startup & Queue Switching:** Starts direct streams immediately without stalling behind metadata waits, applies **imperative pre-play ReplayGain** before the first sample plays (preventing initial volume jumps), and smoothly handles large queue transitions and EOF re-play.
- **Prioritize Server Queue:** Optional setting to prefer your server's saved `playQueue` on reconnect across devices.

On native platforms (Android, iOS, macOS, Windows, Linux), three coordinated cache layers keep browsing and skipping instantaneous:

| Cache Layer | Default Budget | How It Works |
|---|---|---|
| **`AudioStreamCache`** | **500 MiB** LRU | Stored in `<app_cache>/kikite_audio_cache/`, keyed by SHA-256 of `(serverId, trackId, format, maxBitRate)`. Validates file completeness/integrity with atomic writes and fetch timeouts, automatically **prefetches the next 2 tracks** in your queue, and upgrades streams seamlessly to local files on hit. |
| **`CoverDiskCache`** | **500 MiB** LRU | Stored in `<app_cache>/kikite_cover_cache/` across `128`, `256`, `384`, and `640 px` buckets with cross-bucket reuse. Strips volatile Subsonic auth query params (`s`, `t`, `p`, `u`, `v`, `c`, `f`, `apiKey`) so artwork stays cached across restarts and salt rotations. |
| **L2 SQLite `ServerCache` & Scrobble Queue** | In-memory + Drift SQLite | Server-namespaced TTL + LRU cache (up to 2,500 hot entries in memory backed by local SQLite UI cache) with tailored TTLs (`Lyrics 24h`, `Details 60m`, `Metadata 30m`, `Playlists 15m`, `Stats 10m`, `Search 5m`), plus a persistent SQLite **Offline Scrobble Queue (`PendingScrobbles`)** that replays failed/offline scrobbles once connectivity returns. |

You can inspect cache usage and clear each cache independently in **Settings → Offline & Downloads**.

---

## Streaming Quality & Throughput-Aware Adaptive Quality

Configure separate quality targets for **Wi-Fi / Ethernet**, **Mobile Data**, and **Offline Downloads** in **Settings → Playback & Audio** and **Settings → Offline & Downloads**:

- **Built-In Presets (all OpenSubsonic servers):**
  - `Max (Original)` — Raw original lossless/source file
  - `High · 320 MP3` — 320 kbps MP3
  - `Balanced · 192 OPUS` — 192 kbps Opus
  - `Data Saver · 192 MP3` — 192 kbps MP3
- **Onzoku Server Transcode Profiles:** Automatically discovers and lists your Onzoku server's enabled transcode profiles alongside `Max (Original)`.
- **Throughput-Aware Adaptive Auto-Downgrade & Recovery:** Monitors real-time streaming throughput and automatically steps down quality during sustained bandwidth drops to prevent rebuffering, then smoothly recovers to your target quality with **hysteresis** once throughput stabilizes (avoiding rapid bitrate ping-ponging).
- **Download Format Selector:** Independently choose whether offline downloads save the original lossless file or a space-saving transcoded format/bitrate.
- **Adaptive In-Player Mobile Data Picker:** When streaming over cellular data, Kikite surfaces a quick quality picker directly in the player UI so you can adjust bitrate without leaving Now Playing.

---

## 10-Band Equalizer, Audiophile DSP & Dual-Deck Crossfade

### 10-Band Parametric Equalizer (Desktop, Android & Web)
Available in **Settings → Playback & Audio**, the `Ctrl+K` Command Palette, or embedded directly inside layouts like `Console`:
- **10 ISO Center Frequencies:** `32 Hz`, `64 Hz`, `125 Hz`, `250 Hz`, `500 Hz`, `1 kHz`, `2 kHz`, `4 kHz`, `8 kHz`, `16 kHz`
- **Gain Range & Pre-Amp:** `-12.0 dB` to `+12.0 dB` per band, plus an independent **Pre-Amp** slider (`-12.0 dB` to `+12.0 dB`) to prevent clipping when boosting bass or treble.
- **7 Built-In Presets + Named Custom Presets:** `Flat`, `Bass Boost`, `Vocal`, `Electronic`, `Rock`, `Acoustic`, `Late Night`, plus saveable **Custom EQ Presets**.
- **Native Engine Integration:**
  - **Desktop (`libmpv`):** Composed `lavfi` parametric equalizer, preamp, soft-knee true-peak limiter (`-0.5 dBFS`), and **Night Mode DRC** filter chain with graceful fallback if a backend lacks `lavfi`, plus live audio output device switching.
  - **Android (`KikiteDspAudioProcessor`):** Native ExoPlayer software audio processor delivering true 10-band parametric EQ, mono downmix, stereo balance, soft-knee true-peak limiter (`-0.5 dBFS`), and **Night Mode DRC** directly in the PCM pipeline (paired with `AndroidLoudnessEnhancer` for ReplayGain boost).
  - **Web:** Real-time Web Audio API 10-band `BiquadFilterNode` chain + preamp/ReplayGain `GainNode`.

### Audiophile DSP Controls
Configure advanced signal processing in **Settings → Playback & Audio** (`AudioDspConfig`):
- **Soft-Knee True-Peak Limiter (`-0.5 dBFS`):** Prevents digital clipping when stacking EQ boosts, ReplayGain pre-amp, or loud masters across Android (`KikiteDspAudioProcessor`) and Desktop (`libmpv`).
- **Night Mode DRC (Dynamic Range Compression):** Gently compresses loud peaks and lifts quiet passages for comfortable late-night or noisy-environment listening on Android and Desktop.
- **Audio Exclusive Mode:** Exclusive output access on supported desktop audio backends.
- **Skip Silence:** Automatically trims extended silence (`-45 dB` threshold) between sections or tracks.
- **Mono Downmix:** Sums left and right channels cleanly to mono (`0.5·L + 0.5·R`) for single-earbud or mono speaker listening (supported on Desktop, Android `KikiteDspAudioProcessor`, and Web).
- **Stereo Balance (L/R):** Precision channel panning from `-1.0` (Full Left) to `+1.0` (Full Right), composable with Mono Downmix.
- **Independent Pitch Shift:** Shift musical pitch from **`-6.0` to `+6.0` semitones** (`2^(st/12)`) without changing playback tempo.
- **A-B Looping:** Tap to set loop point `A`, tap again to set point `B`, and repeat any musical phrase seamlessly (with visual A-B loop brackets on the seekbar); tap a third time to clear.

### Gapless Playback & Album-Aware Smart Crossfade
- **Gapless Playback:** Hardened gapless transitions between consecutive album tracks.
- **Album-Aware Smart Crossfade:** Configurable equal-power overlapping crossfade (`0–12 s`) in **Settings → Playback & Audio**. Automatically stays **gapless** between consecutive tracks of the same album so live albums and continuous records flow naturally, while engaging smooth equal-power crossfading across different albums, playlists, and shuffled queues. On desktop (`media_kit`), a standby crossfade deck pre-loads and overlaps outgoing and incoming tracks smoothly instead of hard-cutting.

### ReplayGain Loudness Normalization
- Modes: **`Off`**, **`Track`**, **`Album`**, and **`Auto`** (uses Album gain when playing sequentially through an album, Track gain otherwise).
- **Fallback ReplayGain Pre-Amp (Untagged Tracks):** Applies a configurable fallback pre-amp (default **`-4.0 dB`**) to tracks without ReplayGain metadata so untagged tracks don't jump dramatically louder than ReplayGain-normalized albums.
- Works on both OpenSubsonic/Onzoku servers and **Local Folder(s) Mode** (reading embedded ReplayGain tags), with configurable **Pre-Amp gain (dB)** and imperative pre-play application before track start.

### Audiobook / Long-Form Engine, Sleep Timer & Playback Speed
- **Audiobook / Long-Form Auto-Bookmarking & Smart-Rewind:** Automatically saves resume bookmarks for long-form tracks/audiobooks (rendered as tick markers on the seekbar) and applies **pause-duration-scaled smart-rewind** when resuming after a break so you never lose your place.
- **Enhanced Sleep Timer:** Quick presets (`15m`, `30m`, `60m`, **End of track**, and **End of Album**) plus one-tap **`+5m` / `+15m` quick extensions** while active, with a smooth equal-power fade-out window before pausing.
- **Playback Speed:** Adjustable from **`0.5×` to `2.0×`**, synchronized with desktop `media_kit` playback and OS media controls (MPRIS, macOS, Windows SMTC).

---

## Unified Queue (`SharedQueueList`) & 5-Snapshot Undo Ring Buffer

Whether you view your queue in the Expanded Player drawer, the desktop sidebar, the compact Mini-Player drawer, or a modular `queue` tile, Kikite uses the same unified `SharedQueueList`:

- **Drag-to-Reorder & Desktop Drop Target:** Grab the handle to reorder upcoming tracks smoothly, or drag tracks/albums directly from library views onto the docked desktop Queue.
- **1-Tap Remove & Swipe-to-Dismiss:** Remove individual tracks instantly.
- **Queue Replacement Undo Ring Buffer (Last 5 Snapshots):** Replacing or clearing the queue pushes the previous queue onto a **5-snapshot undo ring buffer** with an immediate **Undo** snackbar, letting you step back through up to 5 accidental queue replacements.
- **Server `playQueue` Sync:** Syncs queue state with OpenSubsonic servers (including duplicate-safe `indexBasedQueue` when supported).

---

## Resilient Offline Downloads, "Keep Synced Offline" & Mutation Outbox

- **Resilient Download Manager:** Resumable `.part` downloads with **exponential backoff auto-retry** on transient failures, one-tap **Retry All Failed**, configurable **concurrent download workers (`1×`–`6×`)**, **Verify & Repair** integrity checking, storage cap with LRU eviction, Wi-Fi-only gating, configurable download format/bitrate, auto-download starred tracks, and offline lyrics caching (**Settings → Offline & Downloads**).
- **Per-Collection "Keep Synced Offline":** Pin any playlist or album to stay synced offline with **two-way pruning** — tracks added to the collection download automatically, while tracks removed from the collection are pruned locally using **shared-track reference counting** so tracks still needed by another synced collection or manual download are never deleted prematurely.
- **Unified Durable Offline Mutation Queue & Outbox UI:** Stars, ratings, playlist edits, and scrobbles performed offline (or during brief outages) are stored in a durable SQLite mutation queue with automatic **coalescing** (deduplicating redundant toggles like star→unstar) and replayed in order on reconnect. Inspect pending or failed actions and retry/clear them anytime from the **Outbox** UI.
- **Android Auto & Apple CarPlay:** Glanceable in-car browsing for **Now Playing**, live **"Up Next"** queue, **Quick Picks**, **Playlists**, **Genres**, **Internet Radio**, **Podcasts**, **Offline Downloads**, and **Library**, with Android Auto local queue persistence and auto-resume.
- **Chromecast (Android & iOS):** Native Google Cast with Cast-safe codec transcoding, local offline HTTP Range relay for downloaded files, bidirectional queue/playback handoff, and a persistent casting status bar.
