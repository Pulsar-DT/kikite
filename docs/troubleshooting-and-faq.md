# Troubleshooting & FAQ

Answers to common questions about streaming quality, caches, desktop audio/windowing, privacy, and Listen-Along sessions.

---

## Streaming & Audio Quality

### Should I use `Max (Original)` or a transcoded profile?
- Use **`Max (Original)`** on Wi-Fi, Ethernet, or fast unlimited mobile connections to stream your server's original lossless (FLAC/ALAC/WAV) or source files bit-for-bit without server CPU overhead.
- Use a **transcoded profile** (such as `Balanced · 192 OPUS`, `High · 320 MP3`, or a custom **Onzoku server transcode profile**) on metered or slower cellular connections.
- You can configure **Streaming Quality** and **Mobile Data Quality** independently in **Settings → Playback & Audio**, and quickly switch mobile quality from the adaptive picker right inside the player UI when on cellular data.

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

> **Offline Scrobbles:** If you scrobble tracks while offline or during a brief server outage, Kikite queues them in SQLite (`PendingScrobbles`) and automatically submits them once connectivity is restored.

---

## Desktop Window & Audio Tips

### Custom titlebar looks odd or doesn't resize on my Linux desktop
- Toggle **Settings → Appearance → Custom window titlebar (frameless)** off to use your window manager's native decorations (especially helpful on tiling window managers like Hyprland, Sway, or i3). Restart Kikite if prompted.

### Linux runtime dependencies (`.tar.gz` / building from source)
- Kikite Desktop on Linux uses `media_kit` (`libmpv`) and GTK 3. If running the tarball or building from source, ensure `mpv` / `libmpv`, `libgtk-3`, and `libsqlite3` are installed on your system. The `.AppImage` bundles its runtime libraries automatically.

### Audio output device, equalizer filters, or sleep on Desktop
- Open the **Sessions & Outputs** panel (or **Settings → Playback & Audio**) to select your active audio output device live without restarting Kikite.
- On Windows, if a `libmpv` `lavfi` equalizer filter fails to initialize on an audio device, Kikite automatically falls back and bypasses the filter so playback continues without stalling.
- Enable **Settings → Appearance → Minimize to system tray** to keep playback running in the system tray when closing the window.
- Enable **Settings → Desktop → Prevent sleep while playing** if your desktop goes to sleep during long listening sessions.

### Discord Rich Presence isn't showing up
- **Desktop IPC:** Make sure the Discord desktop app is running (not just Discord in a web browser) and **Settings → Discord → Discord Rich Presence** is enabled.
- **Mobile / Web / CarPlay / Android Auto:** Local IPC is desktop-only. If you use an **Onzoku** server, enable **Server-Side Discord Presence** in **Onzoku Manager (`/onzoku`) → Discord Presence** so Onzoku broadcasts your status from any device.
- **Cover Art on LAN Servers:** Discord's servers cannot fetch images from private LAN IPs (`192.168.x.x`, `localhost`). Set **Cover art source** to `Server` (which automatically falls back to MusicBrainz + Cover Art Archive for LAN servers) or `MusicBrainz`.

---

## Privacy & Temporary Guest Session Cleanup

### Does Kikite collect telemetry or analytics?
No. Kikite has **zero telemetry, zero analytics, and zero ad/tracking SDKs**. It connects only to the music servers you explicitly configure, a host server you explicitly join via a Listen-Along invite, and local-network Cast receivers when you cast. See [`PRIVACY.md`](../PRIVACY.md) for full details.

### What happens when I leave a Temporary Guest Listen-Along session?
- Temporary Guest Mode authenticates using a **session-scoped `guestToken`** held strictly in memory.
- No server entry or credentials are written to your local database.
- Leaving the session (or closing Kikite) immediately notifies the host server (`/rest/onzoku/sessions/guest/leave`) and discards the `guestToken`.

---

## Diagnostics & Reporting Bugs

If you encounter a bug:
1. Open **Settings → Advanced → App logs** to inspect, filter, and export client logs.
2. For synced lyrics timing issues, run **Settings → Advanced → Check lyrics conformance** while the affected track is playing.
3. Open an issue on [GitHub Issues](https://github.com/Pulsar-DT/kikite/issues) with your platform, Kikite version, server type/version, and relevant log excerpts.
