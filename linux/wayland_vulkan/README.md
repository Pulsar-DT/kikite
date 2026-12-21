# Kikite Native Wayland + Vulkan + Impeller Runner

This directory builds a standalone Linux runner for Kikite based on
[`toyota-connected/ivi-homescreen`](https://github.com/toyota-connected/ivi-homescreen) (`v3.2.1`),
completely removing **GTK**, **GLib**, **OpenGL**, **EGL**, and **X11**.

## Architecture

- **Rendering:** Native Wayland surface + Vulkan + Flutter Impeller (`--backend wayland-vulkan --engine-arg=--enable-impeller`), with zero-copy `linux-dmabuf-v1`, `linux-drm-syncobj-v1` explicit sync, `wp_presentation` vsync, `wp_fractional_scale_v1`, and `zwp_text_input_v3` IME.
- **Window management (`src/kikite_desktop_handler.*`):** Implements the `kikite/window` MethodChannel (`startDrag`, `minimize`, `maximize`, `unmaximize`, `toggleMaximize`, `isMaximized`, `setFullscreen`, `isFullscreen`, `setTitle`, `setFrameless`, `isFrameless`, `setCloseToTray`, `hide`, `show`, `close`) plus `xdg-decoration-unstable-v1` live CSD/SSD toggling and 8 px frameless edge resize hit-testing.
- **Clipboard & Drag-and-Drop (`src/wayland_data_device.*`):** Native `wl_data_device_manager` implementation backing Flutter's `flutter/platform` clipboard calls and the `desktop_drop` MethodChannel (`text/uri-list`).
- **Single-instance & Deep Links:** `$XDG_RUNTIME_DIR/kikite.instance.sock` forwards CLI arguments (`kikite://`, `onzoku://`, audio file paths) to an existing instance via the `kikite/deeplink` MethodChannel.
- **File Picker & URL Launcher:** Handled in pure Dart via XDG Desktop Portals (`org.freedesktop.portal.FileChooser` / `org.freedesktop.portal.OpenURI` + `xdg-open`) in `lib/core/desktop/linux_portal_plugins.dart` whenever `KIKITE_RUNNER=wayland-vulkan` is set.

## Building

```bash
chmod +x linux/wayland_vulkan/build.sh
./linux/wayland_vulkan/build.sh
```

To reuse an already-cloned `ivi-homescreen` v3.2.1 checkout (offline / reproducible builds):

```bash
IVI_HOMESCREEN_SOURCE_DIR=/path/to/ivi-homescreen ./linux/wayland_vulkan/build.sh
```

Output bundle: `build/linux-vulkan/bundle/kikite`.
