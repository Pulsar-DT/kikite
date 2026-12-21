# Kikite Desktop IPC Protocol (`v1`)

Kikite exposes a lightweight, cross-platform local IPC bridge on **Linux, macOS, and Windows** so external desktop integrations — compositor widgets (Denial, Waybar, Quickshell, AGS, Eww), macOS bars/launchers (SketchyBar, Raycast, SwiftBar), Windows tools (YASB, Rainmeter, AutoHotkey, Stream Deck), OBS overlays, and CLI wrappers — can inspect playback state, stream real-time updates, fetch cover art and synced lyrics, and control playback using **one uniform HTTP/JSON + SSE protocol**.

---

## Discovery & Transports

Every desktop platform speaks the exact same HTTP/1.1 + JSON + Server-Sent Events (SSE) contract.

### 1. Loopback HTTP (Linux, macOS, Windows)
- Binds exclusively to IPv4 loopback (`127.0.0.1`), default port **`47823`** (`http://127.0.0.1:47823`).
- If port `47823` is already in use, Kikite automatically falls back to an ephemeral loopback port and records the bound port in the discovery file.

### 2. Unix Domain Socket (Linux & macOS, optional alias)
- Speaks the **exact same HTTP/JSON + SSE protocol** over a `0600` per-user Unix socket:
  - **Linux:** `$XDG_RUNTIME_DIR/kikite/ipc.sock` (fallback `~/.cache/kikite/ipc.sock`)
  - **macOS:** `~/Library/Application Support/kikite/ipc.sock`
- Example:
  ```bash
  curl --unix-socket "$XDG_RUNTIME_DIR/kikite/ipc.sock" http://localhost/state
  ```

### 3. Discovery File (`ipc.json`)
On startup, Kikite atomically writes a JSON discovery file (and removes it on clean shutdown):

| OS | Default Path |
| --- | --- |
| Linux | `$XDG_RUNTIME_DIR/kikite/ipc.json` (fallback `~/.cache/kikite/ipc.json`) |
| macOS | `~/Library/Application Support/kikite/ipc.json` |
| Windows | `%LOCALAPPDATA%\kikite\ipc.json` |

```json
{
  "protocolVersion": 1,
  "appVersion": "0.0.84",
  "pid": 12345,
  "host": "127.0.0.1",
  "port": 47823,
  "url": "http://127.0.0.1:47823",
  "socketPath": "/run/user/1000/kikite/ipc.sock"
}
```

> `socketPath` is omitted on Windows or if Unix socket binding was unavailable.

---

## Security Model

Because the server binds to loopback HTTP on desktop machines that also run web browsers, Kikite enforces three lightweight protections that never interfere with native integrations:

1. **No cross-origin browser access:** Any request carrying an `Origin` header is rejected with `403 Forbidden`.
2. **DNS-rebinding guard:** On TCP loopback, the `Host` header (if present) must resolve to `127.0.0.1`, `localhost`, or `::1`; other hosts receive `403 Forbidden`.
3. **Strict JSON POSTs:** `POST /control` requires `Content-Type: application/json`, caps request bodies at **16 KiB** (`413`), and rejects malformed JSON with `400 Bad Request`.

---

## Endpoints

### `GET /health` (alias `GET /`)
Quick liveness and protocol version check.

```json
{
  "ok": true,
  "protocolVersion": 1,
  "appVersion": "0.0.84"
}
```

---

### `GET /state`
Returns the current playback snapshot (`Cache-Control: no-store`).

```json
{
  "protocolVersion": 1,
  "playing": true,
  "positionMs": 42150,
  "positionUpdatedAtMs": 1766270400000,
  "durationMs": 214000,
  "volume": 0.85,
  "speed": 1.0,
  "shuffled": false,
  "repeatMode": "off",
  "starred": true,
  "track": {
    "id": "tr-101",
    "title": "Night Drive",
    "artist": "Synthwave",
    "artists": ["Synthwave"],
    "album": "Neon",
    "albumId": "al-42",
    "durationMs": 214000,
    "coverArt": "al-42",
    "coverPath": "/home/user/.cache/kikite/covers/...",
    "hasCover": true,
    "starred": true
  },
  "session": {
    "id": "sess-1",
    "listeners": 2,
    "federated": false
  }
}
```

- `track` is omitted when no track is loaded.
- `track.coverPath` is included when a local downloaded or cached cover file is already on disk; use `GET /cover` to fetch artwork bytes reliably over HTTP on any platform.
- `session` is included when Kikite is in an active Listen-Along session.
- **Smooth progress bar & synced lyrics interpolation:** When `playing` is `true`, compute the live position client-side without polling:
  ```
  livePositionMs = min(durationMs, positionMs + (nowMs - positionUpdatedAtMs) * speed)
  ```

---

### `GET /events` (Server-Sent Events)
Long-lived SSE stream (`text/event-stream; charset=utf-8`).

- Immediately emits an initial `event: state` frame containing the same JSON object as `GET /state`.
- Emits a new `event: state` frame whenever track, play/pause, favorite, volume, speed, shuffle, repeat, duration, cover cache, session, or seek (`> 2s` jump) state changes.
- Sends a `: keepalive` comment every 25 seconds while idle.

```text
event: state
data: {"protocolVersion":1,"playing":true,"positionMs":1200,...}

: keepalive
```

---

### `GET /cover[?trackId=<id>]`
Returns the artwork image bytes (`image/jpeg`, `image/png`, `image/webp`, or `image/gif`) for the requested `trackId` (or the currently playing track when `trackId` is omitted).

- Uses Kikite's local downloads and cover disk cache, fetching from the active server on demand if needed — external plugins never need Subsonic credentials.
- Returns `404 {"error":"cover unavailable"}` when no artwork exists.

---

### `GET /lyrics[?trackId=<id>]`
Returns a JSON array of OpenSubsonic `StructuredLyrics` objects for `trackId` (defaulting to the currently playing track when `trackId` is omitted).

Each item follows Kikite's structured lyrics schema (`lang`, `synced`, `offset`, `source`, `timing`, `instrumental`, `line` array of `{start, value}`, and optional `cueLine` array for word-by-word timing).

- Returns `200 []` if no lyrics are found for the track.
- Returns `404 {"error":"lyrics unavailable"}` if no track is loaded and no `trackId` was supplied.

---

### `GET /search?q=<query>`
Returns a JSON array of up to 20 matching tracks from the active OpenSubsonic server (`search3`, song results only).

```json
[
  {
    "id": "tr-101",
    "title": "Night Drive",
    "artist": "Synthwave",
    "album": "Neon",
    "coverArt": "al-42"
  }
]
```

- Returns `200 []` when no tracks match.
- Returns `404 {"error":"search unavailable"}` when `q` is empty or no server is configured.

---

### `POST /control`
Sends a playback or window control command. Requires `Content-Type: application/json`.

**Request:**
```json
{ "action": "<name>", "value": "<optional>" }
```

**Response:**
- `200 OK`: `{"ok":true}`
- `400 Bad Request`: `{"error":"..."}` (unknown action, missing/out-of-range value, or invalid JSON)
- `415 Unsupported Media Type`: missing `Content-Type: application/json`

| Action | `value` | Description |
| --- | --- | --- |
| `play` | *(none)* | Resumes playback if paused with a track loaded |
| `pause` | *(none)* | Pauses playback if playing |
| `togglePlayPause` | *(none)* | Toggles play/pause |
| `stop` | *(none)* | Pauses and seeks back to `0` ms |
| `next` | *(none)* | Skips to the next track |
| `previous` | *(none)* | Restarts current track or goes to previous track |
| `seek` | number (`>= 0`, ms) | Seeks to an absolute position in milliseconds |
| `seekRelative` | number (ms, +/-) | Seeks relative to current position (clamped to track bounds) |
| `volume` | number (`0.0`–`1.0`) | Sets playback volume and persists the preference |
| `shuffle` | optional `bool` | Sets shuffle state when `bool` is provided, or toggles when omitted |
| `repeat` | optional `"off" \| "all" \| "one"` | Sets repeat mode when provided, or cycles when omitted |
| `speed` | number (`0.5`–`2.0`) | Sets playback speed multiplier |
| `toggleStar` | *(none)* | Stars/unstars the currently playing track |
| `playTrack` | `trackId` (string) | Plays a track from the current queue by id |
| `raiseWindow` | *(none)* | Brings the Kikite window to the foreground |
| `toggleWindow` | *(none)* | Shows or hides the Kikite window |

---

## Quick Examples

### `curl` (Linux / macOS / Windows)
```bash
# Read current state
curl -s http://127.0.0.1:47823/state | jq

# Watch live updates via SSE (zero polling)
curl -N http://127.0.0.1:47823/events

# Fetch current track artwork
curl -s http://127.0.0.1:47823/cover -o /tmp/kikite-cover.jpg

# Fetch current track synced lyrics
curl -s http://127.0.0.1:47823/lyrics | jq

# Search the library
curl -s 'http://127.0.0.1:47823/search?q=night' | jq

# Control playback
curl -X POST http://127.0.0.1:47823/control \
  -H 'Content-Type: application/json' \
  -d '{"action":"togglePlayPause"}'

curl -X POST http://127.0.0.1:47823/control \
  -H 'Content-Type: application/json' \
  -d '{"action":"volume","value":0.6}'
```

### PowerShell (Windows)
```powershell
$ipc = Get-Content "$env:LOCALAPPDATA\kikite\ipc.json" | ConvertFrom-Json
Invoke-RestMethod "$($ipc.url)/state"
Invoke-RestMethod -Method Post "$($ipc.url)/control" `
  -ContentType 'application/json' `
  -Body '{"action":"next"}'
```
