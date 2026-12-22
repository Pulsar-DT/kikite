# Kikite Packaging for Denial OS (Arch Linux)

Builds a standalone `kikite` pacman package for `x86_64` and `aarch64` using
Kikite's native **Wayland + Vulkan + Impeller** runner (`linux/wayland_vulkan/`):

- **Zero GTK, zero GLib, zero OpenGL, zero X11** runtime dependencies.
- **Reuses `denial-flutter-engine`** (`/usr/lib/denial/flutter/lib/libflutter_engine.so`
  and `/usr/lib/denial/flutter/data/icudtl.dat`) and pins
  `denial-flutter-dart=3.14.3` (requires Denial `0.7.7` or later) so Dart AOT
  snapshots (`libapp.so`) stay locked to the Dart VM version without blocking
  Denial engine updates.
- **Denial Packages Store ready:** installs `/usr/share/swcatalog/xml/kikite.xml`,
  cached `128x128` / `64x64` / `48x48` icons under `/usr/share/swcatalog/icons/kikite/`,
  `/usr/share/metainfo/com.pulsar.kikite.metainfo.xml`, `<category>Music</category>`,
  and dark branding color `#2DD4BF` so Kikite renders with full metadata, icon,
  description, and brand tint in Denial's `Packages` store.

## Building locally with `makepkg`

Ensure a Flutter SDK with Dart matching `denial-flutter-dart` (`3.14.3`)
is on your `PATH`, then run from this directory:

```bash
cd linux/packaging/denial
makepkg -si
```

### Offline / cached `ivi-homescreen` builds

```bash
IVI_HOMESCREEN_SOURCE_DIR=/path/to/ivi-homescreen makepkg -s
```

### Including Kikite in a Denial pacman repository

1. Build the package on `x86_64` and/or `aarch64` with `makepkg`.
2. Add the resulting `kikite-*.pkg.tar.zst` to the Denial pacman repository
   (`repo-add`).
3. Include `kikite-swcatalog.xml` (or merge its `<component>` entry + cached
   icons) into the repository's AppStream catalog archive so `Packages` discovers
   Kikite even before it is installed, and optionally add `"kikite"` to the
   store's suggested/featured list.
