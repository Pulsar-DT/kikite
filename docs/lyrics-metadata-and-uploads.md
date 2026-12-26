# Lyrics, Metadata, Tagging & Uploads

Kikite pairs karaoke-style synced lyrics and a multi-format Lyrics Editor with a Picard-style MusicBrainz Tagger, streaming folder/archive uploads, and full automotive/desktop media integrations.

![Synced Lyrics Editor](./images/lyrics-editor.png)

---

## Synced Lyrics & Built-In Lyrics Editor

### Plain, Line-Synced & Word-Synced Lyrics
- Supports **Plain**, **LRC (Line-Synced)**, and **TTML / `.lyricsfile.yaml` / OpenSubsonic `songLyrics v2` (Word-Synced / Karaoke)** lyrics with monotonic microsecond timing and agent/vocalist role support.
- **Upcoming Track Pre-Loading:** Automatically pre-loads lyrics for upcoming tracks in your queue so lyrics appear instantaneously when the next track starts.
- **Sync-Kind Badges & Inline Re-Fetch:** Displays whether lyrics are plain, line-synced, or word-synced, with an inline two-tap **Re-fetch** button to pull fresh lyrics from your configured providers.
- **Local Folder(s) Mode Sidecars:** Automatically reads embedded tags and adjacent sidecar files (`.lyricsfile.yaml`, `.lrc`, `.elrc`, `.srt`, `.vtt`, `.ttml`, `.txt`).
- **Per-User Provider Rankings (Onzoku):** Rank and toggle lyrics providers in **Onzoku Manager (`/onzoku`) → Lyrics & Sync**.
- **Lyrics Conformance Diagnostics:** Validate structured lyrics and cue offsets for the active track in **Settings → Advanced → Check lyrics conformance**.

### Built-In Synced Lyrics Editor
Open the **Lyrics Editor** directly from the lyrics view on **Onzoku servers** or in **Local Folder(s) Mode**:

- **Author & Retime:** Edit **Plain**, **Line-Synced**, and **Word-Synced** lyrics, tap-sync lines live against playback, and adjust **per-track static timing offsets**.
- **Drag-and-Drop Multi-Format Import:** Drop files straight onto the editor (or use the file picker) to import:
  - **`.lrc`** (Standard LRC)
  - **`.elrc`** (Enhanced LRC with inline `<mm:ss.xx>` word timestamps)
  - **`.srt`** (SubRip subtitles)
  - **`.vtt`** (WebVTT subtitles)
  - **`.ttml` / `.xml`** (Timed Text Markup Language)
  - **`.ass` / `.ssa`** (SubStation Alpha)
  - **`.lyricsfile.yaml` / `.yml`** (Onzoku word-synced YAML)
  - **`.txt`** (Plain text)
  Automatically handles UTF-8 / UTF-16 LE / UTF-16 BE BOMs and Latin-1 fallback while preserving line and word timestamps.
- **Multi-Format Export & Copy:** Export or copy **Plain text**, **tagged `.lrc`** (with `[ti:]`, `[ar:]`, `[al:]`, `[length:]` headers), and **word-synced `.lyricsfile.yaml`**.
- **Direct LRCLIB Publishing:** Publish plain, line-synced, or word-synced lyrics directly to **`lrclib.net`** (`POST /api/publish`) — Kikite requests a challenge, solves the proof-of-work nonce in a background isolate, and submits without blocking the UI.
- **Session-Safe Editing:** Editing lyrics while listening (including during Listen-Along sessions) isolates your editor state so track/session refreshes never wipe unsaved edits.
- **Where Edits Save:** Saves directly to your **Onzoku** server when connected, or atomically writes `<track>.lrc` (and `<track>.lyricsfile.yaml` when word-synced) sidecar files next to your audio file in **Local Folder(s) Mode**.

### Per-Layout Lyrics Modules
In the [Visual Layout Editor](./player-layouts-and-editor.md), the `lyrics` module supports:
- **Display Styles:** `scrolling` (full synced list), `spotlight` (focused active line), or `caption` (compact overlay).
- **Formatting:** Left/center/right alignment, text scale (`0.7×`–`1.5×`), karaoke word-sync toggle, and top/bottom edge fade.
- **Tap Action:** Tap a line to `seek` to that lyric timestamp, or set `open_lyrics` to jump into a dedicated `_Lyrics` sub-layout.

---

## Picard-Style Tagging & MusicBrainz Integration

![Streaming Folder Uploads and Picard-Style MusicBrainz Tagger](./images/tagger-uploads.png)

Inside **Onzoku Manager (`/onzoku`) → Tagging & Beets**, Kikite provides a full **MusicBrainz Picard–inspired tagging workflow**:

- **Visual Candidate Picker & Per-Track Diffs:** Inspect Beets / MusicBrainz release candidates side-by-side with clear field-by-field diffs (title, artist, album, track/disc numbers, year, MBIDs) before committing changes to disk.
- **Search & MBID Lookup Dialog:** Search MusicBrainz directly from the tagger queue or paste a specific Release or Recording MBID to match obscure editions, compilations, or singles.
- **Browser `[Tagger]` `tport` Loopback Listener:** Runs a Picard-compatible local HTTP listener (`127.0.0.1:8000` by default, configurable port) handling `/openalbum`, `/openrelease`, `/opennat`, and `/openrecording`. When browsing `musicbrainz.org`, clicking the green **`[Tagger]`** button sends that release or recording directly into Kikite's active tagger item.
- **Always-POST MusicBrainz Release & Recording Seeding:** If an album or track isn't on MusicBrainz yet, seed it in one click:
  - **Add Release (`/release/add`):** Pre-fills release title, artist credits, disc/track lists, durations, and dates via Picard-parity auto-submitting `POST` form.
  - **Add Standalone Recording (`/recording/create`):** Pre-fills single-track title, artist credit, and `M:SS` length via `POST`.
  - Automatically appends `?tport=<port>` to the form action query string when the local listener is active so you can click `[Tagger]` right after submitting.
- **1-Click MetaBrainz OAuth2 Account Login (PKCE):** Sign in to your MusicBrainz / MetaBrainz account directly in **Tagging & Beets** using RFC 7636 PKCE (`S256`) with automatic loopback `/auth` callback capture (requesting Picard's standard `profile`, `musicbrainz:tag`, `musicbrainz:rating`, `musicbrainz:collection`, `musicbrainz:submit_isrc`, and `musicbrainz:submit_barcode` scopes, with secure refresh-token storage and optional custom OAuth Client ID/Secret override).

---

## Onzoku Manager (`/onzoku`), Uploads & Server Admin

When connected to an **Onzoku** server, open **Onzoku Manager (`/onzoku`)** (with full frameless desktop titlebar chrome) to access every Onzoku-exclusive tool in one workspace:

- **Uploads & Ingest (Overhauled Manage Uploads View):** Stream **single files**, **entire folders** (preserving relative paths plus `cover.jpg` and `.lrc` sidecars), or **`.zip` / `.tar.*` archives** directly from disk with live progress, cancellation, and Beets album batching. The redesigned **Manage Uploads** view also surfaces live **Beets Tagging Queue** status alongside your **Music Libraries** with one-click **Scan**, **Force Rescan**, and **Browse** actions.
- **Tagging & Beets:** Visual Picard-style MusicBrainz Tagger, per-library MusicBrainz enrichment with live progress, Beets re-tagging, `tport` browser listener, release/recording seeding, and MetaBrainz OAuth2 login.
- **Sonic Analysis:** Inspect library acoustic coverage (96-dim embeddings, mood, BPM, energy, brightness) and start/monitor Sonic analysis runs.
- **Lyrics & Sync:** Configure provider priority rankings, inspect lookup traces, and launch the synced lyrics editor.
- **Integrations & Multi-Target Scrobbling:** Manage **ListenBrainz-compatible multi-target scrobbling** (e.g., ListenBrainz, Maloja, Koito, and custom ListenBrainz-compatible endpoints) and **MusicBrainz** enrichment.
- **Discord Presence:** Configure **Server-Side Discord Gateway Presence** (token or QR login).
- **API Keys & Real-Time SSE Events:** Generate and revoke personal Onzoku API keys (`Authorization: Bearer` header auth) and receive live cross-device library, playlist, and job updates via `UserEventsClient` (SSE).

### In-App Song, Album & Artist Tag Editor
Open the context menu on any track, album, or artist on Onzoku to edit embedded metadata tags directly inside Kikite without launching an external tagger.

### Server Admin (`Settings → Server & Account → Server admin`)
Server administrators (`PermAdmin`) also get dedicated **Server admin** controls for user management, invite/reset links, runtime settings, logs, library management, and **Server admin → Transcoding** (live transcode cache file count, disk size, and **Clear Cache**).

---

## Library Browsing, Acoustic Bridge, Smart Playlists & Stats

- **Full-Catalog Library Tabs (`Genres`, `Decades`, `Folders`):** Browse your full catalog with sorting/filtering across Albums, Artists, Songs, **Genres**, **Decades**, and **Folders** (`getMusicFolders` / `getIndexes` / `getMusicDirectory` — supported on OpenSubsonic/Onzoku servers and in **Local Folder(s) Mode**).
- **Multi-Select Bulk Track Actions:** Enter multi-select mode in track lists (with range selection via `Shift+Click` on desktop) to bulk **Play**, **Queue**, **Add to Playlist**, **Download**, or **Star** selected tracks.
- **Full Artist Discography:** Browse complete artist pages with **Top Songs**, **Play**, and **Shuffle** across the artist's full discography.
- **Acoustic Bridge (Sonic Path), Sonic Mix & Acoustic Radio:** Build smooth acoustic transition queues and saveable playlists between any two tracks using **Build Acoustic Bridge…** (available from track menus, player actions, and the `Ctrl+K` Command Palette), generate **Sonic Mix** collections, or launch endless **Acoustic Radio** similarity streams.
- **Enhanced Smart Playlists, Freeze Smart Playlist & Collaborative Playlists:** Create and edit dynamic rule-based smart playlists with expanded metadata/audio rules, nested AND/OR rule groups, live **Smart Playlist Preview** (`totalCount` + sample tracks), and one-click **Freeze Smart Playlist** to snapshot dynamic results into a static playlist. Share playlists with **collaborative roles (`viewer` / `editor`)** and **conflict-safe playlist patching**, plus **`.m3u` / `.m3u8` playlist import & export** (in both server and Local Folder modes).
- **Unified Search (with Offline Fallback), Command Palette & Stats:** Search seamlessly across Songs, Albums, Artists, **Playlists**, and **Genres** — automatically falling back to your local offline/downloaded library whenever your server is unreachable. Use `Ctrl+K` / `Cmd+K` for quick navigation, Acoustic Bridge, and Equalizer shortcuts; right-click desktop search results for Quick Action Menus and inline queue/radio buttons; and inspect **Top Genres** alongside listening hours, top artists/albums/tracks, and daily trends in **Stats**.

---

## Automotive, Widgets, Voice & Desktop Media Integrations

![Kikite Mobile Home, Album Detail and Queue](./images/mobile-shell.png)

- **Android Auto & Apple CarPlay:** Glanceable in-car browsing for **Now Playing**, live **"Up Next"** queue, **Quick Picks**, **Playlists**, **Genres**, **Internet Radio**, **Podcasts**, **Offline Downloads**, and **Library**, with Android Auto local queue persistence and auto-resume.
- **Android Now Playing Home Screen Widget:** Native home screen widget (`KikiteMediaWidgetProvider`) showing album art, track metadata, and Play/Pause/Previous/Next controls.
- **Siri Voice Playback (iOS):** Native `INPlayMediaIntent` integration lets you ask Siri to play tracks, albums, artists, or playlists from your library.
- **Desktop IPC v1 & `kikite-integrations`:** Uniform cross-platform HTTP/JSON + SSE (+ Unix socket) IPC server powering first-party integrations for **Waybar, Polybar, Hyprland, KDE Plasma, Denial, SketchyBar, macOS MenuBar, Windows, OBS, `kikite-ctl`, and the Go SDK** — see [Desktop IPC Protocol](./ipc.md).
- **MPRIS (Linux):** Native D-Bus MPRIS2 integration for desktop media keys, playback speed, panel widgets, and lock screens.
- **SMTC (Windows):** Native Windows System Media Transport Controls with album artwork, timeline duration/position, seek scrubbing, and hardware media keys.
- **Web Media Session API:** Lock-screen and browser media controls when running Kikite Web.
