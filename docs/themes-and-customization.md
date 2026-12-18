# Themes & Customization

Kikite pairs **10 themes** (**8 curated multi-tone themes** + **Material You** & **Material You AMOLED** dynamic themes), an **Auto Light/Dark system theme pair**, and **6 accent palettes** with dynamic album-art color extraction, desktop window transparency, and system tray controls.

![Kikite Themes: Midnight, Light, Espresso, Sakura and Material You (Dynamic)](./images/themes-editorial.png)

---

## 10 Themes (8 Curated Multi-Tone + Material You Dynamic)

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
| **`Material You`** | Live-reloading dynamic palette auto-detected from your OS, desktop environment, or `matugen` / GTK color tokens. |
| **`Material You AMOLED`** | True-black `#000000` AMOLED surfaces paired with live Material You / `matugen` / OS accent colors. |

Every curated theme subtly harmonizes its neutral surfaces, borders, and analogous secondary/tertiary tones with your chosen **Accent Color** (`Teal`, `Green`, `Blue`, `Purple`, `Orange`, or `Pink`).

On mobile, Kikite can also update its **dynamic app icon** to match your selected accent color.

### Auto Light/Dark System Theme Pair

Enable **Settings → Appearance → Follow system light/dark** to pair independent **Light mode theme** (`Light` or `Material You`) and **Dark mode theme** (any dark-capable theme, including `Dark`, `AMOLED`, `Midnight`, `Nordic`, `Espresso`, `Sakura`, `Forest`, `Material You`, or `Material You AMOLED`) choices. Kikite automatically switches between your chosen Light and Dark themes whenever your OS appearance changes.

---

## Material You (System Dynamic Theme & Live Hot-Reload)

Selecting **Material You** in **Settings → Appearance → Theme** automatically detects your system's dynamic color palette and updates Kikite in real time without restarting.

### Auto-Detection Priority Order

1. **`~/.config/kikite/colors.json`** — Dedicated JSON token file (ideal for `matugen`, `wallust`, or custom wallpaper-driven scripts).
2. **GTK4 / GTK3 CSS (`@define-color`)** — Parses `~/.config/gtk-4.0/gtk.css` and `~/.config/gtk-3.0/gtk.css` (following `@import` directives) for Material You / adw-gtk3 / matugen color definitions.
3. **XDG Desktop Portal** — Queries `org.freedesktop.portal.Settings` for accent color and color-scheme preference on Linux desktops (GNOME, KDE Plasma, Hyprland, Sway, Cosmic, etc.).
4. **Native Platform Dynamic Palettes** — Reads Android 12+ `CorePalette` (Material You wallpaper colors) and Windows / macOS native system accent colors.
5. **Platform Brightness Fallback** — Gracefully falls back to a clean Material 3 `ColorScheme` matching system dark/light mode on Web and iOS.

### Live Hot-Reload (`Directory.watch()`)

On desktop, Kikite watches `~/.config/kikite/` and your GTK config directories with `Directory.watch()` (debounced), so changing your wallpaper or regenerating colors with `matugen` hot-reloads the entire Kikite UI immediately.

### Ready-to-Paste `matugen` Template

Add this template to `~/.config/matugen/templates/kikite-colors.json`:

```json
{
  "brightness": "{{mode}}",
  "primary": "{{colors.primary.default.hex}}",
  "on_primary": "{{colors.on_primary.default.hex}}",
  "secondary": "{{colors.secondary.default.hex}}",
  "tertiary": "{{colors.tertiary.default.hex}}",
  "background": "{{colors.background.default.hex}}",
  "surface": "{{colors.surface.default.hex}}",
  "surface_container_low": "{{colors.surface_container_low.default.hex}}",
  "surface_container": "{{colors.surface_container.default.hex}}",
  "surface_container_high": "{{colors.surface_container_high.default.hex}}",
  "on_surface": "{{colors.on_surface.default.hex}}",
  "on_surface_variant": "{{colors.on_surface_variant.default.hex}}",
  "outline": "{{colors.outline.default.hex}}",
  "outline_variant": "{{colors.outline_variant.default.hex}}",
  "error": "{{colors.error.default.hex}}"
}
```

And register it in `~/.config/matugen/config.toml`:

```toml
[templates.kikite]
input_path = "~/.config/matugen/templates/kikite-colors.json"
output_path = "~/.config/kikite/colors.json"
```

---

## Dynamic Album-Art Ambience & Color Palettes

Configure global backdrop ambience in **Settings → Appearance → Background ambience**:

- **`Blur`** — Soft, full-bleed color wash derived from the album artwork behind detail and player views.
- **`Cover Blur`** — Actual recognizable album cover rendered full-bleed with a smooth Gaussian blur and contrast scrim.
- **`Gradient`** — Smooth multi-stop gradient derived from the active cover art's dominant and secondary colors.
- **`Solid`** — Clean solid surface tinted from the cover palette.
- **`None`** — Pure theme surface with no artwork tinting.

### Per-Preset & Full-Bleed Edge-to-Edge Backdrops

Inside the [Visual Layout Editor](./player-layouts-and-editor.md), each modular player preset can independently override:
- **Background Mode (`bgMode`):** `theme`, `cover_blur` (with adjustable `bgBlur` sigma `0–48`), `ambient_blur`, `ambient_gradient`, `cover_dominant`, `cover_secondary`, or `static_color` (with configurable `bgScrim` `0.0–0.9`).
- **Surface Mode (`surfaceMode`):** `theme`, `cover_tinted`, `transparent`, or `static_color`.
- **Accent & Foreground Modes:** Follow the app theme, dynamically track `cover_dominant` / `cover_secondary`, or lock to a custom hex color (`auto` contrast foreground ensures text stays readable over any artwork).
- **Full-Bleed (`bleed`):** Set `bleed: true` on artwork, visualizers, or backdrops and `headerStyle: hidden` to create edge-to-edge full-bleed Now Playing layouts.

---

## Desktop Window Chrome, Transparency & System Tray

### Custom vs. Native Titlebar

On **Linux, macOS, and Windows**, navigate to **Settings → Appearance → Custom window titlebar (frameless)**:

- **Enabled (Custom Frameless Titlebar):** Flush, Fitts'-law window controls integrated directly into Kikite's top chrome, with edge resizing on Windows (Win32 DWM), macOS, and Linux (Wayland & X11).
- **Disabled (Native Titlebar):** Uses your operating system or window manager's standard titlebar and window decorations.

> If Kikite prompts you after toggling this setting, restart the app to apply the new window chrome cleanly.

### Desktop Window Transparency

On Linux, macOS, and Windows, enable **Settings → Appearance → Transparent window** to make window surfaces translucent (compatible with any theme and OS compositor blur) and adjust **Window opacity** from **`20%` to `95%`**.

### System Tray & Always-On-Top Mini-Player

- **Minimize to system tray** (**Settings → Appearance**): Keeps Kikite running in the system tray when closing the window, with quick tray menu controls for playback and restoring the window.
- **Always-On-Top Mini-Player:** Toggle compact Mini-Player mode from the desktop window controls or tray to keep artwork and transport controls floating above other windows.

---

## Foldables & High-Resolution Displays

- **Foldable Support (`MediaQuery.displayFeaturesOf`):** Automatically adapts to **Book mode** (hinge-aligned split panes in Expanded Player and Server Admin) and **Tabletop / Flex mode** (artwork/lyrics on the upper half, controls on the lower half).
- **4K / HiDPI `AppScale`:** Automatically scales UI density smoothly from `1.0×` (`<= 1280px`) up to `1.55×` on 4K (`3840px+`) monitors.
- **Ultra-Narrow & Ultra-Wide:** Dedicated layout polish for cover screens (`< 340dp`) and ultra-wide displays (`>= 1920dp`).

---

## Synced Per-User Preferences (Onzoku)

When connected to an **Onzoku** server, your visual preferences (theme, accent color, ambience, and custom player layout presets) sync automatically across your devices, while hardware-specific settings (like local audio output device, cache sizes, and desktop window chrome) stay local to each device.
