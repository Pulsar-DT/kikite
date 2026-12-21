# Arch Linux Packaging for Kikite

Kikite supports Arch Linux, CachyOS, EndeavourOS, Manjaro, and other pacman-based distros on both `x86_64` and `aarch64` with zero GTK/OpenGL/X11 dependencies (native Wayland + Vulkan + Impeller).

## Option 1: Direct `.pkg.tar.zst` install (fastest)

Every GitHub Release includes prebuilt pacman packages:

```bash
# x86_64
curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-x64.pkg.tar.zst
sudo pacman -U kikite-linux-x64.pkg.tar.zst

# aarch64
curl -fSLO https://github.com/Pulsar-DT/kikite/releases/latest/download/kikite-linux-arm64.pkg.tar.zst
sudo pacman -U kikite-linux-arm64.pkg.tar.zst
```

## Option 2: Build locally with `makepkg`

```bash
cd linux/packaging/arch
KIKITE_PKGVER=0.0.90 makepkg -si
```

For Denial OS (which reuses Denial's system `denial-flutter-engine` and installs Packages store `swcatalog` metadata), use `linux/packaging/denial/PKGBUILD` instead.
