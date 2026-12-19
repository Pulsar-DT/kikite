# Getting Started with Kikite

Kikite is a cross-platform music player for **Onzoku** and any **OpenSubsonic / Subsonic** server (such as Navidrome, Gonic, or Subsonic). You can also launch Kikite without configuring a server at all to join a friend's Onzoku Listen-Along session as a temporary guest.

![Kikite Desktop Home](./images/desktop-hero.png)

---

## Supported Platforms & Downloads

Pre-built packages are published on [GitHub Releases](https://github.com/Pulsar-DT/kikite/releases):

| Platform | Package Format | Highlights |
|---|---|---|
| **Android** | `.apk` (`--split-per-abi`: `arm64` & `armv7`) | `just_audio` + `audio_service`, **Android TV / Google TV / Fire TV** (`LEANBACK_LAUNCHER` & 10-foot D-pad UI), Android Auto (with queue persistence & auto-resume), Now Playing home screen widget, 10-band EQ, Chromecast, foldable Book/Tabletop modes, Shizuku + PackageInstaller self-updater. |
| **iOS** | `.ipa` | `just_audio` + `audio_service`, Apple CarPlay, Siri (`INPlayMediaIntent`), Chromecast, `MTAudioProcessingTap` FFT visualizer. |
| **macOS** | `.dmg` (Apple Silicon) | `media_kit` audio engine, frameless/native & transparent window chrome, system tray & mini-player, Discord Rich Presence, 10-band EQ, dual-deck crossfade. |
| **Windows** | `-setup.exe` / portable `.zip` | `media_kit` audio engine, Win32 DWM frameless/native & transparent titlebar, system tray & mini-player, SMTC artwork/timeline/seek, Discord Rich Presence, 10-band EQ, dual-deck crossfade. |
| **Linux** | `.AppImage` / `.tar.gz` (`x86_64` & `arm64`) | `media_kit` (`libmpv`), Wayland & X11 CSD/native & transparent titlebar switching, system tray & mini-player, MPRIS media keys, `.desktop` deep-link installer, 10-band EQ, dual-deck crossfade. |
| **Web** | Static SPA / Docker | `media_kit` web playback, Web Audio API `AnalyserNode` visualizer, Web Media Session API, bundled out of the box in `ghcr.io/pulsar-dt/onzoku`. |

---

## Connecting to a Server

1. Launch Kikite. On first launch, you are greeted with the onboarding / server setup screen.
2. Enter your server details:
   - **Server URL:** e.g., `https://music.example.com` or `http://192.168.1.50:4533`
   - **Username & Password** (or an **Onzoku API Key** if connecting via API key), persisted via platform-native `SecureCredentialStore`.
3. Kikite automatically probes the server for **OpenSubsonic extensions** (`formPost`, `songLyrics`, `songLyrics v2`, `sonicSimilarity`, `indexBasedQueue`, `playbackReport`, `transcodeOffset`) and detects whether the server is **Onzoku**.
4. When connected to **Onzoku**, Kikite unlocks the dedicated **[Onzoku Manager (`/onzoku`)](./lyrics-metadata-and-uploads.md)** workspace and extra capabilities automatically:
   - Server-managed transcode profiles & **Server admin → Transcoding** cache controls
   - Shared & Federated Listen-Along sessions with QR invites
   - Synced per-user appearance/layout preferences
   - Server-side Discord Gateway presence
   - Streaming uploads, in-app tag editor, visual Beets tagger, 96-dim Sonic Analyzer & Acoustic Bridge, and Server Admin dashboard

### Multi-Server Switching

You can add multiple servers in **Settings → Server** and switch between them at any time. Caches and library data are strictly namespaced per server ID so switching servers never mixes metadata.

---

## Temporary Guest Listen-Along (No Server Required)

If a friend invites you to an Onzoku Listen-Along session and you do **not** have an Onzoku account or server configured:

1. On the onboarding screen (or the **Add Server** screen), click **Join a Listen-Along as Guest**.
   - Alternatively, click a deep link such as `kikite://session/<CODE>?server=https://host.example.com` or paste the invite link / join code directly into the dialog.
2. Enter the **Host Server URL**, the **Session Join Code**, and a **Display Name** (defaults to your last guest name or device name).
3. Kikite authenticates using a **session-scoped `guestToken`** kept strictly in memory — no server record is saved to disk, and no permanent account is created.
4. When you leave the session (or close the app), the temporary `guestToken` is discarded cleanly.

See [Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md) for the full join decision tree and sync details.

---

## Android TV / Google TV / Fire TV & 10-Foot TV Mode

Kikite includes a dedicated **10-foot Leanback interface** built for **Android TV, Google TV, and Fire TV** remotes — and toggleable on any desktop, tablet, mobile, or web device.

### Activation & Toggle

- **Automatic on TV Hardware:** On Android, Kikite automatically detects television devices (`UiModeManager.UI_MODE_TYPE_TELEVISION` or `PackageManager.FEATURE_LEANBACK`) and launches directly into the 10-foot UI with a `LEANBACK_LAUNCHER` entry and TV banner.
- **Manual Toggle on Any Platform:** Open **Settings → Appearance → TV / 10-Foot Mode** and choose **`Auto`** (default), **`On`**, or **`Off`**. You can exit back to the standard interface at any time from **TV Settings → Exit TV Mode**.

### 10-Foot Interface & Controls

- **Collapsible D-Pad Navigation Rail:** Switch cleanly between **Home**, **Library** (Albums, Artists, Playlists, Favorites with drill-down), **Search**, **Now Playing**, **Pair TV**, and **Settings**.
- **Zero-Typing QR & Code TV Pairing (Onzoku):**
  1. On a fresh TV launch (or via **Pair TV** / **TV Settings → Pair New Server**), enter your Onzoku server URL to display a scannable QR code (`https://<server>/pair/<CODE>`) and a 6-character code (`XXX-XXX`, valid for 10 minutes).
  2. Scan the QR code with your phone (opening `kikite://pair/<CODE>?server=...` or the `/pair/<CODE>` web handoff page) — or open **Settings → Server & Account → Pair a TV / Device** in an already signed-in Kikite client and enter the code.
  3. Once approved, Kikite receives a dedicated per-device API key automatically without typing passwords on a TV remote. A **Manual Login** option remains available for any OpenSubsonic/Subsonic server.
- **Now Playing Screensaver & OLED Protection:** In **TV Settings**, configure **Screensaver Delay** (`Off`, `15s`, `20s`, `30s`, `60s`; default `20s`) to fade transport controls during playback, and **OLED Burn-In Pixel Shift** to gently drift Now Playing elements while the screensaver is active.
- **Always-Ready TV Target Session:** Enabled by default in **TV Settings**, automatically advertising a solo Onzoku Listen-Along session so phones can hand off playback directly to the TV.

---

## Desktop Window Chrome & 4K / HiDPI Scaling

### Frameless Custom Titlebar vs. Native Titlebar

On **Linux, macOS, and Windows**, Kikite includes a flush, Fitts'-law custom window titlebar with drag-to-move, double-click to maximize, and edge resizing.

- To switch between the custom frameless titlebar and your operating system's native titlebar, go to **Settings → Appearance → Custom window titlebar (frameless)**.
- On Linux Wayland, CSD/native titlebar toggling and edge resize are supported cleanly; restart Kikite if prompted to apply a titlebar style change.
- **Window Transparency & System Tray:** In **Settings → Appearance**, enable **Transparent window** (with an adjustable **Window opacity** slider from `20%` to `95%`) or **Minimize to system tray** to keep playback running from the tray alongside the always-on-top **Mini-Player** mode.

### Responsive 4K / HiDPI `AppScale`

Kikite automatically scales its UI typography, spacing, and controls on high-resolution displays using viewport-responsive `AppScale`:

- Displays `<= 1280px` wide remain at `1.0×` scale.
- Scales smoothly up to `1.15×` at `1920px` (1080p), `1.30×` at `2560px` (1440p), and up to `1.55×` on 4K (`3840px+`) monitors.
- Dedicated responsive breakpoints also adapt the shell for ultra-narrow cover screens (`< 340dp`), foldable **Book** and **Tabletop / Flex** modes (`MediaQuery.displayFeaturesOf`), and ultra-wide monitors (`>= 1920dp`).

---

## Essential Desktop Keyboard Shortcuts

Press `?` anywhere on desktop to view the shortcuts overlay, or `Ctrl+K` / `Cmd+K` to open the **Command Palette** for instant fuzzy search and navigation.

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
- Tune audio quality, caching, and the 7-style visualizer in [Audio Visualizer & Playback](./audio-visualizer-and-playback.md)
- Set up Listen-Along sessions and Discord Rich Presence in [Listen-Along & Discord RPC](./listen-along-and-discord-rpc.md)
