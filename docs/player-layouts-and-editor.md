# Player Layouts & Visual Editor

Kikite's **Modular Player Layout Engine v2** lets you design, customize, preview, and share your exact Now Playing experience. Configure layouts in **Settings → Player Layouts** or tap the edit action directly from the Expanded Player.

![Kikite Mobile Portrait Layouts Showcase](./images/mobile-layouts-showcase.png)

---

## Aspect Buckets: Portrait vs. Landscape

Layouts are stored independently per orientation so your phone, tablet, and desktop monitor each get an ergonomic design:

- **Portrait (`6×12` grid, 9:16 default aspect)** — Used whenever `height > width` (phones, vertical monitors, narrow split-screen windows).
- **Landscape (`12×8` grid, 16:9 default aspect)** — Used whenever `width >= height` (desktop windows, tablets in landscape, foldables in Book mode).

You can edit both buckets inside the same preset and switch between them in the Visual Editor.

---

## 10 Built-In Default Presets

Kikite ships with **10 curated default presets** (each with tuned Portrait and Landscape layouts) plus shared helper sub-layouts (`_Lyrics` and `_Queue`):

| Preset | Style & Best For |
|---|---|
| **`Immersive`** | Default ambient player with full-bleed cover-art gradient ambience, crisp rounded artwork, inline audio specs, collapsible side panel, and distraction-free transport controls. |
| **`Lumina`** | Borderless ambient lyrics experience pairing dynamic cover-art ambience with real-time synced lyrics, volume slider, and one-tap `_Queue` switching. |
| **`Pulse`** | Modern portrait-forward layout combining bold artwork, waveform/pill seekbar, inline ratings, and quick-access controls. |
| **`Horizon`** | Balanced multi-panel split dashboard pairing cover art, audio signal path, spotlight lyrics, and quick actions. |
| **`Wave`** | Expressive artwork paired with a smooth area audio visualizer and quick-access `_Lyrics` & `_Queue` layout buttons. |
| **`Hi-Res`** | Audiophile-focused layout highlighting codec, bitrate, quality profile, ReplayGain signal path, queue, and precision transport bar. |
| **`Prism`** | Clean, high-contrast modular portrait & desktop layout with crisp card geometry and cover-tinted accents. |
| **`Aura`** | Soft, atmospheric cover-art backdrop layout emphasizing ambient visual flow and minimal chrome. |
| **`Console`** | Studio workstation featuring an AudioMotion-inspired heat-gradient LED spectrum analyzer, live 10-band parametric EQ, Audio Specs, and docked Queue. |
| **`Turntable`** | Vinyl lounge layout placing spinning vinyl artwork inside a radial audio visualizer with spotlight lyrics and an ambient clock. |

![Kikite Console Layout](./images/layout-console.png)

![Kikite Turntable Layout](./images/layout-turntable.png)

### Sub-Layouts (`_Lyrics` & `_Queue`)

Any preset whose name starts with an underscore (`_`), such as the built-in **`_Lyrics`** and **`_Queue`** presets, is treated as a **sub-layout**:

- Sub-layouts sort neatly to the bottom of preset pickers with muted styling so they don't clutter your primary layout list.
- Bind a **`Layout Button` (`layoutSwitch`)** tile to jump into `_Lyrics` or `_Queue`, and use the special **`__back__`** target (`layoutBack`) to pop back to the previous layout (`backSteps` configurable from `0` to `10`, where `0` returns directly to your primary layout).

---

## All 23 Atomic Modules

Every modular layout is composed from **23 rearrangeable modules** organized into 5 categories in the Visual Editor palette:

### Media
1. **`artwork` (Album Artwork)** — Supports `contain`/`cover` fit, shapes (`rounded`, `square`, `circle`, `vinyl` with spinning animation), edge fades (`none`, `bottom`, `radial`), and elevated shadow.
2. **`visualizer` (Audio Visualizer)** — Full per-tile `VisualizerConfig` override (volume-invariant on all platforms; 7 styles, 3 color modes, 12–1024 bands, sensitivity, smoothing, bar gap, peak hold, reflection).
3. **`spacer` (Spacer / Backdrop)** — Visual spacing or backdrop panel (`empty`, `divider_h`, `divider_v`, `glass_card`).

### Info
4. **`trackInfo` (Track Info)** — Title, artist, album with alignment (`left`, `center`, `right`), text scale (`0.7×`–`1.6×`), inline audio specs, combined artist/album line, accented artist, trailing actions, and optional header subtitle.
5. **`audioSpecs` (Audio Specs & Codec)** — Codec, sample rate, bit depth, bitrate, and ReplayGain badge (`auto`, `inline_line`, `badge_pill`, `pills`, `table`).
6. **`signalPath` (Audio Signal Path)** — Detailed source-to-output audio chain breakdown.
7. **`upNextPreview` (Up Next Strip)** — Compact preview of the next track in your queue.
8. **`clock` (Ambient Clock)** — Live clock with 12h/24h toggle (`clock24h`) and optional date display (`clockShowDate`).

### Controls
9. **`seekbar` (Seekbar)** — 4 visual styles (`slider`, `thick_pill`, `waveform`, `minimal_line`), timestamp positioning (`below`, `inline`, `above`, `hidden`), elapsed vs. remaining time toggle, **desktop hover scrub preview** (showing exact hovered timestamp before clicking), **audiobook/long-form bookmark ticks**, and **A-B loop brackets** when A-B looping is active.
10. **`playbackButtons` (Playback Buttons)** — Configurable button sets (`play_only`, `prev_play_next`, `full_5`, `with_skip15`), play button styles (`filled_circle`, `white_circle`, `squircle`, `plain_icon`, `outlined`), spacing (`spread`, `clustered`), and button scale (`0.7×`–`1.5×`).
11. **`volumeSlider` (Volume Slider)** — Horizontal or vertical orientation, styles (`slider`, `thick_pill`, `compact`), and optional mute/volume icons.
12. **`transport` (Now Playing & Transport)** — All-in-one compact transport module with optional scrubber, volume, and shuffle/repeat overrides.

### Actions
13. **`actionBar` (Action Bar)** — Horizontal or vertical bar of customizable player actions (`icon_only`, `icon_with_label`, `pills`, `segmented`) with per-action icon & color overrides.
14. **`actionButton` (Single Button)** — Trigger any of the 24 canonical player actions (`dismiss`, `playPause`, `previous`, `next`, `shuffle`, `repeat`, `skipBack15`, `skipForward15`, `favorite`, `more`, `queue`, `lyrics`, `devices`, `cast`, `speed`, `sleepTimer`, `quality`, `equalizer`, `addToPlaylist`, `share`, `mute`, `layoutSwitch`, `layoutBack`, `editLayout`) in `icon_only`, `filled_circle`, `white_circle`, `squircle`, `pill`, or `outlined` styles.
15. **`layoutSwitch` (Layout Button)** — Dedicated button to switch to another preset or sub-layout (`pill`, `icon_only`, `text_tab`, `fab`).
16. **`rating` (Star Rating)** — Interactive 1–5 star track rating control.
17. **`quickChips` (Quick Action Chips)** — Compact row of quick-access utility chips.

### Panels
18. **`lyrics` (Synced Lyrics)** — Modes (`scrolling`, `spotlight`, `caption`), alignment (`left`, `center`, `right`), karaoke word-sync toggle, scale (`0.7×`–`1.5×`), top/bottom edge fade, tap action (`seek` or `open_lyrics`), optional tabbed `Queue | Lyrics` switcher (`showQueueTab`) with independent **Lyrics tab background** (`lyricsBackgroundStyle`), and **Hide background in fullscreen** (`hideBgInFullscreen`, enabled by default).
19. **`queue` (Queue)** — Powered by the unified `SharedQueueList` with drag-to-reorder, 1-tap remove, swipe-to-dismiss, and configurable row density.
20. **`equalizer` (10-Band Equalizer)** — Live interactive 10-band parametric EQ & preamp panel.
21. **`sessions` (Listening Sessions & Outputs)** — Live Listen-Along session & audio output switcher panel.
22. **`library` (Library & Search Browser)** — Docked library/search browser panel inside the player workspace.
23. **`albumTracklist` (Album Tracklist)** — Tracklist for the currently playing album.

---

## Visual Editor & Precision Positioning

### Grid Density (`1×`–`4×`) & Normalized Relative Positioning

The Visual Editor supports **1×, 2×, 3×, and 4× snap grid density**:

- Every tile stores exact normalized relative coordinates (`normX`, `normY`, `normW`, `normH` in `0.0..1.0`) alongside backward-compatible grid spans.
- **Switching grid density never shifts existing tiles** — you can place major panels at `1×` and then switch to `2×` or `4×` to fine-tune buttons, dividers, or overlays without disturbing anything already on the canvas.

### Overlapping Tiles, Z-Order, Auto-Hide & Full-Bleed

- **Overlapping (`allowOverlap`)** & **Z-Order (`zIndex`)**: Layer tiles on top of each other (for example, placing `artwork` with `artShape: vinyl` centered over a `radial` `visualizer`, or floating a `layoutSwitch` button over artwork).
- **Full-Bleed (`bleed`)**: Allow a tile to ignore canvas padding and extend edge-to-edge across the viewport.
- **Inactivity Auto-Hide & Collapsible Panels:** Optionally fade controls on idle and let adjacent tiles expand cleanly when a side panel hides.
- **Canvas Tokens**: Customize `canvasPadding` (`0–40`), `tileGap` (`0–28`), and `tileRadius` (`0–28`) per preset.

### Universal Per-Tile Colors, Surfaces & Icons

Every tile supports granular visual overrides:
- **Colors**: `fgColor`, `accentColor`, `iconColor`, `borderColor`, and custom background `bgColor` (accepting `#RGB`, `#RRGGBB`, or `#AARRGGBB`).
- **Surface & Chrome**: `bgStyle`, `showBorder`, `showHeader`, `opacity` (`0.05`–`1.0`), per-tile `radius` override, and `shadow`.
- **Custom Icons**: Choose from 40+ curated Lucide icon keys (`play`, `heart`, `star`, `lyrics`, `queue`, `disc`, `wave`, `sparkles`, `layers`, `radio`, etc.) for buttons and action bars.

### Header Chrome & Pullout Drawer Styling

Each preset configures its own top chrome and bottom pullout queue/lyrics drawer via `WorkspaceStyleConfig`:

- **`headerStyle`**:
  - `standard` — Full player header bar
  - `minimal` — Compact, low-profile top bar
  - `hidden` — Completely hidden for edge-to-edge custom layouts (pair with a `dismiss` `actionButton` if desired)
- **`bottomDrawerMode`**:
  - `auto` — Shows the pullout queue/lyrics bar automatically when the layout does not already include a Queue/Lyrics panel
  - `always` — Always show the bottom pullout drawer
  - `never` — Hide the bottom pullout drawer
- **Pullout Drawer Styling**: Customize `drawerBgMode` (`auto`, `cover_tinted`, `transparent`, `static_color`), `drawerBgHex`, `drawerFgHex`, `drawerAccentHex`, `drawerOpacity` (`0.2`–`1.0`), and `drawerRadius` (`0`–`32`).

---

## Live Preset Preview, Draft/Undo & Keyboard Shortcuts

### Live Preset Preview
In **Settings → Player Layouts**, tap **Preview** on any preset to open the interactive full-screen **Live Preset Preview** modal. It renders the preset with your real active track, live visualizer, and working controls before you commit to applying it.

### Local Draft, Undo/Redo & Save Protection
When editing a layout directly in the Visual Layout Editor:
- Changes apply to an isolated **local draft** first (leaving your saved layout untouched until you explicitly save, with a confirmation guard if navigating away with unsaved edits).
- Full **Undo / Redo** history stack lets you step backward and forward through tile moves, resizes, style edits, and deletions.

### Visual Editor Keyboard Shortcuts

| Shortcut | Action |
|---|---|
| `Ctrl+Z` / `Cmd+Z` | Undo |
| `Ctrl+Shift+Z` / `Cmd+Shift+Z` / `Ctrl+Y` | Redo |
| `Ctrl+S` / `Cmd+S` | Save layout draft in place |
| `Ctrl+D` / `Cmd+D` | Duplicate selected tile |
| `Arrow Keys` | Nudge selected tile by 1 grid step |
| `Shift+Arrow Keys` | Resize selected tile by 1 grid step |
| `Delete` / `Backspace` | Delete selected tile |
| `Escape` | Exit live preview or deselect active tile |

---

## Expanded Player Gestures, Desktop Mini-Player & Drag-and-Drop

- **Expanded Player Artwork Touch Gestures:** Swipe left/right across the expanded player artwork to skip to the next or previous track, and double-tap the left or right half of the artwork to seek **`-10s` / `+10s`** instantly.
- **Seekbar Hover Preview, Bookmark Ticks & A-B Loop Brackets:** Hover over the seekbar on desktop to preview the target timestamp before seeking; active long-form bookmarks appear as tick marks along the bar, and active A-B loops highlight the repeated phrase with visible A-B brackets.
- **Dedicated Compact Desktop Mini-Player Surface:** Switch into a standalone compact desktop mini-player window (**~340×480**, resizing cleanly down to an **ultra-compact strip at 300×180**) featuring an **always-on-top pin** toggle, full transport controls, and a slide-out **Up Next** drawer.
- **Desktop Drag-and-Drop:** Drag tracks and albums directly from library lists, album pages, or search results onto the **docked Queue** or **sidebar playlists** to enqueue or add them without opening context menus.

---

## Import, Export & Syncing Presets

- **Account Sync (Onzoku):** Your custom presets and active layout selection automatically sync to your Onzoku user profile across devices.
- **Clipboard Sharing (Base64 / JSON):** One-click copy and paste of any preset via the layout clipboard as a cycle-safe, compact `kikite-layout:v1:<base64>` string (or raw JSON) directly inside **Settings → Player Layouts**.
