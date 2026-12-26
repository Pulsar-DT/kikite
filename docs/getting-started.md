# Getting Started with Kikite

Kikite is a cross-platform music player for **[Onzoku](https://github.com/Pulsar-DT/onzoku)**, any **OpenSubsonic / Subsonic** server (such as Navidrome, Gonic, or Subsonic), and standalone **Local Folder(s) Mode** with zero server required. You can also launch Kikite without configuring a server to join a friend's Onzoku Listen-Along session as a temporary guest.

![Kikite Desktop Home](./images/desktop-hero.png)

---

## Supported Platforms & Downloads

Pre-built packages are published on [GitHub Releases](https://github.com/Pulsar-DT/kikite/releases):

| Platform | Package Formats | Highlights |
|---|---|---|
| **Linux** | `.deb`, `.rpm`, `.pkg.tar.zst`, `.AppImage`, `.tar.gz` (`x64` & `arm64`), plus Flatpak, Nix Flake & Denial OS | **Native Wayland + Vulkan + Impeller** runner (zero GTK, zero GLib, zero OpenGL, zero X11), `media_kit` (`libmpv`), `xdg-decoration` live CSD/SSD & transparent titlebars, Wayland SNI system tray, MPRIS2, XDG Portals, IPC v1, 10-band EQ/DSP, dual-deck crossfade. |
| **Windows** | `-setup.exe` / portable `.zip` (`x64`) | `media_kit` audio engine, Win32 DWM frameless/native & transparent titlebars, system tray & mini-player, SMTC artwork/timeline/seek, IPC v1, Discord RPC, 10-band EQ/DSP, dual-deck crossfade. |
| **macOS** | `.dmg` / `.zip` (Apple Silicon) | `media_kit` audio engine, frameless/native & transparent window chrome, system tray & mini-player, IPC v1, Discord RPC, 10-band EQ/DSP, dual-deck crossfade. |
| **Android** | `.apk` (`--split-per-abi`: `arm64` & `armv7`) | `just_audio` + `audio_service`, **Android TV / Google TV / Fire TV** (`LEANBACK_LAUNCHER` & 10-foot D-pad UI), Android Auto (queue persistence & auto-resume), Home Screen Widget, volume-invariant FFT visualizer, 10-band EQ, Chromecast, Local Folders (SAF), Foldables, Shizuku + PackageInstaller updater. |
| **iOS** | `.ipa` (Unsigned) | `just_audio` + `audio_service`, Apple CarPlay, Siri (`INPlayMediaIntent`), Chromecast, `MTAudioProcessingTap` FFT visualizer, Local Folders (Documents). |
| **Web** | `.tar.gz` Static SPA / Docker (`ghcr.io/pulsar-dt/kikite`) | `media_kit` HTML5 playback, Web Audio API 10-band EQ/DSP & volume-invariant `AnalyserNode` visualizer, Web Media Session API, bundled out of the box in `ghcr.io/pulsar-dt/onzoku`. |

---

## Linux Native Wayland + Vulkan + Impeller & Packaging

Kikite on Linux ships as a standalone **native Wayland + Vulkan + Impeller** application — completely free of **GTK**, **GLib**, **OpenGL**, **EGL**, and **X11**. It renders via Flutter Impeller over Vulkan with `linux-dmabuf-v1`, explicit sync (`linux-drm-syncobj-v1`), `wp_presentation` vsync, `wp_fractional_scale_v1`, `zwp_text_input_v3` IME, native `wl_data_device_manager` clipboard & drag-and-drop, XDG Desktop Portals (`FileChooser`, `OpenURI`), Wayland SNI system tray, and `$XDG_RUNTIME_DIR/kikite.instance.sock` single-instance deep links.

### Installing on Linux

- **Debian / Ubuntu (`.deb`):**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.deb
  sudo apt install ./kikite-linux-x64.deb
  ```
- **Fedora / openSUSE / RHEL (`.rpm`):**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.rpm
  sudo dnf install ./kikite-linux-x64.rpm
  ```
- **Arch Linux / CachyOS / EndeavourOS (`.pkg.tar.zst`):**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.pkg.tar.zst
  sudo pacman -U kikite-linux-x64.pkg.tar.zst
  ```
  A local `PKGBUILD` is also maintained in [`linux/packaging/arch/`](../linux/packaging/arch/README.md).
- **Universal `.AppImage`:**
  ```bash
  curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.AppImage
  chmod +x kikite-linux-x64.AppImage
  ./kikite-linux-x64.AppImage
  ```
  *(Swap `x64` for `arm64` on `aarch64` Linux devices for `.deb`, `.rpm`, `.pkg.tar.zst`, `.AppImage`, or `.tar.gz`.)*
- **Flatpak:** Manifest targeting `org.freedesktop.Platform//24.08` (Wayland + Vulkan + PipeWire/PulseAudio) in [`linux/packaging/flatpak/`](../linux/packaging/flatpak/README.md).
- **Nix / NixOS:** Flake packaging for `x86_64-linux` and `aarch64-linux` in [`flake.nix`](../flake.nix).
- **Denial OS:** Dedicated native Wayland + Vulkan pacman packaging with Denial Packages Store (`swcatalog`) metadata in [`linux/packaging/denial/`](../linux/packaging/denial/README.md).

---

## Local Folder(s) Mode (Offline — No Server Required)

Kikite works as a full-featured **standalone offline music player** straight from folders on your device — no OpenSubsonic or Onzoku server needed.

![Kikite Local Folder(s) Mode](./images/local-folders.png)

### Setting Up Local Folders

1. On onboarding (or anytime in **Settings → Local Music** / **Settings → Server & Account**), choose **Local Folders** (or switch between Local Folders and any saved OpenSubsonic/Onzoku server in one click).
2. Add one or more music directories:
   - **Desktop (Linux, macOS, Windows):** Pick folders with the native folder picker or **drag and drop folders** directly into **Settings → Local Music**.
   - **Android:** Select folders via Android's Storage Access Framework (SAF `content://` trees).
   - **iOS:** Add the app's **Kikite Documents** folder directly from **Settings → Local Music**.

### What's Included in Local Folder(s) Mode

- **Pure-Dart Incremental Tag Scanner:** Indexes **20+ audio formats** (`FLAC`, `MP3`, `M4A`, `MP4`, `AAC`, `ALAC`, `OGG`/`OGA`, `OPUS`, `WAV`, `AIFF`/`AIF`/`AIFC`, `APE`, `WV`, `WMA`, `WebM`, `MKA`, `CAF`, `DSF`, `DFF`) with smart filename/folder fallback when tags are missing.
- **Cover Art & ReplayGain:** Extracts embedded artwork and folder artwork (`cover`, `folder`, `front`, `album`, `artwork`, `albumart` in `.jpg`/`.png`/`.webp`) plus ReplayGain track/album tags for automatic loudness normalization.
- **M3U / M3U8 Playlists:** Import existing `.m3u` / `.m3u8` playlists (preserving `#PLAYLIST:` titles, `file://` URIs, and relative paths) and export local playlists as Extended M3U8.
- **Embedded & Sidecar Lyrics + Editing:** Automatically reads embedded lyrics and adjacent sidecar files (`.lyricsfile.yaml`, `.lrc`, `.elrc`, `.srt`, `.vtt`, `.ttml`, `.txt`), and lets you author or edit synced lyrics directly in the [Synced Lyrics Editor](./lyrics-metadata-and-uploads.md#built-in-synced-lyrics-editor) with atomic sidecar `.lrc` / `.lyricsfile.yaml` saves.
- **Full Player Feature Set:** Albums, Artists, Songs, Genres, Decades, Folders browsing, instant search, 10-band EQ/DSP, dual-deck crossfade, volume-invariant visualizers, and Desktop IPC v1 all work seamlessly offline.

---

## Connecting to a Server

1. Launch Kikite and connect on onboarding (or in **Settings → Server & Account**):
   - **LAN mDNS Server Auto-Discovery:** Kikite automatically scans your local network via mDNS and lists discovered OpenSubsonic/Onzoku servers right on the connect screen so you can pick your server in one tap without typing IP addresses.
   - **QR Login Import:** Scan or import a QR login payload on the server connect screen to pre-fill server URL and credentials instantly.
   - **Manual Entry:** Enter your **Server URL** (e.g., `https://music.example.com` or `http://192.168.1.50:4533`) and **Username & Password** (or an **Onzoku API Key**), stored using platform-native `SecureCredentialStore`. Onzoku connections authenticate cleanly using `Authorization: Bearer` headers.
2. Kikite automatically probes **OpenSubsonic extensions** (`formPost`, `songLyrics`, `songLyrics v2`, `sonicSimilarity`, `indexBasedQueue`, `playbackReport`, `transcodeOffset`) and detects **Onzoku** servers automatically.
3. On **Onzoku**, Kikite unlocks the dedicated **[Onzoku Manager (`/onzoku`)](./lyrics-metadata-and-uploads.md#onzoku-manager-onzoku-uploads--server-admin)** workspace, real-time **SSE user events (`UserEventsClient`)**, Shared/Federated Listen-Along sessions, QR pairing, synced per-user preferences, Server-Side Discord Presence, uploads, Picard-style MusicBrainz tagging, 96-dim Sonic Analysis / Sonic Mix / Acoustic Radio / Acoustic Bridge, collaborative playlists, and Server Admin controls.

### Auth-Expired Banner & Automatic Reconnect Revalidation

- **Actionable Auth-Expired Banner:** If a saved token, API key, or password expires or is revoked, Kikite surfaces a clear, actionable **auth-expired banner** with a one-tap re-authenticate prompt instead of failing silently.
- **Automatic SWR Cache Revalidation & Offline Mutation Outbox:** When connectivity transitions from offline back to online, Kikite automatically revalidates stale-while-revalidate (SWR) caches and flushes your durable **Offline Mutation Queue** (stars, ratings, playlist edits, and scrobbles — inspectable in the **Outbox** UI).

### Multi-Server & Local Switching

Add multiple OpenSubsonic/Onzoku servers alongside **Local Folder(s) Mode** in **Settings → Server & Account** and switch at any time. Caches and library tables are strictly namespaced per server ID so switching never mixes metadata.

---

## Temporary Guest Listen-Along (No Server Required)

If a friend invites you to an Onzoku Listen-Along session and you do **not** have an Onzoku account or server configured:

1. On onboarding (or **Add Server**), click **Join a Listen-Along as Guest** — or open a deep link such as `kikite://session/<CODE>?server=https://host.example.com`.
2. Enter the **Host Server URL**, **Session Join Code**, and a **Display Name**.
3. Kikite authenticates with a **session-scoped `guestToken`** kept strictly in memory (nothing saved to disk) and discards it cleanly when you leave or close the app.

See [Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md) for the full join flow and precision sync details.

---

## Android TV / Google TV / Fire TV & 10-Foot TV Mode

Kikite includes a dedicated **10-foot Leanback interface** built for **Android TV, Google TV, and Fire TV** remotes — and toggleable on any desktop, tablet, mobile, or web device.

![Kikite 10-Foot Android TV Mode](./images/tv-mode.png)

### Activation & Toggle

- **Automatic on TV Hardware:** On Android, Kikite automatically detects TV devices (`UiModeManager.UI_MODE_TYPE_TELEVISION` / `PackageManager.FEATURE_LEANBACK`) and launches directly into the 10-foot UI with a `LEANBACK_LAUNCHER` entry and TV banner, tuned cleanly for 1080p & 4K living-room displays.
- **Manual Toggle on Any Platform:** Open **Settings → Appearance → TV / 10-Foot Mode** (`Auto`, `On`, or `Off`), and return to standard mode anytime via **TV Settings → Exit TV Mode**.

### 10-Foot Interface, Ambient Karaoke Screensaver & QR Pairing

- **Collapsible D-Pad Navigation Rail:** Navigate **Home**, **Library** (Albums, Artists, Playlists, Favorites), **Search**, **Now Playing**, **Pair TV**, and **Settings** smoothly with a remote.
- **Zero-Typing QR & Code TV Pairing (Onzoku):**
  1. On a fresh TV launch (or **Pair TV** / **TV Settings → Pair New Server**), enter your Onzoku server URL to display a scannable QR code (`https://<server>/pair/<CODE>`) and 6-character code (`XXX-XXX`, valid 10 minutes).
  2. Scan with your phone (`kikite://pair/<CODE>?server=...` or `/pair/<CODE>` web handoff) — or open **Settings → Server & Account → Pair a TV / Device** in any signed-in Kikite client.
  3. Once approved, the TV receives a personal per-device API key automatically with zero remote typing. **Manual Login** remains available for any OpenSubsonic server.
- **Ambient Karaoke Screensaver & OLED Protection:** Configure **Screensaver Delay** (`Off`, `15s`, `20s`, `30s`, `60s`; default `20s`) in **TV Settings** to hide transport chrome into an ambient synced-lyrics karaoke backdrop during playback, paired with **OLED Burn-In Pixel Shift** to gently drift elements while idle.
- **Always-Ready TV Target Session:** Enabled by default in **TV Settings**, automatically advertising a solo Onzoku Listen-Along target so phones can hand off playback straight to your TV.

---

## Desktop Window Chrome, Mini-Player & 4K / HiDPI Scaling

### Frameless Custom Titlebar (Main, Settings & Onzoku Manager)

On **Linux, macOS, and Windows**, Kikite provides a flush, Fitts'-law custom frameless window titlebar across the main app, **Settings**, and **Onzoku Manager** screens, with drag-to-move, double-click to maximize, and smooth edge resizing:

- Toggle between custom frameless and native OS decorations in **Settings → Appearance → Custom window titlebar (frameless)**.
- On Linux Wayland, Kikite supports live `xdg-decoration-unstable-v1` CSD/SSD toggling, frame-paced Vulkan resizing, and a narrow edge resize border that keeps scrollbars easy to grab.
- **Window Transparency & System Tray:** Enable **Transparent window** with an adjustable **Window opacity** slider (`20%`–`95%`) and **Minimize to system tray** (with native Wayland SNI tray support on Linux) in **Settings → Appearance**. When minimized or backgrounded, Kikite's lifecycle-aware **background power mode** suspends visualizers and relaxes timers while keeping audio playing smoothly.
- **Compact Desktop Mini-Player Surface:** Pop out into a dedicated compact desktop mini-player (**~340×480**, or shrink down to an **ultra-compact 300×180 strip**) with an **always-on-top pin** toggle and an integrated **Up Next** drawer.
- **Desktop Drag-and-Drop:** Drag tracks and albums directly from library views or search onto the **docked Queue** or **sidebar playlists** to queue or file tracks quickly.
- **Swipe-Down Collapsible Mini-Player (Mobile):** Swipe down on the bottom mini-player to dismiss/collapse playback silently, and when the queue empties, the mini-player collapses automatically to reclaim screen space.

### Responsive 4K / HiDPI `AppScale`

Kikite automatically scales UI typography, spacing, and controls on high-resolution displays:

- Displays `<= 1280px` wide remain at `1.0×`.
- Scales smoothly up to `1.15×` at `1920px` (1080p), `1.30×` at `2560px` (1440p), and up to `1.55×` on 4K (`3840px+`) displays.
- Dedicated breakpoints also adapt the shell for ultra-narrow cover screens (`< 340dp`), foldable **Book** and **Tabletop / Flex** modes (`MediaQuery.displayFeaturesOf`), and ultra-wide monitors (`>= 1920dp`).

---

## Essential Desktop Keyboard Shortcuts

Press `?` anywhere on desktop to view the shortcuts overlay, or `Ctrl+K` / `Cmd+K` to open the **Command Palette** for instant fuzzy search, Acoustic Bridge, Equalizer, and navigation.

| Shortcut | Action |
|---|---|
| `Ctrl+K` / `Cmd+K` | Open Command Palette |
| `?` | Show Keyboard Shortcuts Overlay |
| `Space` | Play / Pause |
| `←` / `→` | Seek Backward / Forward |
| `Shift+←` / `Shift+→` | Previous / Next Track |
| `↑` / `↓` | Volume Up / Down |
| `M` | Mute / Unmute |
| `F` | Toggle Expanded Now Playing |

---

## Next Steps

- Customize your Now Playing screen in [Player Layouts & Visual Editor](./player-layouts-and-editor.md)
- Tune 10-band EQ/DSP, caching, and volume-invariant visualizers in [Audio Visualizer & Playback](./audio-visualizer-and-playback.md)
- Set up Listen-Along sessions and Discord Rich Presence in [Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md)
- Connect status bars, OBS overlays, or scripts via [Desktop IPC Protocol (v1)](./ipc.md)
