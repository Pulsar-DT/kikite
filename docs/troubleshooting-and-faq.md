# Troubleshooting & FAQ

Answers to common questions about streaming quality, caches, native Linux Wayland + Vulkan, Local Folder(s) Mode, MusicBrainz `tport`/OAuth2, Desktop IPC, privacy, and Listen-Along sessions.

---

## Streaming & Audio Quality

### Should I use `Max (Original)` or a transcoded profile?
- Use **`Max (Original)`** on Wi-Fi, Ethernet, or fast unlimited mobile connections to stream your server's original lossless (FLAC/ALAC/WAV) or source files bit-for-bit without server CPU overhead.
- Use a **transcoded profile** (such as `Balanced · 192 OPUS`, `High · 320 MP3`, or a custom **Onzoku server transcode profile**) on metered or slower cellular connections.
- Kikite also monitors real-time throughput and can automatically downgrade quality during sustained bandwidth drops, then recover smoothly with hysteresis once your connection stabilizes.
- You can configure **Streaming Quality**, **Mobile Data Quality**, and **Offline Download Format** independently in **Settings → Playback & Audio** and **Settings → Offline & Downloads**, and quickly switch mobile quality from the adaptive picker inside the player UI when on cellular data.

### Why can't I seek mid-song on a transcoded stream?
Mid-song seeking on server-side transcoded streams requires the OpenSubsonic **`transcodeOffset`** extension. Verify that **Settings → Advanced → Transcode time offset (`transcodeOffset`)** is enabled and supported by your server (Onzoku supports it out of the box).

---

## Clearing Caches & Managing Storage

Kikite maintains local caches on native platforms (Android, iOS, macOS, Windows, Linux). If you notice stale cover art, outdated metadata after a big server re-tag, or want to reclaim disk space, go to **Settings → Offline & Downloads**:

- **Clear Audio Stream Cache:** Empties the 500 MiB `kikite_audio_cache` folder (integrity-checked prefetched next-2-tracks audio files). Does **not** delete your explicitly downloaded offline music.
- **Clear Cover Art Cache:** Empties the 500 MiB `kikite_cover_cache` folder so album and artist artwork is re-fetched fresh from your server.
- **Clear Metadata / UI Cache:** Clears the local Drift SQLite L2 UI cache and in-memory `ServerCache` so library lists, album details, and playlists reload from your server.
- **Clear Server Transcode Cache (Onzoku Admins):** Go to **Settings → Server & Account → Server admin → Transcoding** to inspect transcode cache file count/disk usage and click **Clear Cache** (`/rest/onzoku/transcodeClear`).
- **Clear Cached Lyrics:** Available in **Onzoku Manager (`/onzoku`) → Lyrics & Sync** or via **Clear Metadata / UI Cache**.

- **Verify & Repair / Retry Failed Downloads:** In **Settings → Offline & Downloads**, use **Retry All Failed** (alongside automatic exponential-backoff retries) or **Verify & Repair** to check downloaded files and re-fetch any missing or corrupted tracks.

> **Offline Mutation Outbox & Reconnect Sync:** Stars, ratings, playlist edits, and scrobbles performed while offline are saved in a unified durable **Offline Mutation Queue** with automatic coalescing, and replay automatically when connectivity returns (along with automatic SWR cache revalidation). You can inspect or retry pending items anytime in the **Outbox** UI. If server credentials expire, Kikite displays an actionable **auth-expired banner** so you can re-authenticate without losing queued offline edits.

---

## Linux Wayland + Vulkan, Windowing & Desktop Audio

### Linux runtime dependencies (`.tar.gz` / building from source)
Kikite on Linux uses a **native Wayland + Vulkan + Impeller** runner with **zero GTK, zero GLib, zero OpenGL, and zero X11**.

- **Pre-built packages (`.deb`, `.rpm`, `.pkg.tar.zst`, `.AppImage`, Flatpak, Nix, Denial OS):** Handle dependencies automatically.
- **`.tar.gz` or source builds:** Ensure a **Wayland compositor**, **Vulkan loader + GPU Vulkan driver** (`vulkan-icd-loader` + Mesa/NVIDIA Vulkan driver), **`libmpv`**, **`wayland`**, **`libxkbcommon`**, **`libdrm`**, **`fontconfig`**, and **`sqlite3`** are installed. GTK 3 and X11 are no longer required.

### Upgrading from an older pre-`v0.0.85` Linux build (saved credentials)
Starting with the native Wayland + Vulkan runner (`v0.0.86+`), Kikite stores encrypted credentials in an XDG vault path and automatically migrates legacy vaults from older Linux builds on startup. If you ever need to re-authenticate, simply re-enter your server credentials or API key in **Settings → Server & Account**.

### Custom titlebar looks odd or doesn't fit my tiling WM
- Toggle **Settings → Appearance → Custom window titlebar (frameless)** off to use your compositor's server-side decorations (`xdg-decoration-unstable-v1`), which is especially clean on tiling compositors like Hyprland or Sway. Restart Kikite if prompted.

### Audio output device, equalizer filters, tray, or sleep on Desktop
- Open the **Sessions & Outputs** panel (or **Settings → Playback & Audio**) to switch audio output devices live without restarting Kikite.
- On Windows, if a `libmpv` `lavfi` equalizer filter fails to initialize on an audio device, Kikite automatically falls back and bypasses the filter so playback continues without stalling.
- Enable **Settings → Appearance → Minimize to system tray** to keep playback running in the system tray (uses native Wayland SNI on Linux).
- Enable **Settings → Desktop → Prevent sleep while playing** if your computer sleeps during long listening sessions.

---

## Local Folder(s) Mode

### Newly added tracks aren't showing up
Open **Settings → Local Music** and click **Scan Folders** to run an incremental scan. Only added, modified, or removed files are re-parsed.

### Android folder permissions
On Android, Kikite uses the system Storage Access Framework (SAF) to access your chosen folders with persistable permissions. If you move or rename a folder externally, remove the stale entry in **Settings → Local Music** and add the updated folder.

### Sidecar lyrics in Local Folder(s) Mode
Place `.lrc`, `.elrc`, `.lyricsfile.yaml`, `.srt`, `.vtt`, `.ttml`, or `.txt` files next to the audio file using the same base filename (e.g. `01 - Track.flac` → `01 - Track.lrc`). Editing lyrics in Kikite's [Synced Lyrics Editor](./lyrics-metadata-and-uploads.md#built-in-synced-lyrics-editor) automatically writes/updates the sidecar `.lrc` (and `.lyricsfile.yaml` when word-synced).

---

## MusicBrainz `[Tagger]` (`tport`), OAuth2 & Desktop IPC

### Browser `[Tagger]` button on `musicbrainz.org` isn't sending releases to Kikite
- Verify the **Browser `[Tagger]` listener** is enabled in **Onzoku Manager (`/onzoku`) → Tagging & Beets** (default port `8000` on `127.0.0.1`).
- If MusicBrainz Picard or another app is already listening on port `8000`, pick another port in Kikite and click **Search** or **Seed Release** from Kikite so `?tport=<port>` is passed automatically.
- For 1-click **MetaBrainz OAuth2** sign-in, ensure your local browser can reach `http://127.0.0.1` for the `/auth` PKCE loopback callback.

### Desktop IPC integration can't connect
- Kikite listens on `127.0.0.1:47823` by default (falling back to an ephemeral port if `47823` is busy) and writes the live port and Unix socket path to `ipc.json` (see [Desktop IPC Protocol](./ipc.md)).
- Always read `ipc.json` in scripts/widgets rather than hardcoding port `47823`.
- Browser pages sending an `Origin` header are intentionally blocked (`403 Forbidden`) for CSRF protection; use native tools, `curl`, or **[`kikite-integrations`](https://github.com/Pulsar-DT/kikite-integrations)** instead.

### Discord Rich Presence isn't showing up
- **Desktop IPC:** Make sure the Discord desktop app is running (not just Discord in a web browser) and **Settings → Discord → Discord Rich Presence** is enabled.
- **Mobile / TV / Web / CarPlay / Android Auto:** Local IPC is desktop-only. If you use an **Onzoku** server, enable **Server-Side Discord Presence** in **Onzoku Manager (`/onzoku`) → Discord Presence** so Onzoku broadcasts your status from any device.
- **Cover Art on LAN Servers:** Discord's servers cannot fetch images from private LAN IPs (`192.168.x.x`, `localhost`). Set **Cover art source** to `Server` (which automatically falls back to MusicBrainz + Cover Art Archive for LAN servers) or `MusicBrainz`.

---

## Privacy & Temporary Guest Session Cleanup

### Does Kikite collect telemetry or analytics?
No. Kikite has **zero telemetry, zero analytics, and zero ad/tracking SDKs**. It connects only to the music servers you explicitly configure, a host server you explicitly join via a Listen-Along invite, external services you explicitly invoke (such as MusicBrainz, LRCLIB publish, or Cover Art Archive), and local-network Cast receivers when you cast. See [`PRIVACY.md`](../PRIVACY.md) for full details.

### What happens when I leave a Temporary Guest Listen-Along session?
- Temporary Guest Mode authenticates using a **session-scoped `guestToken`** held strictly in memory.
- No server entry or credentials are written to your local database.
- Leaving the session (or closing Kikite) immediately notifies the host server (`/rest/onzoku/sessions/guest/leave`) and discards the `guestToken`.

---

## Diagnostics & Reporting Bugs

If you encounter a bug:
1. Open **Settings → Advanced → App logs** to inspect, filter, and export client logs.
2. For synced lyrics timing issues, run **Settings → Advanced → Check lyrics conformance** while the affected track is playing.
3. Open an issue on [GitHub Issues](https://github.com/Pulsar-DT/kikite/issues) with your platform, Kikite version, server type/version (or Local Folder mode), and relevant log excerpts.
