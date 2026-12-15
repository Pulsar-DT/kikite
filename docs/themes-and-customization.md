# Themes & Customization

Kikite pairs **8 curated multi-tone themes** and **6 accent palettes** with dynamic album-art color extraction, full-bleed edge-to-edge backdrops, and desktop window chrome controls.

![8 Curated Themes and Foldable Book Mode](./images/themes-editorial.jpg)

---

## 8 Curated Multi-Tone Themes

Choose your base surface palette in **Settings → Appearance → Theme**:

| Theme | Aesthetic |
|---|---|
| **`Dark`** | Balanced neutral dark slate tuned for long listening sessions. |
| **`Light`** | Crisp high-contrast daylight palette with harmonized surfaces. |
| **`AMOLED`** | True `#000000` pure black canvas optimized for OLED displays. |
| **`Midnight`** | Deep indigo-navy night palette with cool tonal depth. |
| **`Nordic`** | Calm frosted arctic slate tones. |
| **`Espresso`** | Warm roasted coffee and dark amber surfaces. |
| **`Sakura`** | Soft rose-tinted evening aesthetic. |
| **`Forest`** | Rich evergreen and deep moss palette. |

Every theme subtly harmonizes its neutral surfaces, borders, and analogous secondary/tertiary tones with your chosen **Accent Color** (`Teal`, `Green`, `Blue`, `Purple`, `Orange`, or `Pink`).

On mobile, Kikite can also update its **dynamic app icon** to match your selected accent color.

---

## Dynamic Album-Art Ambience & Color Palettes

Configure global backdrop ambience in **Settings → Appearance → Background ambience**:

- **`Blur`** — Soft, full-bleed blurred album artwork behind detail and player views.
- **`Gradient`** — Smooth multi-stop gradient derived from the active cover art's dominant and secondary colors.
- **`Solid`** — Clean solid surface tinted from the cover palette.
- **`None`** — Pure theme surface with no artwork tinting.

### Per-Preset & Full-Bleed Edge-to-Edge Backdrops

Inside the [Visual Layout Editor](./player-layouts-and-editor.md), each modular player preset can independently override:
- **Background Mode (`bgMode`):** `theme`, `ambient_blur`, `ambient_gradient`, `cover_dominant`, `cover_secondary`, or `static_color` (with configurable `bgScrim` `0.0–0.9`).
- **Surface Mode (`surfaceMode`):** `theme`, `cover_tinted`, `transparent`, or `static_color`.
- **Accent & Foreground Modes:** Follow the app theme, dynamically track `cover_dominant` / `cover_secondary`, or lock to a custom hex color (`auto` contrast foreground ensures text stays readable over any artwork).
- **Full-Bleed (`bleed`):** Set `bleed: true` on artwork, visualizers, or backdrops and `headerStyle: hidden` to create edge-to-edge full-bleed Now Playing layouts.

---

## Desktop Window Chrome (Custom vs. Native Titlebar)

On **Linux, macOS, and Windows**, navigate to **Settings → Appearance → Custom window titlebar (frameless)**:

- **Enabled (Custom Frameless Titlebar):** Flush, Fitts'-law window controls integrated directly into Kikite's top chrome, with edge resizing on Windows (Win32 DWM), macOS, and Linux (Wayland & X11).
- **Disabled (Native Titlebar):** Uses your operating system or window manager's standard titlebar and window decorations.

> If Kikite prompts you after toggling this setting, restart the app to apply the new window chrome cleanly.

---

## Foldables & High-Resolution Displays

- **Foldable Support (`MediaQuery.displayFeaturesOf`):** Automatically adapts to **Book mode** (hinge-aligned split panes in Expanded Player and Server Admin) and **Tabletop / Flex mode** (artwork/lyrics on the upper half, controls on the lower half).
- **4K / HiDPI `AppScale`:** Automatically scales UI density smoothly from `1.0×` (`<= 1280px`) up to `1.55×` on 4K (`3840px+`) monitors.
- **Ultra-Narrow & Ultra-Wide:** Dedicated layout polish for cover screens (`< 340dp`) and ultra-wide displays (`>= 1920dp`).

---

## Synced Per-User Preferences (Onzoku)

When connected to an **Onzoku** server, your visual preferences (theme, accent color, ambience, and custom player layout presets) sync automatically across your devices, while hardware-specific settings (like local audio output device, cache sizes, and desktop window chrome) stay local to each device.
