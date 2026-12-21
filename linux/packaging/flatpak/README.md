# Flatpak Packaging for Kikite

`com.pulsar.kikite.yml` is a Flatpak manifest targeting `org.freedesktop.Platform//24.08` (Wayland + Vulkan + PipeWire/PulseAudio, zero GTK/X11) with Flathub `external-data-checker` annotations.

## Building Locally

1. Install the Freedesktop 24.08 runtime & SDK:
   ```bash
   flatpak install flathub org.freedesktop.Platform//24.08 org.freedesktop.Sdk//24.08
   ```
2. Fill in the `sha256` checksums in `com.pulsar.kikite.yml` (from `SHA256SUMS.txt` on the target GitHub Release, plus `libplacebo` and `mpv` source archives).
3. Build and install:
   ```bash
   flatpak-builder --user --install --force-clean build-dir linux/packaging/flatpak/com.pulsar.kikite.yml
   flatpak run com.pulsar.kikite
   ```
