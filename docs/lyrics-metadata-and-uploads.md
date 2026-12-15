# Lyrics, Metadata, Uploads & System Integrations

Kikite goes beyond playback with karaoke-style synced lyrics, a built-in lyrics authoring tool, in-app tag editing, streaming folder/archive uploads, and native automotive/desktop media integrations.

![Synced Lyrics Editor](./images/lyrics-editor.png)

---

## Synced Lyrics & Built-In Lyrics Editor

### Plain, Line-Synced & Word-Synced Lyrics
- Supports **Plain**, **LRC (Line-Synced)**, and **TTML / OpenSubsonic `songLyrics v2` (Word-Synced / Karaoke)** lyrics with monotonic microsecond timing and agent/vocalist role support.
- **Upcoming Track Pre-Loading:** Automatically pre-loads lyrics for upcoming tracks in your queue so lyrics appear instantaneously when the next track begins.
- **Sync-Kind Badges & Inline Re-Fetch:** Displays whether lyrics are plain, line-synced, or word-synced, with an inline two-tap **Re-fetch** button to pull fresh lyrics from your configured providers.
- **Per-User Provider Rankings (Onzoku):** Rank and toggle lyrics providers in **Settings → Lyrics**.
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

## Inline Tag Editor, Uploads & Beets Re-Tagging

![Streaming Folder Uploads and Visual Beets Tagger](./images/tagger-uploads.png)

### In-App Song, Album & Artist Tag Editor
When connected to Onzoku, open the context menu on any track, album, or artist to edit metadata tags directly inside Kikite without needing an external desktop tagger.

### Streaming Uploads
Upload new music to your Onzoku library right from Kikite:
- Stream **single files**, **entire folders** (preserving relative directory structure plus `cover.jpg` and `.lrc` sidecars), or **`.zip` / `.tar.*` archives** directly from disk.
- Displays live byte progress, supports cancellation, and integrates with **Beets album batching**.

### MusicBrainz Enrichment & Beets Re-Tagging
Under **Settings → Tagging** (and **Server Admin** for admins):
- Run per-library **MusicBrainz metadata enrichment** with live progress.
- Trigger **Beets re-tagging** on existing tracks or use the **Visual Beets MusicBrainz Tagger** to review matches interactively.
- Configure **ListenBrainz** scrobbling, **Sonic analysis**, and personal API keys under **Settings → Integrations / Sonic**.

---

## Library Browsing, Smart Playlists & Stats

- **Full Artist Discography:** Browse complete artist pages with **Top Songs**, **Play**, and **Shuffle** across the artist's full discography.
- **Smart Playlists (Onzoku):** Create, edit, and play dynamic rule-based smart playlists directly inside Kikite.
- **Instant Mix / Radio:** Seed endless mixes using OpenSubsonic `sonicSimilarity` (audio-feature similarity) when supported by your server.
- **Listening Stats & Recap:** View listening hours, play counts, top artists, top albums, top tracks, and daily listening trends.

---

## Automotive, Voice & Desktop Media Integrations

![Kikite Mobile Home, Album Detail and Queue](./images/mobile-shell.png)

- **Android Auto & Apple CarPlay:** Glanceable in-car browsing for **Now Playing**, **Quick Picks**, **Playlists**, **Offline Downloads**, and **Library**.
- **Siri Voice Playback (iOS):** Native `INPlayMediaIntent` integration lets you ask Siri to play tracks, albums, artists, or playlists from your library.
- **MPRIS (Linux):** Native D-Bus MPRIS2 integration for desktop media keys, panel widgets, and lock screens.
- **SMTC (Windows):** Native Windows System Media Transport Controls for hardware media keys and the Windows flyout.
- **Web Media Session API:** Lock-screen and browser media controls when running Kikite Web.
