# Listen-Along Sessions & Discord Rich Presence

Kikite supports real-time multi-device playback handoff, **Federated Listen-Along** across separate Onzoku servers, **Temporary Guest Listen-Along** with zero account setup, precision **PLL micro-sync**, and both **Local Desktop** and **Server-Side Discord Rich Presence**.

![Federated Listen-Along Sessions](./images/modular-sessions.png)

---

## Shared & Federated Listen-Along Sessions

Open the **Sessions** sheet from the desktop sidebar, player action bar, or a `sessions` workspace tile. The Sessions sheet uses an **opaque, high-contrast surface** so controls, participant lists, and synced queues stay crisp and legible over any album-art backdrop.

### How Session Joining Works (3-Tier Fallback)

When you join an invite link (`kikite://session/<CODE>?server=<url>`) or enter a session code + host URL, Kikite automatically selects the best mode:

1. **Authenticated Direct Join:** If you already have a saved Onzoku server matching `<url>`, Kikite joins directly with your account.
2. **Federated Join:** If you are signed into a different Onzoku server that has **federation enabled**, Kikite joins through your server's federation bridge — letting participants from different Onzoku servers queue tracks from their own libraries with federated queue thumbnails and lyrics.
3. **Temporary Guest Listen-Along Mode:** If you have **no Onzoku server configured** (even straight from the onboarding screen!) or your server does not have federation enabled, Kikite joins as a temporary guest via `/rest/onzoku/sessions/guest/*`.

### Temporary Guest Mode (`guestToken`)

- Uses a **session-scoped `guestToken`** stored strictly in memory — no server record is saved to your local database and no account is required.
- Streams audio, artwork, and synced lyrics directly from the host session's guest endpoints.
- Supports **origin-server peer-track routing** when federated peers add tracks to a session you joined as a guest.
- Leaving the session (or closing Kikite) immediately discards the temporary `guestToken`.

---

## Precision Playback Synchronization

Listen-Along sessions keep every participant — across Linux, macOS, Windows, Android, iOS, TV, and Web — locked to the exact same beat:

- **NTP-Style Clock Offset Estimation:** Continuously measures clock skew and network round-trip time (RTT) between your device and the host server.
- **Coordinated Start (`startAtMs`):** Schedules track transitions and join starts ahead of network RTT so all devices begin playing together smoothly instead of double-seeking or stuttering.
- **PLL Micro-Sync (Phase-Locked Loop):** Continuously absorbs subtle sub-second clock drift using gentle, inaudible playback-rate micro-adjustments — keeping listeners phase-locked without jarring mid-song seeks or audio hiccups.
- **Loop Sync:** Synchronizes `Repeat-One` and `Repeat-All` same-track restarts cleanly across every participant in the session.
- **Explicit `seekRevision` Sync:** Explicit mid-song seeks increment `seekRevision` so every listener snaps accurately to the new timestamp, backed by a hardened SSE watchdog and heartbeat recovery for patchy mobile/Wi-Fi links.
- **Fast "Listen on this device" (Listen Here):** Switch active playback output to your current phone, desktop, or Always-Ready TV target with near-instant handoff and clean leave/transfer semantics.

---

## Deep Links (`kikite://` & `onzoku://`)

Kikite registers `kikite://` and `onzoku://` custom URL schemes across **Android, iOS, macOS, Windows, and Linux** (via single-instance `$XDG_RUNTIME_DIR/kikite.instance.sock` forwarding on Linux):

- **Join a Session:** `kikite://session/<CODE>` or `kikite://session/<CODE>?server=https://music.example.com`
- **Pair a TV / Device:** `kikite://pair/<CODE>?server=https://music.example.com`
- **QR Code Sharing (Sessions & Shares):** Generate scannable QR codes directly in the **Sessions** sheet and **Public Shares** manager so nearby friends can scan and join or open shared links immediately.
- Clicking a Discord **Join Listen-Along** button or pasting an invite URL into the Join Session dialog routes directly into the session.

---

## Discord Rich Presence

Kikite supports **two complementary Discord presence modes**:

### 1. Desktop Rich Presence (Local IPC — **Settings → Discord**)
Available on **Windows, macOS, and Linux** when the Discord desktop app is running locally (configured in **Settings → Discord**):
- **Show when paused:** Keep your activity visible while playback is paused.
- **Show timestamps:** Display live elapsed/remaining track progress in Discord.
- **Status display line:** Choose whether Discord displays the **App name**, **Song title**, or **Artist name**.
- **Activity type:** `Listening`, `Playing`, `Watching`, or `Competing`.
- **Cover art source:**
  - `Server` — Uses public server artwork first; local/LAN servers fall back to MusicBrainz + Cover Art Archive (CAA).
  - `MusicBrainz` — Prefers MusicBrainz + CAA, falling back to public server art.
  - `None` — Shows the default Kikite icon.
- **Listen-Along Party & Join Button:** When hosting or participating in a shareable Listen-Along session, Kikite publishes party size, Listen-Along thumbnails, and a **Join** button that hands off `kikite://session/<CODE>?server=<url>` to friends.
- **Custom Client ID:** Override the default Discord Application Client ID if desired.

### 2. Server-Side Discord Gateway Presence (**Onzoku Manager (`/onzoku`) → Discord Presence**)
When connected to an **Onzoku** server, configure **Server-Side Discord Presence** in **Onzoku Manager (`/onzoku`) → Discord Presence** (via token or QR login). Because Onzoku updates Discord directly on your behalf, your listening status — including track artwork, timestamps, and Listen-Along invites — updates even when listening from **Android, iOS, Android TV, Web, CarPlay, or Android Auto**.
