# Kikite (provisional name) — Unified Flutter Music Player
## Technical Specification

> Status: **FINAL v1.0** (frozen 2026-11-01) + **delta v1.1** (2026-11-02,
> additive — Server admin unified model, Onzoku detection, Diagnostics/app
> logs; owner-approved against the interactive mockup,
> `docs/ui-mockups/index.html` §§12/16) + **delta v1.2** (2026-11-02,
> additive — Quick picks & instant mix §6.11, Radio action, optimistic
> mix playback §5.2) + **delta v1.3** (2026-11-03, additive — music
> upload: §2.4, §6.12, M2 step 11) + **delta v1.4** (2026-11-14,
> additive — lyrics rendering engine §6.13: songLyrics v2 karaoke
> behavior frozen from the reference test page (word-fill sweep, SWEET
> caps, line settle/reset, auto-scroll, tap-to-seek, synthetic
> line-level sweep); M2 step 5, §9.1) + **delta v1.5** (2026-11-14,
> additive — §6.13 multi-agent rendering addendum: the frozen
> "first (main) wins on a shared cueLine index" simplification is
> replaced by the reference page's full multi-agent model — per-voice
> columns, grid on shared lines, side assignment (first agent left,
> later agents right, inherited sides), backing sub-lines (own window,
> stacked render), idle dimming of non-singing columns, agent name
> labels once per agent) + **delta v1.6** (2026-11-14, change — §6.13:
> line-level lines no longer sweep left-to-right; the synthetic
> whole-line cue now highlights the entire line at once (full sung
> color); the glow is then held `SWEET_HOLD_MS` and fades `GLOW_FADE`
> (same fade as a finished word), inside the line's window;
> `SWEET_LINE_MS` no longer applies) + **delta v1.7**
> (2026-11-14, change — §6.13 multi-agent sides follow the song's
> credit order: the `main` agent (v1, the main artist — the server
> emits `agents[]` in the TTML head's declaration order, Onzoku delta
> v1.20) renders left; every other agent (features) renders right.
> First appearance in the lyrics and line counts no longer matter)
> + **delta v1.8** (2026-11-14, change — §6.13 multi-agent sides
> become zones: the v1000 group agent (lrc.red's ensemble choruses —
> everyone singing at once) renders in the middle; every other voice
> (features v2+, and other group ids such as v2000 whose semantics are
> not documented) renders on the right. The `main` agent (v1) always
> renders left; tracks without a v1000 agent are unchanged from v1.7)
> + **delta v1.9** (2026-11-15, additive — §6.13 lyrics provenance
> display, server side Onzoku delta v1.21: enhanced `structuredLyrics`
> gains optional `source` ("lrclib" | "lrc.red" | "netease" |
> "stored:embedded" | "stored:sidecar:<path>"), `timing` ("word" |
> "line" | "plain") and `instrumental` (true only when the winning
> source genuinely reports it). The client displays the source —
> e.g. "Source: LRCLIB" — as a small caption with the lyrics
> header, and an INSTRUMENTAL badge when present; all three are
> optional and may be absent (classic servers, v1 requests), so the
> caption simply omits what is not there. No rendering-engine change:
> timing quality and cues are derived from the payload as before)
> + **delta v1.10** (2026-12-12, **fix** — §6.12 upload destination):
> the upload dialog defaults to **no target** ("Your upload library" on
> Onzoku / "Server default" elsewhere), and a picked library is passed
> as its library id — Onzoku resolves that to the library root (its
> per-user `Uploads/<user>` folder for shared libraries; Onzoku delta
> v1.51). Previously the dialog defaulted to the first library id and
> sent it as a folder `sid`, which Onzoku rejected
> (`unknown folder "<n>"`), so every upload with a shown target failed.
> Date: 2026-11-02

---

## 1. Product definition

**Kikite** is a single Flutter application providing a premium
OpenSubsonic music player for **Android, iOS, Linux, Windows, and Web**.

- **Naming is provisional:** the app is called **Kikite** for now — a
  temporary placeholder ("Project Kikite"). The primary target server
  (Dinosonic) is being deprecated in favor of **Onzoku**, a new server the
  owner and a friend are developing — "Onzoku" itself is not the final name.
  The app targets Onzoku specifically but must keep working against **any**
  OpenSubsonic server. Identity items (app name, repo name, deep-link
  scheme, client names) use the Kikite placeholder and will be
  confirmed/renamed together when the Onzoku project settles its name.
- **Target users:** people coming from Spotify / YouTube Music who host their
  own OpenSubsonic-compatible server and want an app that *looks* good and
  *functions* reliably.
- **Kikite:** both existing apps (`Dino` / Expo RN, `dino-desktop` /
  React+Electron) are **behavioral references only**. Their code is consulted
  to learn *what a feature should do*; nothing is ported. Their CODE_DEBT files
  are treated as a list of bad behaviors **not** to repeat.
- **Cut-over:** when the 1.0 ships, the old repos are archived:
  - `dino-desktop` → archived, README points to new repo
  - `Dino` → **renamed to `dino-mobile`**, then archived, README points to new repo
  - New repo: **`kikite`** (follows the provisional app name)

### Identity

| Item | Value |
|---|---|
| App name | **Kikite** (provisional placeholder — "Project Kikite") |
| Repo | `kikite` (follows the provisional app name) |
| Deep-link scheme | `dino://` kept for continuity with existing share links from the old apps; may change with final naming (mobile **and** desktop, including `dino://share`, `dino://add-server`) |
| Versioning | `0.0.x` pre-release during build → `1.0.0+` at cut-over |
| Client names (API `c=` param) | Per-platform: `Kikite Mobile`, `Kikite Desktop`, `Kikite Web` (provisional) |
| State migration/importer | **None** — fresh start, nothing to import |

---

## 2. Requirements baseline (Keep / Cut / Redefine)

Decided with the owner, 2026-11-01. "Ref" = where the behavior spec can be read
in the old codebases.

### 2.1 Keep (reimplement fresh)

| Feature | Notes / Ref |
|---|---|
| Multi-server, switch anytime | `Dino/src/stores/serverStore.ts`, `dino-desktop/frontend/src/stores/authStore.ts` |
| **All three auth modes**: API token (**recommended**, per OpenSubsonic spec), token (`md5(password+salt)`), **legacy `u/p`** (older servers, unrecommended) — offered on **both** mobile and desktop/web, per-server toggle | both clients |
| **Full OpenSubsonic extension support** — enumerate all extensions in the official spec, support them where relevant; **synced lyrics especially** (structured lyrics). Capability probing must be exhaustive, not just the handful the old apps checked | official OpenSubsonic docs + `getOpenSubsonicExtensions` |
| Library browse: albums / artists / playlists / favorites | both — playlist specifics in §6.8 |
| Search (`search3`, debounced) | both |
| Album / Artist / Playlist detail, star, context menus | both |
| Streaming quality + format selection (MP3/Opus/AAC/FLAC/raw), maxBitRate — with a **visible, tappable quality chip** (inline next to the title in the mini player; below the NOW PLAYING label in the full player — all variants; §5.2) | both (badge pattern: `Dino` `ProgressBar.tsx`) |
| Scrobbling with threshold: submit only ≥ `min(duration/2, 240s)`; correct scrobble-on-skip | `playerStore.ts` (both apps got this wrong at some point — spec it exactly) |
| Queue save/load to server (`savePlayQueue`/`getPlayQueue`), cross-device resume — **server queue is the source of truth** (see sync policy in §5.2) | both |
| **Synced lyrics** (LRC parse, auto-scroll, active-line highlight) + unsynced fallback | `Dino/src/services/.../LyricsManager.ts`, desktop `PlayerRightPanel` |
| **Enhanced lyrics — advanced rendering** (owner requirement): OpenSubsonic `songLyrics` extension, `getLyricsBySongId` (+`enhanced` param) — per-line sync **plus line types** (verse / chorus / bridge / intro / outro / instrumental) and, where the server ships the v2 payload, **token-level (karaoke) timing**. Rendering: per-line sync highlight always; line types get visual treatment (section-aware layout, instrumental lines dimmed/marked); karaoke-style word highlight when v2 timing is present. Fallback chain unchanged (embedded → server → LRC → extension) | OpenSubsonic extension docs — *Song Lyrics* (v1/v2) |
| **Instant Mix / similar tracks** — prefer `getSonicSimilarTracks` when extension present, fallback `getSimilarSongs2` | both |
| Shares (create/list/edit/delete, `dino://share` deep links) | both |
| **Sleep timer** | `Dino` `SleepTimerService.ts` |
| **Offline downloads** (tracks, albums, playlists), resume, cache manager | `Dino` download stack |
| **AMOLED theme** (true black) — required for OLED | `Dino/src/config/theme.ts` |
| **Scan library** (`startScan`) **+ status view** — new: UI shows scan in-progress status/poll where the server supports it | desktop user menu (status field is a new addition) |
| Network-adaptive streaming (wifi vs mobile quality) | `Dino` `useStreamingSettings` |
| Sleep-timer, resume offset, auto-extend queue with similar songs | both |
| Wake lock (prevent sleep during playback) | both |
| Discord Rich Presence (desktop) | `dino-desktop/main.js` |
| MPRIS + media keys (Linux), OS media controls elsewhere | both |
| Auto-updater (desktop) | GitHub releases as the update provider. **Codeberg is dropped** (their recent notice prohibiting AI projects, plus slow/unreliable) — no Codeberg fallback, no dual-homing. `dino-desktop` updater as behavior reference |
| **Replay gain** — desktop **and** mobile | desktop mpv path; mobile via RG tag reading + gain applied in player layer |
| Marquee text for long titles | both |
| Dynamic blurred album-art backgrounds (blur / gradient / solid modes) | both — see §6 |

### 2.2 Cut

| Item | Why |
|---|---|
| **UPnP/DLNA** | Owner barely uses it; Chromecast only from now on |
| Web "server-locked" mode | **Kept** (see 2.3) — listed here only to note the web config system stays |
| Anything RN/Expo or Electron-specific plumbing | Kikite |

### 2.3 Redefine (new design, old UI as reference only)

| Item | Direction |
|---|---|
| **Settings** (both apps' settings are lacking in all aspects) | One coherent settings model + redesigned UI (see §6.6). Per-tab layout is a candidate structure — to be revisited together if/when the settings scope grows |
| **Home screen** | Redesign: **one scrollable page of horizontal (left-to-right) rows, no expand/collapse** — the current desktop row system is the right shape (see §6.4). Bigger covers do **not** apply here (full player only) |
| **Shuffle** | Clean new semantics (see §5.2) |
| **Gapless** | Engine-level requirement, redesigned expectations (see §5.1) |
| Desktop "server admin" actions | Scan library + status (kept, see 2.1); "Play random songs" / "Get server queue" fold into Home/queue UX rather than user-menu commands |

### 2.4 New (not in either app)

| Item | Notes |
|---|---|
| **CarPlay** | **Open door** (like macOS): not a hard target — owner has no iOS device to test it. `audio_service` gives most of the backbone almost for free, so the cost of enabling it later is low; no dedicated milestone, best-effort at M7 if time allows |
| Tablet / foldable responsive layouts | First-class breakpoints, not afterthoughts (see §6.3) |
| Cast of **downloaded** tracks + covers | Embedded local HTTP server (see §5.3) — **must not be a bloat point**: minimal dependency-free implementation, zero footprint when no Cast session is active, verified app-size and runtime impact in M5 |
| **Music upload** | `upload.view` (standard OpenSubsonic): upload local audio files into a server folder. Desktop-first (drag & drop + folder context menu, §6.12); mobile later. Shown only against servers that support it (Onzoku: M6) |

---

## 3. Platforms & build matrix

| Platform | Priority | Notes |
|---|---|---|
| **Linux desktop** | P0 (primary dev/test machine) | AppImage (x64/arm64) + tar.gz, matching current CI |
| **Android** | P0 | **Separate application IDs for dev vs release builds** so they don't clash: e.g. release `dino.music`, dev `dino.music.dev` (final values TBD) |
| **Windows desktop** | P1 | NSIS installer |
| **Web** | P1 (necessity) | Static SPA + Docker/nginx (like current), server-locked config mode kept |
| **iOS** | **Open door** (like macOS) — build + ship, but owner has no iOS device to test; not a daily-tested platform | |
| **macOS** | Open door, no official builds | Must remain *buildable from source*; no CI, no release artifacts |

- Flutter **stable** channel only.
- Distribution: **Play Store is not assumed** — Android via **F-Droid and/or Obtainium** (Obtainium consumes the same GitHub release artifacts); App Store for iOS as the open door allows; desktop + web via GitHub releases (`dino` repo); auto-update provider = GitHub releases only (no Codeberg).
- Dev builds for Android use the dev application ID + `dino://dev`-compatible handling (deep links must not collide between dev and release installs on one device — spec: dev build registers a distinct scheme, e.g. `dinodev://`, or shared `dino://` with dev ID taking precedence; decide in M0 spike).

---

## 4. Architecture

### 4.1 Structure

Feature-first layout, following current Flutter recommendations:

```
lib/
  app/                    # DI, router, app widget, theme wiring
  core/
    api/                  # OpenSubsonic client (own implementation, codegen)
    audio/                # PlayerService abstraction, engines, queue engine,
                          # scrobbling, sleep timer, quality selector
    cache/                # Server-data cache (TTL + invalidation)
    persistence/          # DB + key-value (servers, settings, downloads)
    theme/                # Design tokens, themes (dark/light/amoled)
    utils/
  features/
    auth/  home/  library/  search/  albums/  artists/  playlists/
    favorites/  shares/  player/  downloads/  settings/  about/
```

### 4.2 State management

**Riverpod** — chosen as "best and easiest to fit this app": async-first (the
app is network-driven), first-class codegen (`flutter_riverpod` +
`riverpod_generator`), clean separation of player state / server state / UI
state, testable without widgets.

### 4.3 API layer — own implementation

- Own typed Dart OpenSubsonic client. **No external OpenSubsonic package.**
- Codegen: **freezed** + **json_serializable** for response models.
- **Source of truth for types is the official OpenSubsonic documentation**
  (including the full extension list) — the old apps' `types.ts` / `client.ts`
  are consulted as reference for the endpoint surface and wire gotchas
  (server implementations diverge from the docs in ways the docs alone
  won't tell you): `subsonic-response` unwrap, `SearchResponse3` naming,
  `lyricsList` key, `token = md5(password+salt)` (`s`/`t` params),
  `formPost` extension, `getOpenSubsonicExtensions` capability probing
  (exhaustive, cached per server, stale-refresh), signed stream/download/
  cover/avatar URLs, `offset` resume on stream URLs.
- Auth modes: **API token (recommended) / token / legacy `u/p`** (toggle per
  server, all available on all platforms).
- 30s request timeout with a portable timeout signal (no `AbortSignal`
  assumption).
- **Server reachability monitoring:** occasional background `ping` to the
  active server; distinguishes *server unreachable* from *device offline*
  (network manager). When offline / server down: UI surfaces an
  **offline banner** (pattern from old mobile app) recommending
  **downloaded music** (jumps to Downloads / offline-queue filter), playback
  from downloads keeps working, server-dependent actions are gracefully
  disabled rather than erroring.
- **Onzoku detection (delta v1.1):** the same `getOpenSubsonicExtensions`
  probing watches for a **`onzoku/v1`** extension (name + server version +
  capability list). It is the Onzoku version signal and — together with
  `isAdmin` from `tokenInfo` — the **sole gate** for the Server admin
  surface (§6.9).

### 4.4 Caching design (done properly this time)

- Server data cache: in-memory TTL (5 min default) + persistent layer for
  covers/artists/albums; explicit invalidation per server id; cache keys namespaced
  by server so multi-server switches are instant.
- Cover art: disk cache with size cap, background prefetch (queue + next screen).
- The cache layer is a **pure-logic module with a defined interface** → heavily
  unit-tested (§9).

### 4.5 Persistence design

- **`drift` (SQLite)** for structured data: servers, settings, downloads
  (files, state, resume metadata), scan-status history.
- Simple key-value store for trivial flags.
- One persistence module; no scattered `AsyncStorage`/`localStorage`/JSON-file
  equivalents. Downloads directory managed by the downloader service with
  disk-cap + eviction.

---

## 5. Audio architecture

### 5.1 Player core

**Requirement:** a *reliable* player. The old web behavior (playback error →
silently skips to next) is a bug, not a feature: errors get **3 retries**
(with backoff), then surface a visible error, then skip.

Engine strategy — one `PlayerService` interface, per-platform engines:

| Platform | Engine | Why |
|---|---|---|
| Linux + Windows desktop | **media_kit** (mpv-backed) | Gapless, hardware decode, **native replay gain**, mature on desktop. This *is* the "keep mpv" requirement — no separate mpv plumbing |
| Android / iOS | **just_audio** (ExoPlayer / AVPlayer) via `audio_service` | Background audio, lock screen, notifications, CarPlay, Android Auto backbone, gapless |
| Web | HTMLAudioElement via `audio_service` web | Acceptable tradeoff; document limitations (no true gapless, autoplay policy) |

`audio_service` wraps all engines for OS-level integration (media
notifications, Now Playing, MPRIS on Linux, CarPlay).

- **Gapless** is an engine requirement (media_kit: gapless playlist;
  ExoPlayer: `gapless` mode; web: documented limitation with preloaded-next
  mitigation like the old desktop app).
- **Replay gain:** desktop via media_kit/mpv native RG; mobile via RG
  metadata read (track tags or server metadata when available) + gain applied
  in the player layer. Mode: off / auto (owner setting).
- Preload-next for web + mobile to hide seek gaps.

### 5.2 Queue engine (pure logic, fully unit-tested)

New, clean semantics — replaces the "messy" shuffle in both apps:

- Queue is an ordered list + playhead; `originalQueue` kept for shuffle
  restore.
- **Shuffle:** Fisher–Yates on *remaining* tracks keeping the current track
  first; no duplicates until the pool is exhausted; shuffle-off restores
  original order at the current position. Deterministic under a seeded PRNG
  for tests.
- **Repeat:** off / all / one.
- **Previous:** seek to 0 if > 3s elapsed, else previous track (kept — good UX).
- Error policy: 3 attempts → visible error → skip.
- **Queue ops must not disturb playback (owner's main pain point):** any
  queue mutation (add, add-next, remove, reorder, shuffle toggle, clear)
  must leave the **current track** and the **tracks after it** playing
  exactly as they were — same position, same stream, no re-seek, no
  buffering blip. The player engine's queue and the queue-engine model are
  reconciled with surgical ops (the old mobile app's "non-interrupting
  queue ops" technique), never by rebuilding the native queue. This is a
  core invariant with dedicated unit tests + a manual regression check
  every milestone it could be touched.
- **Queue sync policy (fixes the old mobile app's overwrite bug):**
  - **Server queue is the priority source of truth**; the local queue
    remains as an offline/cached mirror, but never wins a conflict blindly.
  - **On app open: load, don't submit.** `getPlayQueue` is fetched and
    adopted. The old Dino mobile bug — pushing the local queue to the
    server on launch and silently overwriting whatever another device had
    saved — must not exist.
  - Local queue changes (add/remove/reorder/current/position) are
    persisted to the server on the 30s interval + lifecycle events,
    including current id + position ms, as the server expects.
  - An **empty** local state (fresh install / queue cleared locally with no
    playhead) never overwrites a non-empty server queue on first sync.
- **Auto-extend:** when remaining queue < N, append similar tracks
  (`getSonicSimilarTracks` → `getSimilarSongs2`) with a UI marker
  ("Instant mix added"). **Duplicate prevention is required:** a track is
  never appended if it already exists anywhere in the queue (match by
  server + id), and duplicates from the similar-tracks response itself are
  de-duplicated before appending.
- **Instant mix / Radio (delta v1.2) — optimistic playback:** the seed
  track is enqueued and **starts playing immediately on press** — the only
  request gating the first note is the seed's own stream URL. The mix
  request (`getSonicSimilarTracks` → `getSimilarSongs2` → local heuristic,
  chosen by capability probe) fires **in parallel** and its result is
  spliced in **atomically** behind the seed on arrival (de-duplicated,
  seed excluded). Exactly **one mix request in flight at a time**; a new
  Radio press cancels the previous one. On splice, immediately start
  **prefetching the next 2–3 tracks**. **Fallback:** if the mix request
  times out (4 s) or fails, splice in a **locally built heuristic mix**
  (offline, instant) — including the "seed nearing end while the mix is
  still pending" case, so the queue never runs dry while the user is
  listening. **Pending-mix queue view:** current track + **one placeholder
  row** ("Building mix…") — never an empty or half-populated list; rows
  replace the placeholder in place when the mix lands (§6.11).
- **Scrobbling:** play-scrobble on start; submit only when
  `position ≥ min(duration/2, 240s)`; correct handling on skip/seek (the
  old desktop app had a scrobble-on-skip bug — spec the exact rules in
  implementation).
- **Resume offset:** position persisted server-side via `savePlayQueue`
  (30s interval + on lifecycle events); restore-on-launch plays paused at
  offset.
- **Sleep timer:** fixed intervals + "end of track"; fires pause.
- **Network-adaptive quality:** rule-based quality selector
  (wifi → user-preset maxBitRate/format; mobile → lower tier) with
  *seamless* behavior: next-track URL is pre-resolved at 50% progress
  (technique from old mobile app), quality changes apply to the next track
  (no mid-track re-stream).
- **Quality indicator (owner requirement — it must be visible, not buried
  in Settings):** a small tappable chip shows the *effective* streaming
  quality: `MAX` · `<bitrate> <format>` (e.g. `320 MP3`, `OPUS`) ·
  `DOWNLOADED` (playing from the offline store). Tapping it opens the
  quality/format setting for immediate change. The chip reflects the value
  actually being streamed (post network-adaptive rules), so a wifi→mobile
  downgrade is never silent. **Placement (owner decision — NOT on the seek
  bar):** **inline next to the title text** in the **mini player** (card
  and bar — the card's play/pause control is kept, not replaced); **below
  the centered "NOW PLAYING" label** in the **full player** — same
  treatment in the mobile compact player and the split (tablet/desktop)
  player, which carries the same header incl. the ⤢ fullscreen toggle.
  Unit-tested: the label is derived from one function
  `(source: stream|download, effectiveFormat, effectiveBitrate) → label`.

### 5.3 Remote playback: Chromecast (Cast-only, no UPnP)

- Cast via the `google_cast` plugin (spike in M5 to confirm maturity).
- Default media receiver as in old app (`CC1AD845`) unless user has a custom
  receiver.
- **Local-file casting (owner requirement: downloaded tracks + covers must
  work while casting):** embedded local HTTP server (loopback + LAN) serving
  downloaded files and cached covers by ID with correct MIME types (fixes the
  old hardcoded `audio/mpeg` bug); cast URLs point at the local server.
  Server lifecycle bound to the Cast session.
- Volume/seek/metadata mirrored through the `PlayerService` interface so the
  UI never knows local vs cast.

### 5.4 Platform integrations

| Integration | Platform | Notes |
|---|---|---|
| Media notification + lock screen + media buttons | Android | `audio_service`; notification must work **for downloaded tracks** |
| Now Playing | iOS | `audio_service` |
| **CarPlay** | iOS | Open door — `audio_service` backbone; media library = favorites + playlists; best-effort, not release-blocking |
| **MPRIS + hardware media keys** | Linux | media_kit + MPRIS bridge |
| **Discord RPC** | Desktop (Win/Linux) | `discord-rpc` equivalent for Dart (IPC); presence settings panel as in old desktop app |
| **Android Auto** | Android | Hard item — spike in M7; reference: **Finamp** (Flutter app with Android Auto) — inspect their plugin approach (Media3-based) and adapt |
| Wake lock | **Desktop-first** | Prevents the *machine* from sleeping mid-playback (Linux/Windows). On mobile its value is only "keep screen on," which is usually undesirable — so: desktop = real power-sleep prevention (setting-gated); mobile = optional "keep screen on during playback" toggle, low priority |
| Auto-updater | Desktop | GitHub releases provider + fallbacks; UI in settings (status/progress) |

---

## 6. UI/UX specification

**Principle:** *one design system, two philosophies.* A single token set and
component library; the **mobile shell** carries the Tidal-immersive
philosophy, the **desktop shell** carries the Spotify-style persistent-shell
philosophy. Visual language leans **toward the mobile app** (owner preference)
combined with Spotify's structural ideas. Not a merge of the two old UIs — a
redesign that inherits the best of each.

> **Collaboration note:** the owner is not a frontend developer and wants to
> judge UI by *visuals, not text*. §6 is therefore a constraint spec, not a
> final design: it fixes the decisions already made (tokens, breakpoints,
> player, background modes), and open visual questions get resolved
> iteratively against **running builds** (M0's static shells) and, where
> useful, static mockups — discussed together, milestone by milestone.

### 6.1 Design tokens (single source of truth)

- **Look & identity (owner decision):** dark-first, Tidal-style minimalism,
  **plus one consistent accent color** (buttons, sliders, active states)
  so the app has a distinct face. The accent is **user-selectable in
  Settings** from a fixed palette; **default: cyan/teal**.
- Themes: **dark (default), light, AMOLED (true black — required)**.
- Typography: **Inter** (variable, self-bundled — same as both old apps).
- Icons: lucide (Flutter `lucide_icons` or bundled SVGs — decide in M0).
- Token set: colors (background/card/elevated/muted/semantic + player & lyrics
  sub-palettes), spacing scale, radii, elevation/shadow, motion durations,
  component dimensions (mini-player height, cover sizes, etc.).
- **Bigger cover art in the full player only** (owner request): the
  expanded/fullscreen player uses a much larger cover than both old apps;
  grid/list/mini-player covers stay at conventional sizes. A `CoverSize`
  token scale is used everywhere anyway (fixes the desktop app's
  scattered-cover-sizes debt) — the enlargement is applied to the player's
  `CoverSize` tier, not to the whole app.
- Hover states, focus rings, keyboard navigation: first-class tokens (desktop
  philosophy that also helps tablets).
- **Track rows (owner decision): Spotify-style** — title + artist always
  visible, duration on the right, play-state icon. No disc #, no per-row
  cover thumbnails in v1 lists.

### 6.2 Player — the flagship unified component

One responsive player with three states (mini / expanded / fullscreen).

**Expanded/fullscreen layout (owner decision) — breakpoint-driven:**
- **Compact (phone, portrait):** cover-centered (Tidal) — big cover centered,
  title/artist/controls beneath; **lyrics and queue each open as their own
  full-screen section** over the player (back chevron returns) — not half
  sheets.
- **Wide (tablet, foldable, desktop, web):** **always-split** — left: cover +
  title + controls; right: a **tabbed panel: Lyrics / Queue**. The queue has
  a permanent home as a tab on wide screens (not just a mini-bar dropdown),
  with drag reorder.
- **Player header (both full-player variants):** the "NOW PLAYING" label is
  **centered on the screen** (absolute center), not centered between the
  flanking buttons — the collapse / cast / overflow controls stay at the
  edges. The split (tablet/desktop) player gets the **same header** — NOW
  PLAYING label, **⤢ fullscreen toggle** on the right, collapse chevron on
  the left (owner correction: it previously had neither).
- **Quality chip (owner decision — NOT on the seek bar):** **inline next to
  the title text** in the mini player (card + bar — the card's play/pause
  control is kept, the chip does not replace it), and **below the centered
  "NOW PLAYING" label** in the full player — mobile compact and split
  tablet/desktop alike. See §5.2.
- **The enlarged cover tier is the full player's alone** (owner correction):
  detail pages (album / artist / playlist, all platforms) use the standard
  detail tier (~120px on desktop) — the ~170–384px tier appears only in the
  full/expanded player.
- **Breakpoint mapping (owner-confirmed against `ui-mockups/index.html`
  section 02b — locked):** layout depends on **window width only** — the
  app never
  special-cases a device type, so the same width renders identically
  regardless of source (opened foldable, tablet, phone, window):
  - **compact <600:** phone portrait; foldable phone *closed* (book-style
    cover display ≈380); Flip-style clamshell foldable **in both states**
    (opening only adds height, width never changes → always compact).
    Cover-centered player.
  - **medium 600–840:** book-style foldable **open, portrait** (≈700);
    tablet portrait (≈600–830). Keeps the **mobile shell** (bottom nav +
    mini card) with wider, multi-up content; split player starts here.
  - **expanded >840:** book-style foldable **open, landscape** (≈890);
    tablet landscape (≈1120–1370 — the widest device); desktop; web.
    Gets the **desktop shell** (sidebar + full-width mini bar) on Android
    too. Consequence (accepted): a rotated phone (~900) also lands here.
  - Why the foldable's UI "jumps" closed → open: it roughly doubles width
    (≈380 → ≈700 → ≈890 landscape), crossing two breakpoints in one
    motion — same live reflow as resizing any window, no foldable code path.

- **Mini:** persistent strip — mobile: 72px bottom card (Tidal-style);
  desktop: 80px bottom bar in the shell.
- **Expanded:** blurred (≈32px) cover-art background + gradient overlay +
  large cover (up to ~384px), white controls, **lyrics panel** (auto-scroll,
  active-line glow, dimmed inactive) as side panel on wide layouts,
  full-screen section on narrow. Lyrics text size is comfortable, not
  cramped. Rendering is the advanced one (§4.1): per-line sync + line-type
  aware layout + token-level karaoke highlight when the server's
  `songLyrics` v2 payload is present; engine behavior frozen in §6.13
  (delta v1.4).
- **Fullscreen:** OS fullscreen on desktop (`F` key cycles
  mini→expanded→fullscreen); full-screen on mobile.
- Queue: **full-screen section on compact** (same treatment as lyrics —
  owner correction) / tab in the right panel (wide, next to
  Lyrics), drag reorder in both.
- Visualizer: frequency-spectrum bars via engine analyser (media_kit
  exposes it on desktop; on mobile via just_audio `AudioSource`/processor —
  **spike in M1** whether it's feasible cheaply; if not, visualizer is
  desktop/web-only v1). **Placement undecided (owner):** no obvious home in
  the full player layout yet. Candidates to explore in the M1 spike alongside
  feasibility: (a) subtle background element behind the cover, (b) thin strip
  along the player's bottom edge, (c) desktop-only placement in the
  expanded/fullscreen right area. Decide placement together with feasibility
  before implementing — no visualizer ships in M1 by default.
- Controls auto-hide after 3s inactivity (desktop).
- Context menus on all media rows (play / play next / add to queue / add to
  playlist / download / share / similar / star / **radio (delta v1.2)**) —
  right-click on desktop, long-press + overflow on touch.

### 6.3 Responsive layout (phones, tablets, foldables, desktops)

Breakpoints (logical px): **compact < 600 · medium 600–840 · expanded > 840.**
Foldables must land in the right breakpoint *continuously* (no jank on
fold/unfold — the layout re-derives from width, no manual modes).

| Breakpoint | Shell |
|---|---|
| **Compact** (phone) | Tidal-style: bottom nav (**Home / Search / Library / Downloads** — owner decision), full-screen pages, hero banner, mini-player card, modal full player, bottom-sheet dialogs. **Settings is NOT a tab** — reachable from a header icon (owner decision: tabs are for content) |
| **Medium** (tablet, foldable half) | Same mobile shell but: 2-column→3-column grids, side-by-side album detail (cover + tracks), mini-player + persistent nav |
| **Expanded** (desktop, foldable full) | Spotify-style persistent shell: collapsible sidebar (wordmark, nav, **top playlists — a few recent/favorite playlists + "See all"** (owner request), user block with quota/roles/scan status) + content pane + persistent mini-player bar; hover states; keyboard shortcuts; context menus; `F` player cycling |

Navigation model: one router, shell-agnostic destinations; the shell decides
how destinations render (tabs vs sidebar).

### 6.4 Home screen (redesigned, esp. desktop)

- **Structure (owner decision): one vertically scrollable page made of
  horizontal, left-to-right scrolling rows. No expand/collapse, no nested
  sections** — the current desktop app's row system is the right shape.
- Rows: Hero (now-playing / resume) at top, then **Quick picks
  (delta v1.2 — §6.11)**, Recently played, Most played, Newly added,
  Random picks, Playlists.
- Desktop: denser rows (more visible items), section-level refresh +
  independent error/empty states per row (behavior kept from old desktop
  home). Cover sizes on Home stay conventional — the bigger-cover treatment
  is full-player only.
- Per-row loading skeletons (both old apps had skeletons — keep, unify).

### 6.5 Dynamic blurred backgrounds (kept, redesigned as a system feature)

- Palette extraction from current album art (`flutter_image_colors`-class
  package; **spike M1** for perf on mobile — extraction must be cached and
  off-main-thread; old apps already cache palettes).
- Modes (user setting): **blur / gradient / solid / none**.
  - **Gradient = exactly two colors** (color A → color B, both extracted
    from the cover). The old mobile app's multi-color → theme-background
    gradient is **explicitly not** the target look.
- **Ambience source (owner decision) — split by surface:**
  - **Player surfaces** (mini-bar tint, expanded/fullscreen background):
    always from the **current track's** album art — per-track changes are
    expected here.
  - **Home:** from the **hero banner's** artwork — stable while on Home;
    changes only when the hero item changes, **and the change must be
    animated**: the palette crossfades (~0.6–0.9s eased color
    interpolation) into the new artwork's colors, never an abrupt swap.
    Same animated transition applies to *every* ambience change anywhere
    (track change in player, screen navigation, hero rotation).
  - **Album / Artist detail:** from that album/artist's art — browsing is
    the ambience.
  - **Search / Library / Downloads:** neutral dark, no ambience (dense,
    functional screens).
- Mobile: full-screen ambient behind content (the Tidal look) — confirmed.
- Desktop: same source rules as above; never behind dense content areas.
- AMOLED theme composes correctly with all modes.

### 6.6 Settings (full redesign — owner: both old settings "suck")

**Structure (owner decision): one scrollable page with grouped sections +
a search box at the top that filters settings as you type.** Scales as
settings grow; no tabs. Live-preview toggles. Sections:

1. **Servers** (add/edit/remove, auth mode incl. legacy, capabilities shown;
   the per-server detail page carries the **Server admin** entry — §6.9)
2. **Playback** (quality/format preset, gapless on/off, replay gain off/auto,
   sleep timer default)
3. **Network** (adaptive streaming on/off, per-network tiers, download caps)
4. **Library** (downloads folder, cache size, cache manager entry)
5. **Appearance** (theme dark/light/AMOLED, **accent color — user-selectable
   palette, default cyan/teal**, background style mode)
6. **Desktop** (Discord RPC panel, wake lock, auto-update + status, window)
7. **About** (version, links, deep-link tester)
8. **Diagnostics** (App logs — §6.10)

### 6.7 Screen inventory (deduped union, ~20 screens)

Auth (server selection / server setup / login) · Home · Search · Library
(albums/artists/favorites/playlists tabs) · Album · Artist · Playlist ·
Shares · Downloads · Settings · Player (3 states, 1 widget) · Queue · Lyrics ·
NotFound · **Server admin (standalone surface, 7 areas — §6.9)** ·
**App logs (§6.10)**.
Each screen gets a one-paragraph behavior spec + reference paths to old
implementations when the implementation starts (kept in the per-milestone
checklists).

**System states — every content surface defines:** loading (skeletons) ·
empty · **error (network)** — after 3 retries: visible error with "Retry
now" **plus a "⤓ Browse downloads" secondary action** (a network error is
not a dead end — local music still plays) · NotFound (desktop).

**Library tabs (owner correction):** the Albums / Artists / Tracks /
Favorites / Playlists tab strip **scrolls horizontally on narrow widths —
never wraps to a second line** (a wrapped tab pushes the other tabs down,
which is the bug being fixed).

**Artist page — fixed section order (owner decision, all platforms):**
biography (truncated) + optional external URL link (rendered only when the
server returns `lastFmUrl` / external URL; omitted otherwise) → top songs → **albums, chronological, newest
→ oldest** → **singles & EPs in their own section** — split from albums by
the album's `releaseTypes` metadata: any album tagged `single` or `ep`
(case-insensitive) is a single/EP; same rule as the old apps (`Dino`
`ArtistDetailScreen.tsx`) → **similar artists**. Albums and the singles
list are each sorted newest-first.

### 6.8 Playlists (full behavior spec — owner flagged as under-covered)

Playlists are a first-class feature, not an afterthought. All playlists are
**server-side** (OpenSubsonic `createPlaylist` / `getPlaylists` /
`getPlaylist` / `updatePlaylist` / `deletePlaylist`) and appear on every
platform, including the cast/car media libraries.

- **Where they live:** Home row (Playlists) + **Playlists tab in Library**
  (alongside Albums / Artists / Favorites).
- **Playlist art:** use server `coverArt` when present; fallback = first
  track's cover. Ambience on the playlist screen follows the same
  source-rules (§6.5).
- **Playlist detail screen:**
  - Header: cover, name, comment, track count, total duration, play +
    shuffle buttons, share.
  - **Edit:** rename, edit comment — inline.
  - **Track management:** add tracks (search dialog, same as old desktop
    app), remove tracks, **reorder** — drag on wide screens, dedicated
    reorder mode on compact. All edits call `updatePlaylist` (add /
    remove-by-index / reorder) and update the UI optimistically with
    rollback on failure.
  - **Create playlist** from anywhere: context menu on any track/album →
    "New playlist" (name prompt) / "Add to playlist" (picker showing all
    playlists + create-new).
- **Queue interaction:** "Play" replaces the queue; "Add to queue" enqueues
  all tracks; both respect the non-interrupting queue-ops invariant (§5.2)
  when the playlist is not what's currently playing.
- **Instant mix** from a playlist context (similar to album instant mix).
- **Offline:** playlists are downloadable as a unit (see §5/§M6) — the
  Downloads screen groups them as such.
- **Server queue sync is separate** from playlists (queue ≠ playlist); a
  playlist is never the live queue storage.
- **Local-only playlists** (offline, not on server): **MAYBE — not in v1
  scope** (owner: "keep it a maybe, not adding"). If requested later, the
  persistence layer (§4.5) just needs one table; no rework expected.

### 6.9 Server admin (standalone surface — delta v1.1)

The full admin panel is a **native client surface** (mockup §16b). It is
**the same admin panel the Onzoku server serves at `/admin/`** — one panel,
two hosts, no logic in the panel; the client is the native host (Onzoku spec
§8).

- **Entry:** Settings → [server] detail page → **Server admin** — the only
  entry point, no permanent nav item. Shown **only when** the server
  advertises the **`onzoku/v1`** extension (§4.3) **and** the account is
  `isAdmin`; on any other server there is no admin surface anywhere in the
  app.
- **Standalone surface (Jellyfin-style):** the app shell (sidebar/tabs,
  mini player) is *not* behind it; playback keeps going in the background.
  **Back / Exit admin returns to the client exactly where you left off.**
- **Areas — all seven, same names and order on every host:**
  **Overview** (server info, vitals, live scan status) · **Scan**
  (per-library status, trigger; Pause/Trigger state-paired) · **Users** ·
  **Keys** (API keys: create / list / revoke, label + optional expiry) ·
  **Integrations** (ListenBrainz link/unlink/sync + MusicBrainz enrichment) · **Transcode**
  (profiles + per-user/per-client overrides) · **Logs** (full server log
  viewer — level filter · text search · auto-refresh · `.log` download;
  identical layout to the web host, no "View all" step).
- **Chrome:** the panel's chrome — sidebar with **Onzoku logo on top,
  ‹ Exit admin row below it**, area nav, server chip (name + version) in
  the footer — identical to the web host; exit is host-provided (client:
  back to the app; web: server root). At phone width the sidebar becomes
  horizontal segments under the back header (back = exit).
- **Data:** the standard Subsonic admin endpoints + Onzoku-namespaced
  `onzoku/*` endpoints (Onzoku spec §8.2) — the client renders responses; all
  admin logic is server-side.

### 6.10 Diagnostics & app logs (delta v1.1)

Settings → **Diagnostics** → **App logs** (mockup §12).

- **Client app logs** — a separate thing from the server log viewer: a
  **drift-backed ring buffer in the app** (recent entries, capped),
  **filter All / Warn / Error** (same labels as the server viewer),
  **clear**, **export** via OS share sheet with app + OS + server versions
  attached. Visible to all users; no admin needed. The server never sees
  them except in bug-report exports.
- **Mobile:** compact rows (time + level + message, truncated with
  expand), filter segments, clear + share buttons.
- **Desktop/tablet:** denser — full timestamps, untruncated messages,
  save-file dialog instead of a share sheet.
- **No search box, no component filter** on app logs (decision #31).

### 6.11 Quick picks & instant mix (delta v1.2)

One feature, two entry points: the **Quick picks** Home row (§6.4) and a
**Radio** action on any track / album / artist (context menu §6.2 +
album/artist detail). Both use the same **optimistic playback** mechanics
(§5.2): the seed plays at press time, the 30–50-track queue lands behind
it while the user is already listening.

- **1.0 = client-side pick generator** (works against *any* OpenSubsonic
  server — no new endpoint required):
  - **Fixed recipes:** **For you** (time-decayed per-user `playCount` +
    star boost, from the per-user song/album stats the server already
    returns) · **Fresh** (recently added) · **Rewind** (most played) ·
    **Deep cuts** (low play count / high rating) · mood recipes such as
    **Chill / Focus** (tag + `bpm` affinity when tagged).
  - **Daily seed** (date + user hash) — the list is stable within a day,
    changes at midnight.
  - Card = label + **2×2 cover collage**; tap → the card's seed track
    starts playing immediately, queue spliced behind it.
  - **Cold start** (no listening history yet): falls back to genres +
    recently added.
- **Moods:** when the server returns a `moods` field on track/album
  objects (Onzoku/Navidrome shape), render them as chips on detail screens
  and use them as the input for the mood recipes (Onzoku populates it from
  tags/genre in 1.0, AcousticBrainz/AudioMuse enrichment post-1.0 — Onzoku
  spec §5.2/§5.8/§13).
- **Onzoku upgrade path (P2, server advertises `sonicSimilarity` /
  `onzoku/v1 getQuickPicks` — Onzoku spec §13):** picks and queues become
  **server-computed** (Onzoku listening stats + AudioMuse sonic similarity),
  making the row cross-device consistent; the client recipe demotes to
  **fallback for unlinked servers and request failures**.
- **The UI is identical either way** — picks render the same, only the
  queue source changes (server-computed vs local heuristic). No
  server-specific code in the row itself. When the server source is
  active, mixes are fresh per press (Onzoku overscans and samples per
  request — Onzoku spec §13); pick cards stay daily-stable.
- **Build:** with M2 step 6 (instant mix / similar tracks).

### 6.12 Music upload (delta v1.3)

`upload.view` (standard OpenSubsonic; Onzoku implements it at M6,
Onzoku spec §5.9). Deliberately light — a file-transfer convenience, not
a library feature:

- **Entry points:** folder context menu **"Upload files…"** everywhere a
  folder is shown (file manager, artist/album views), plus **drag & drop
  of audio files onto a folder** on desktop (uploads into that folder).
- **Gating:** the action appears only when the server supports
  `upload.view` (feature-detect once per server, cached with the server's
  capabilities); against servers without it the action is hidden, never
  a dead button.
- **Flow:** pick files → multipart upload with per-file progress (small
  queue, sequential) → per-file success/failure (bad extension, over
  server cap, network drop). On success the file appears in the library
  — the server ingests it immediately, the client just refreshes the
  affected folder.
- **Destination (delta v1.10):** defaults to the caller's own upload
  library (no `sid`); a picked music folder is sent as its **library
  id** and Onzoku resolves it to that library's root (per-user
  `Uploads/<user>/` for shared libraries). The dialog never sends a
  library id as a folder id.
- **Formats:** the server's scanner whitelist is the arbiter; the client
  offers any audio extension and shows the server's error otherwise.

### 6.13 Lyrics rendering engine (delta v1.4)

The enhanced-lyrics renderer is **frozen to the behavior of the reference
implementation** — the songLyrics v2 test page (`onzoku/tools/lyrics-test.html`
in the Onzoku repo). It is a behavioral reference exactly like the old apps:
the app reproduces its timing model, state machine, and interactions; its
**constants are locked** in the table below. Visual treatment follows §6.1
tokens + the mockups (the test page's fonts/palette are *not* normative);
placement follows §6.2 (full-screen section on compact, tabbed panel on
wide).

**Locked constants (from the reference page):**

| Constant | Value | Meaning |
|---|---|---|
| `LEAD_MS` | 70 | highlight leads the voice — time base `t = audioMs + entry.offset + manualOffset + 70` |
| `FILL_SPEED` | 1.6 | a word's fill finishes early (`f = min(1, (t−start)·1.6/span)`) so the next word never waits on the last |
| `SWEET_MS` | 1000 | cap on the sweep span of a real word cue |
| `LINGER` | 1200 | a line stays active up to 1.2 s past its end, clamped to the next line's start |
| `SCROLL_MS` | 160 | auto-scroll centering duration (cubic ease-out) |
| `SCROLL_RESUME` | 2500 | auto-scroll re-engages 2.5 s after a user scroll |
| `CUE_MIN_SPAN` | 50 | minimum span for a word fill |
| `CUE_TAIL` | 1500 | a last cue with unknown end falls back to `start + 1500` |
| `LINE_TAIL` | 2000 | a line-level end with no next line falls back to `start + 2000` |
| `GLOW_FADE` | 500 | the glow fades out 0.5 s after a word's fill completes |
| `SWEET_HOLD_MS` | 800 | line-level (synthetic) glow: held this long after the instant full-line highlight, then fades `GLOW_FADE` |

**Preparation (pure logic, unit-tested; the entry is never mutated):**
- `cueLine` entries map to `line` by `index`. Several cueLines may
  share one index (multi-agent): the line then carries one column per
  cueLine (see **Multi-agent** below).
- Line start: `line.start`, else the mapped `cueLine.start`.
- Missing cue ends are derived: a cue ends where the next cue starts; the
  last cue of a line runs to `CUE_TAIL` (or the line's known end when
  later).
- Missing line ends are derived: the next synced line's start, else
  `start + LINE_TAIL`.
- **Line-level (no cue) lines get one synthetic whole-line cue**
  (start → derived end, trimmed value, flagged as synthetic). They do
  not sweep: at the cue's start the whole line is highlighted at once
  (full sung color); the glow is then held `SWEET_HOLD_MS` and fades
  `GLOW_FADE` (same fade as a finished word) — no left-to-right fill,
  no `SWEET_LINE_MS` cap (delta v1.6; the old capped sweep is gone).
  The derived end still bounds the window, so a line's highlight ends
  with the voice, not across the instrumental gap.
- Word mode (`hasCues`) = the entry carries `cueLine`.

**Multi-agent (delta v1.5):** a word-synced track can attribute lines
to several voices (`agents[]` + `agentId` on `cueLine`, `role:"bg"` on
backing-vocal cueLines — the server contract is Onzoku spec delta
v1.18). A solo track carries neither field; then none of this applies
(one column, no labels).
- **Columns:** the `cueLine`s sharing an index are the line's columns,
  the `main` agent's column first; a line with no `cueLine` at all is a
  single column of its own `line` value. Each column sweeps its own
  cues with the same word-fill rules above.
- **Grid (shared lines):** a line with more than one non-`bg` cued
  column renders as a grid — the columns sit side by side (the
  reference is 1fr/1fr, 2.5 em gap; the app's layout follows §6.1
  tokens), each column sweeping independently. In a grid line, a
  column whose agent is not singing at `t` is dimmed (idle); the
  singing column(s) stay at full weight.
- **Sides (zones, delta v1.8):** the `main` agent (v1 — the song's
  main artist; the server emits `agents[]` in the track's credit
  order, Onzoku delta v1.20) renders on side 0 (left). The v1000 group
  agent (lrc.red's ensemble choruses — everyone singing at once)
  renders on side 1 (middle, centered); every other voice — features
  (v2+) and other group ids (v2000+), whose semantics are not
  documented — renders on side 2 (right). First appearance in the
  lyrics and line counts do not matter. A line owned by a single
  agent takes that agent's side (a side-1 line is a centered whole
  line, a side-2 line a right-aligned whole line, not a grid); a line
  shared by several agents is a grid and stays left; a line with no
  owning agent inherits the previous line's side.
- **Backing sub-lines:** a line whose single column is `role:"bg"` is
  a sub-line, never a grid column — it renders stacked under its
  parent line (centered when on side 1, right-aligned when on side 2).
  Its active window is its
  own end + 400 ms, and the other lines' next-line-start clamp skips
  bg sub-lines (a sub-line starts inside its parent's span and never
  shortens the parent's window).
- **Agent name labels:** an agent's `name` is shown once, at the
  agent's first line — and only when that line is a grid or off side 0
  (a side-0 solo-side line needs no label). When the source carries no
  names the labels are simply absent — never invented.
- **Owner tests (M2 step 5):** a two-agent word-synced track
  side-by-side with the reference page — grid split at the shared
  line, zone assignment (main agent left, v1000 group centered,
  features right, inherited zones), bg
  sub-lines stacked and aligned to their parent's zone,
  idle dimming of the non-singing column, agent labels once each; a
  solo word-synced track stays a single column with no labels.

**Per-frame tick (runs only while playing — zero idle cost; one-shot
ticks on pause/seek keep the pane correct when the loop is not running):**
- Line state machine `future / active / past`; a line is active until
  `max(end, min(end + LINGER, nextStart))`.
  - Entering `past`: **settle** — all its words marked sung/dim and the
    fill vars cleared; without this a word frozen mid-sweep would keep
    showing half-lit on a dimmed past line.
  - Entering `future` (seek back): **reset** — words back to pristine.
- Active words: left→right fill from `start` to `end` with
  `span = max(CUE_MIN_SPAN, min(end−start, sweet))`; the word's trailing
  space stays outside the word span so the fill edge lands on the glyph;
  a glow (a shadow copy of the word) reveals up to the fill edge and
  fades `GLOW_FADE` after the fill completes; sung words stay lit,
  upcoming words dim.
- Focus (last line with `start <= t`) drives auto-scroll: center the line
  in `SCROLL_MS`; auto-scroll is suspended while the user scrolls and
  re-engages after `SCROLL_RESUME`.
- **Tap-to-seek:** tapping a line (or a word within it) seeks playback
  to the line's (word's) start and resumes playback if paused.

**Entry selection:** with multiple `structuredLyrics` entries, prefer
`kind=main`; keep the owner's prior selection when it still exists; a
selector is offered when more than one entry exists (as on the reference
page).

**Effective mode is visible in the view:** word-level (real `cueLine`) /
line-level (LRC, synthetic sweep) / unsynced (plain text — no highlight,
no auto-scroll) / none / error. Line types render as section chips;
instrumental sections dimmed (§2.1).

**Flutter mapping (implementation notes, not behavior):** preparation +
tick math live in `core/` as pure functions, unit-tested against the
reference page's pure section as the oracle; the view runs a `Ticker`
only during playback; the per-word fill is a per-word `ShaderMask`
(gradient stop at the fill fraction); the glow is a masked shadow-text
layer; auto-scroll is `ScrollController.animateTo` (easeOutCubic,
`SCROLL_MS`).

**Conformance (diagnostics, §6.10):** a pure check per entry — byte
offsets (0-based, inclusive) index exactly `cue.value` inside
`cueLine.value`, and `cue.end` is all-or-nothing within each cueLine —
surfaced in the diagnostics view the way the reference page's readout
does.

**Manual offset:** the lyrics view exposes a manual sync offset (ms,
step 50; positive = lyrics appear sooner) applied on top of
`entry.offset`, as the reference page's offset input; session-scoped
(persistence undecided — revisit in M2 if requested).

**Owner tests (M2 step 5):** karaoke sweep side-by-side with the
reference page on the same track + server (word timing, fill cadence,
glow); line-level instant full-line highlight (no sweep) on a track with long gaps; settle/reset on
forward seek, seek-back, and pause; auto-scroll hand-off on user scroll
and re-engagement; tap-to-seek at line and word level; the offset
control shifting the whole display; entry selector on a multi-language
track.

---

## 7. Incremental build plan

**Method (owner's approach):** every step is build → **owner tests manually
one-by-one** → next step. Each milestone ends in a runnable, testable
increment. Where a step depends on an unproven Flutter capability, a
**spike** (small throwaway proof) runs first and the spec row is finalized
with the spike's findings — implementation never guesses.

Daily test platforms: **Linux desktop (primary) + Android**; tablet/foldable
looks verified via Android emulators. Desktop gets slight priority over
Android because it's easiest to check — but Android is tested at every
milestone where mobile surface is touched.

### M0 — Skeleton & design system
- Scaffold, DI, router, design tokens, 3 themes, Inter, icons (decide package).
- Both shells rendered at all 3 breakpoints (static, no audio).
- **Splash:** cold-start splash animation — logo mark scales in with an
  accent light sweep, wordmark fades up, ~1.2s total, then a ~200ms
  crossfade into the app. **Warm start skips it** (backgrounded →
  foregrounded goes straight to restored content). No tap-to-skip, no
  server dependency: it plays while the first library request is in flight
  behind it.
- Auth: server list, add/edit (token/API-key/legacy), login, multi-server.
- Library browse: albums/artists/playlists/favorites + album/artist/playlist
  detail + search — **read-only, no playback yet**.
- CI: analyze + build Linux/Android(dev)/Web.
- *Spikes:* deep-link dev/release collision; icon set; color-extraction perf
  (prototype only).
- **Owner tests:** theme switching (incl. AMOLED), **splash on cold start**,
  all screens at phone /
  tablet / desktop widths, login + browse + server switch.

### M1 — Playback core (Linux first)
- `PlayerService` + media_kit engine; mini/expanded/fullscreen player.
- Queue engine v1: play/pause/next/prev/seek/volume/repeat/**new shuffle**.
- Reliable error handling (3 retries → visible error → skip).
- Scrobbling; stream quality/format selection **+ tappable quality chip
  (inline next to the title in the mini player / below the NOW PLAYING
  label in the full player — mobile compact and split alike — §5.2)**;
  resume offset.
- *Spikes:* mobile visualizer feasibility (decision only); media_kit gapless
  on Linux.
- **Owner tests:** full playback session on Linux — shuffle correctness,
  repeat modes, prev behavior, error tolerance, scrobble verification
  (server side), quality switching, **quality chip reflects the active
  stream (incl. wifi→mobile downgrade)**.

### M2 — Library feature steps (one at a time, each tested)
1. Favorites polish + context menus everywhere
2. Playlists (full §6.8 scope: CRUD, rename/comment, track add/remove/
   reorder, add-to-playlist context menus, playlist art, play/shuffle,
   share, offline download)
3. Shares (+ deep links `dino://share`)
4. Server queue sync (save/load, 30s, restore-on-launch; **load-not-submit on open, server queue wins** — §5.2 policy)
5. Lyrics (synced + unsynced + **enhanced `songLyrics` rendering** — line
   types, karaoke where v2 available; full-screen sections on compact,
   panel on wide; auto-scroll, comfortable text size; **rendering engine
   per §6.13 (delta v1.4)** — frozen reference test-page behavior)
6. Instant mix / similar tracks (**+ Quick picks row + Radio action —
    §6.11, optimistic playback §5.2**)
7. Auto-extend queue
8. Sleep timer
9. Scan library + **status view**
10. Network-adaptive quality (seamless rules, status chip)
11. Music upload (§6.12 — requires a server that supports `upload.view`)
- **Owner tests:** one checklist item at a time, in order.

### M3 — Desktop platform layer
1. MPRIS + hardware media keys (Linux)
2. Wake lock
3. Discord RPC (+ settings panel)
4. Auto-updater (+ settings status)
5. Keyboard shortcuts pass (space, arrows, `F`, seek keys)
- **Owner tests:** each integration individually on Linux (and Windows if
  available).

### M4 — Android core (dev + release app IDs)
1. `just_audio`/`audio_service` engine swap; background audio + `audio_session` interruption/becoming-noisy handling
2. Media notification + lock screen + media buttons (`MobileAudioPlayerService` queue/MediaItem sync + local `file://` audio & cover support)
3. Deep links (`dino://` & `dinodev://`) via `MainActivity` `kikite/deeplink` channel + `deep_link.dart`
4. Mobile shell pass: MiniPlayer horizontal swipe next/prev, mobile haptics
5. Tablet + foldable emulator passes (all breakpoints)
- **Owner tests:** background playback, lock-screen controls, notification
  correctness, fold/unfold behavior on emulators.

### M5 — Chromecast
- `flutter_chrome_cast` cross-platform bridge (`CastBridge` / `CastController`, conditional `dart:io` import + mobile OS guard so desktop/Web remain isolated).
- Cast session lifecycle; metadata/volume/seek/queue mirroring + local <-> Cast playback handoff (`PlaybackController`).
- **Local-file casting** via embedded `LocalCastServer` HTTP relay (downloaded tracks + cached covers), `audio/*` & `image/*` MIME types, and HTTP `Range` (`206 Partial Content`).
- Multi-device picker (`showCastSheet`) wired to expanded player Cast controls.
- **Owner tests:** cast live tracks; cast downloaded tracks (incl. covers);
  cast → back to local mid-playback; multi-device picker.

### M6 — Offline (mobile)
1. Downloader (`DownloadManager` + `DownloadStorage` concurrent queue, HTTP `206` `.part` resume, Drift v2 `downloaded_tracks` & `download_containers` tables, LRU storage-cap eviction)
2. `DownloadsScreen` + cache manager + Settings storage cap controls + QAM/Detail Download actions
3. Offline playback (`DOWNLOADED` chip) + offline cached covers (`CoverArtView`) + offline lyrics caching/backfill (`trackLyricsProvider`)
4. Offline local-file casting via `LocalCastServer`
- **Owner tests:** airplane-mode playback, download resume after kill,
  cache eviction, cast while offline.

### M7 — Android Auto (+ CarPlay best-effort) *(Deferred)*
- **Android Auto:** spike referencing **Finamp's** Flutter approach (Media3
  based); implement, or document fallback if nothing workable.
- CarPlay: best-effort only (open door — no iOS test device); enable if the
  audio_service config makes it nearly free, otherwise document how to turn
  it on later.
- **Owner tests:** AA via a real head unit or Android Auto emulator.

### M8 — Web target
- Web build (SPA, static + Docker/nginx parity with current web deploy).
- Server-locked config mode (`window.__DINO_SETTINGS__` equivalent, kept).
- Web audio: autoplay policy handling, preloaded-next gapless mitigation,
  visualizer.
- **Owner tests:** deployed Docker instance, server-locked mode, playback
  quality/limits documented.

### M9 — Cut-over → 1.0.0
- Polish pass, code-debt file for the new repo, changelog.
- Client names `Kikite Mobile/Desktop/Web`; deep links live; CI full
  matrix.
- Archive `dino-desktop`; rename `Dino` → `dino-mobile` and archive both;
  README pointers.
- **Release 1.0.0.**

---

## 8. Risk register

| Risk | Blast radius | Mitigation / spike | Fallback |
|---|---|---|---|
| media_kit Windows maturity | Desktop | M1 spike on Linux; M3 Windows check | just_audio (WinRT) engine behind same interface |
| Gapless quality across 3 engines | Core UX | Engine-level settings verified per milestone (M1/M4) | Preloaded-next (web/mobile), mpv native (desktop) |
| `google_cast` plugin maturity | M5 | Spike before commit | Custom CastChannel implementation over a socket layer |
| Local-file casting edge cases (LAN vs loopback, MIME) | M5 | Spike with real devices in M5 | Cast stream-URL proxy from server instead |
| Android Auto in Flutter | M7 | Finamp reference study + spike | Ship 1.0 without AA (was RN-only originally); CarPlay still ships |
| Visualizer on mobile | M1 spike | Feasibility decision early | Desktop/web-only in v1 |
| Color-extraction perf on mobile | Home/player feel | M0 spike; cached palettes; off-main-thread | Precomputed/gradient-only mode |
| Web autoplay + no true gapless | Web | Documented; preloaded-next | Acceptable tradeoff, web is not the showcase platform |
| Network-adaptive rules misfiring | Streaming UX | Pure-logic module, unit-tested; status chip for transparency | Static per-network presets |
| MD5 auth portability | Auth | `pointycastle`/`crypto` md5 — trivial | n/a |

---

## 9. Testing strategy

**Philosophy (owner):** pure logic is the backbone — it gets **heavy** unit
testing. Everything else is verified manually, one feature at a time, via
checklists per milestone (the owner is the functional tester).

### 9.1 Unit tests (heavy) — target: `core/` near-full coverage

| Module | What gets tested |
|---|---|
| **Queue engine** | Play/pause/next/prev semantics; **shuffle** (seeded PRNG determinism, no-dup-until-exhausted, current-first, restore-on-unshuffle); repeat off/all/one; 3-retry error path; auto-extend trigger; empty/edge queues |
| **Scrobbling** | Threshold rules (`min(dur/2, 240s)`), skip/seek/seek-back cases (regression for the old desktop bug), play-scrobble timing |
| **API client** | `subsonic-response` unwrap, token/api-key/legacy auth signing, `formPost`, extension probing + capability cache, timeout behavior, error mapping |
| **Cache layer** | TTL expiry, invalidation, multi-server namespacing, LRU/size eviction |
| **Settings model** | Defaults, migration/versioning, per-server vs global scoping |
| **Downloader** | Concurrency limits, resume metadata, disk-cap eviction order |
| **Quality selector** | Network-tier rules, seamless next-track application, chip state |
| **Lyrics** | LRC timing edge cases (multi-timestamp lines, offsets, seek tolerance), unsynced fallback; **rendering engine (delta v1.4)** — preparation (missing-end derivation, synthetic line cue), multi-agent columns / sides / sub-lines (delta v1.5), line windows + settle/reset transitions, fill fraction + SWEET caps, tap-to-seek targets, byte-offset / cue-end conformance |
| **Scan-status** | Polling state machine (running/done/error) |

- Property-based tests (Dart `test` + seeded generators) for shuffle and
  queue invariants.
- Fakes for `PlayerService` and API so queue-engine tests run without
  audio/network.
- CI gates: `dart analyze` (strict) + `dart test` on every push; build matrix
  per §M0.

### 9.2 Manual verification (owner, one-by-one)

- Every §7 milestone step has an explicit **acceptance checklist row** in the
  milestone plan; a step is done when the owner signs it off.
- Regression checklist for known old-app bugs (carried from both
  CODE_DEBT files) runs at M9 before 1.0: e.g., scrobble-on-skip, volume=0
  UPnP (gone with UPnP, but volume mapping in Cast), queue ops not
  interrupting playback, cast content-type per actual codec, listener leaks
  on server switch, stale `.js`-style duplication (n/a, but duplicated
  patterns checked via lints).

### 9.3 Lints

- `flutter_lints` + strict custom set: no empty catches (a top old-app debt
  item), no magic numbers for UI metrics (must use tokens), no leaked
  timers (lint-able pattern: untracked `Timer`s).

---

## 10. Cut-over & continuity

- Server-side continuity is automatic (queue sync, shares, scrobble history,
  stars all live server-side; the new client speaks the same OpenSubsonic
  API with per-platform client names).
- Deep links: `dino://share`, `dino://add-server` kept on mobile **and**
  desktop (old mobile-only capability becomes cross-platform).
- Old repos: `dino-desktop` → archived; `Dino` → renamed `dino-mobile` →
  archived; both READMEs point to `dino`.
- No state importer.
- First release of new repo: `0.0.1` (pre-release builds) → `1.0.0` at M9.

---

## Open items (to close during M0)

1. Final Android package IDs (release vs dev) + deep-link collision rule.
2. Icon set: `lucide_icons` package vs bundled SVGs.
3. Mobile visualizer: keep or desktop/web-only (M1 spike decides).
4. macOS: verify "buildable from source" at least once before 1.0.
5. iOS / CarPlay: open door — no iOS test device; best-effort at M7, not
   release-blocking.
6. Visualizer placement in the full player: undecided — resolved by the M1
   spike (feasibility + placement together).
7. **Final naming** (app name, repo name, `dino://` scheme, client names) —
   to be settled together with the Onzoku server project's naming; all
   identity values above are provisional until then.
8. UI visual review cadence — resolved iteratively against running M0 builds
   (§6 collaboration note).
9. **UI decisions:** all resolved except ambience-animation polish details
   (duration/easing to be tuned against the running M0 build). Resolved:
   accent (user-selectable, default teal), track rows (Spotify-style),
   settings (grouped list + search), nav (Home/Search/Library/Downloads,
   Settings in header), player layout (compact = centered, wide =
   always-split with Lyrics/Queue tabs, NOW PLAYING header + quality chip
   placement per §5.2/§6.2), width-only breakpoint mapping (compact <600 /
   medium 600–840 keeps mobile shell / expanded >840 desktop shell —
   owner-confirmed against mockup §02b), ambience source (split by
   surface, animated transitions).
