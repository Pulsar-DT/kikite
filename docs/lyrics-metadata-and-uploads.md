# Lyrics, Metadata, Uploads & System Integrations

Kikite goes beyond playback with karaoke-style synced lyrics, a built-in lyrics authoring tool, in-app tag editing, streaming folder/archive uploads, and native automotive/desktop media integrations.

![Synced Lyrics Editor](./images/lyrics-editor.png)

---

## Synced Lyrics & Built-In Lyrics Editor

### Plain, Line-Synced & Word-Synced Lyrics
- Supports **Plain**, **LRC (Line-Synced)**, and **TTML / OpenSubsonic `songLyrics v2` (Word-Synced / Karaoke)** lyrics with monotonic microsecond timing and agent/vocalist role support.
- **Upcoming Track Pre-Loading:** Automatically pre-loads lyrics for upcoming tracks in your queue so lyrics appear instantaneously when the next track begins.
- **Sync-Kind Badges & Inline Re-Fetch:** Displays whether lyrics are plain, line-synced, or word-synced, with an inline two-tap **Re-fetch** button to pull fresh lyrics from your configured providers.
- **Per-User Provider Rankings (Onzoku):** Rank and toggle lyrics providers in **Onzoku Manager (`/onzoku`) → Lyrics & Sync**.
- **Lyrics Conformance Diagnostics:** Validate structured lyrics and cue offsets for the currently playing track in **Settings → Advanced → Check lyrics conformance**.

### Built-In Synced Lyrics Editor
Open the **Lyrics Editor** directly from the lyrics view on Onzoku servers to:
- Author or edit **Plain**, **Line-Synced**, and **Word-Synced** lyrics.
- Adjust **per-track static timing offsets** if lyrics run slightly early or late.
- Save edits directly back to your Onzoku server.

### Per-Layout Lyrics Modules
In the [Visual Layout Editor](./player-layouts-and-editor.md), the `lyrics` module supports:
- **Display Styles:** `scrolling` (full synced list), `spotlight` (focused active line), or `caption` (compact overlay).
- **Formatting:** Left/center/right alignment, text scale (`0.7×`–`1.5×`), karaoke word-sync toggle, and top/bottom edge fade.
- **Tap Action:** Tap a line to `seek` to that lyric timestamp, or set `open_lyrics` to jump into a dedicated `_Lyrics` sub-layout.

---

## Onzoku Manager (`/onzoku`), Inline Tag Editor & Uploads

![Streaming Folder Uploads and Visual Beets Tagger](./images/tagger-uploads.png)

When connected to an **Onzoku** server, open **Onzoku Manager (`/onzoku`)** (from navigation or Settings) to access all Onzoku-exclusive tools in one dedicated workspace:
- **Uploads & Ingest:** Stream **single files**, **entire folders** (preserving relative paths plus `cover.jpg` and `.lrc` sidecars), or **`.zip` / `.tar.*` archives** directly from disk with live progress, cancellation, and Beets album batching.
- **Tagging & Beets:** Run per-library **MusicBrainz enrichment** with live progress, trigger **Beets re-tagging** on existing tracks, or review matches in the **Visual Beets MusicBrainz Tagger** with per-track tag diffs.
- **Sonic Analysis:** Inspect library acoustic coverage (96-dim embeddings, mood, BPM, energy, brightness) and start/monitor Sonic analysis runs.
- **Lyrics & Sync:** Configure provider priority rankings, inspect lookup traces, and launch the synced lyrics editor.
- **Integrations:** Manage **ListenBrainz** scrobbling/feedback sync and **MusicBrainz** enrichment.
- **Discord Presence:** Configure **Server-Side Discord Gateway Presence** (token or QR login).
- **API Keys:** Generate and revoke personal Onzoku API keys.

### In-App Song, Album & Artist Tag Editor
Open the context menu on any track, album, or artist to edit embedded metadata tags directly inside Kikite without an external desktop tagger.

### Server Admin (`Settings → Server & Account → Server admin`)
Server administrators (`PermAdmin`) also get dedicated **Server admin** controls for user management, invite/reset links, runtime settings, logs, library management, and **Server admin → Transcoding** (live transcode cache file count, disk size, and **Clear Cache**).

---

## Library Browsing, Acoustic Bridge, Smart Playlists & Stats

- **Full-Catalog Library Tabs (`Genres`, `Decades`, `Folders`):** Browse your full catalog with sorting/filtering across Albums, Artists, Songs, **Genres**, **Decades**, and **Folders** (`getMusicFolders` / `getIndexes` / `getMusicDirectory`).
- **Multi-Select Bulk Track Actions:** Enter multi-select mode in track lists (with range selection via `Shift+Click` on desktop) to bulk **Play**, **Queue**, **Add to Playlist**, **Download**, or **Star** selected tracks.
- **Full Artist Discography:** Browse complete artist pages with **Top Songs**, **Play**, and **Shuffle** across the artist's full discography.
- **Acoustic Bridge (Sonic Path) & Instant Mix:** Build smooth acoustic transition queues and saveable playlists between any two tracks using **Build Acoustic Bridge…** (available from track menus, player actions, and the `Ctrl+K` Command Palette), or seed endless similarity radio mixes.
- **Enhanced Smart Playlists & M3U8 Import/Export:** Create and edit dynamic rule-based smart playlists with expanded metadata/audio rules, nested AND/OR rule groups, and live **Smart Playlist Preview** (`totalCount` + sample tracks), plus **`.m3u8` playlist import & export**.
- **Command Palette, Search & Stats:** Use `Ctrl+K` / `Cmd+K` for quick navigation, Acoustic Bridge, and Equalizer shortcuts; right-click desktop search results for Quick Action Menus and inline queue/radio buttons; and inspect **Top Genres** alongside listening hours, top artists/albums/tracks, and daily trends in **Stats**.

---

## Automotive, Widgets, Voice & Desktop Media Integrations

![Kikite Mobile Home, Album Detail and Queue](./images/mobile-shell.png)

- **Android Auto & Apple CarPlay:** Glanceable in-car browsing for **Now Playing**, **Quick Picks**, **Playlists**, **Offline Downloads**, and **Library**, with Android Auto local queue persistence and auto-resume.
- **Android Now Playing Home Screen Widget:** Native home screen widget (`KikiteMediaWidgetProvider`) showing album art, track metadata, and Play/Pause/Previous/Next controls.
- **Siri Voice Playback (iOS):** Native `INPlayMediaIntent` integration lets you ask Siri to play tracks, albums, artists, or playlists from your library.
- **MPRIS (Linux):** Native D-Bus MPRIS2 integration for desktop media keys, playback speed, panel widgets, and lock screens.
- **SMTC (Windows):** Native Windows System Media Transport Controls with album artwork, timeline duration/position, seek scrubbing, and hardware media keys.
- **Web Media Session API:** Lock-screen and browser media controls when running Kikite Web.
