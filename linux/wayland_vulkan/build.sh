#!/usr/bin/env bash
# Build Kikite's native Linux Wayland + Vulkan + Impeller bundle (zero GTK, zero OpenGL).
#
# Environment variables (all optional):
#   IVI_HOMESCREEN_SOURCE_DIR  Path to a clean toyota-connected/ivi-homescreen v3.2.1
#                              checkout (with submodules). If unset, cloned into
#                              build/linux-vulkan/src/ivi-homescreen.
#   FLUTTER_ENGINE_LIB         Path to libflutter_engine.so matching Flutter's AOT ABI.
#                              Defaults to /usr/lib/denial/flutter/lib/libflutter_engine.so
#                              or /usr/lib/libflutter_engine.so.
#   ICU_DATA_FILE              Path to icudtl.dat. Auto-detected from denial-flutter-engine
#                              or the Flutter SDK cache.
#   SYMLINK_FLUTTER_ENGINE     Set to 1 to symlink libflutter_engine.so and icudtl.dat
#                              instead of copying (ideal for Denial OS system packages).
#   SKIP_FLUTTER_ASSEMBLE      Set to 1 to reuse an existing Flutter AOT assemble output.
#   SKIP_MPV_SHIM              Set to 1 to skip building libkikite_mpv_shim.so.
#   BUILD_DIR                  Working build directory (default: <repo>/build/linux-vulkan).
#   BUNDLE_DIR                 Output bundle directory (default: $BUILD_DIR/bundle).
#   FLUTTER_ARCH               Target Flutter arch: x64 or arm64 (auto-detected via uname -m).

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

IVI_TAG="v3.2.1"
IVI_REPO_URL="https://github.com/toyota-connected/ivi-homescreen.git"

case "${FLUTTER_ARCH:-$(uname -m)}" in
  x86_64|x64)   FLUTTER_ARCH="x64" ;;
  aarch64|arm64) FLUTTER_ARCH="arm64" ;;
  *)
    echo "Unsupported architecture: ${FLUTTER_ARCH:-$(uname -m)}" >&2
    exit 1
    ;;
esac

BUILD_DIR="${BUILD_DIR:-$REPO_ROOT/build/linux-vulkan}"
BUNDLE_DIR="${BUNDLE_DIR:-$BUILD_DIR/bundle}"
PATCHED_IVI_DIR="$BUILD_DIR/ivi-homescreen-patched"
IVI_BUILD_DIR="$BUILD_DIR/ivi-build"
FLUTTER_OUT_DIR="$BUILD_DIR/flutter-aot"

# Locate Flutter SDK root
FLUTTER_BIN="${FLUTTER_BIN:-$(command -v flutter || true)}"
if [[ -z "$FLUTTER_BIN" ]]; then
  echo "ERROR: 'flutter' not found in PATH." >&2
  exit 1
fi
FLUTTER_ROOT="${FLUTTER_ROOT:-$(dirname "$(dirname "$(readlink -f "$FLUTTER_BIN")")")}"

# Locate libflutter_engine.so
if [[ -z "${FLUTTER_ENGINE_LIB:-}" ]]; then
  for candidate in \
    /usr/lib/denial/flutter/lib/libflutter_engine.so \
    /usr/lib/libflutter_engine.so \
    /usr/local/lib/libflutter_engine.so; do
    if [[ -f "$candidate" ]]; then
      FLUTTER_ENGINE_LIB="$candidate"
      break
    fi
  done
fi
if [[ -z "${FLUTTER_ENGINE_LIB:-}" || ! -f "$FLUTTER_ENGINE_LIB" ]]; then
  echo "ERROR: libflutter_engine.so not found." >&2
  echo "Install denial-flutter-engine or set FLUTTER_ENGINE_LIB=/path/to/libflutter_engine.so" >&2
  exit 1
fi

# Locate icudtl.dat
if [[ -z "${ICU_DATA_FILE:-}" ]]; then
  for candidate in \
    /usr/lib/denial/flutter/data/icudtl.dat \
    "$FLUTTER_ROOT/bin/cache/artifacts/engine/linux-${FLUTTER_ARCH}/icudtl.dat" \
    "$FLUTTER_ROOT/bin/cache/artifacts/engine/linux-${FLUTTER_ARCH}-release/icudtl.dat" \
    /usr/share/flutter/icudtl.dat; do
    if [[ -f "$candidate" ]]; then
      ICU_DATA_FILE="$candidate"
      break
    fi
  done
fi
if [[ -z "${ICU_DATA_FILE:-}" || ! -f "$ICU_DATA_FILE" ]]; then
  echo "ERROR: icudtl.dat not found. Set ICU_DATA_FILE=/path/to/icudtl.dat" >&2
  exit 1
fi

mkdir -p "$BUILD_DIR"

# 1. Prepare clean ivi-homescreen source tree and apply Kikite desktop patch + sources
echo "==> [1/5] Preparing patched ivi-homescreen ($IVI_TAG)..."
if [[ -n "${IVI_HOMESCREEN_SOURCE_DIR:-}" ]]; then
  IVI_CLEAN_SRC="$IVI_HOMESCREEN_SOURCE_DIR"
else
  IVI_CLEAN_SRC="$BUILD_DIR/src/ivi-homescreen"
  if [[ ! -d "$IVI_CLEAN_SRC/.git" ]]; then
    mkdir -p "$(dirname "$IVI_CLEAN_SRC")"
    git clone --branch "$IVI_TAG" --depth 1 --recurse-submodules --shallow-submodules \
      "$IVI_REPO_URL" "$IVI_CLEAN_SRC"
  fi
fi

rm -rf "$PATCHED_IVI_DIR"
cp -a "$IVI_CLEAN_SRC" "$PATCHED_IVI_DIR"
# Ensure clean base tree if caller passed a dirty checkout
if [[ -d "$PATCHED_IVI_DIR/.git" ]]; then
  git -C "$PATCHED_IVI_DIR" checkout -- .
  git -C "$PATCHED_IVI_DIR" clean -fd -e build
fi
rm -rf "$PATCHED_IVI_DIR/build"

# Apply Kikite desktop support patch
patch -d "$PATCHED_IVI_DIR" -p1 < "$SCRIPT_DIR/patches/0001-kikite-desktop-support.patch"

# Copy Kikite C++ sources and optional Wayland protocol definitions
cp "$SCRIPT_DIR/protocols/denial-insets-v1.xml" \
  "$PATCHED_IVI_DIR/shell/wayland/protocols/"
cp "$SCRIPT_DIR/src/wayland_data_device.h" "$SCRIPT_DIR/src/wayland_data_device.cc" \
  "$PATCHED_IVI_DIR/shell/wayland/"
cp "$SCRIPT_DIR/src/kikite_desktop_handler.h" "$SCRIPT_DIR/src/kikite_desktop_handler.cc" \
  "$PATCHED_IVI_DIR/shell/"

# 2. Configure & build zero-GTK Wayland+Vulkan runner
echo "==> [2/5] Building native Wayland+Vulkan runner..."
CMAKE_GEN_ARGS=()
if command -v ninja >/dev/null 2>&1; then
  CMAKE_GEN_ARGS=(-G Ninja)
fi

cmake -S "$PATCHED_IVI_DIR" -B "$IVI_BUILD_DIR" \
  "${CMAKE_GEN_ARGS[@]}" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_RPATH='$ORIGIN/lib' \
  -DCMAKE_BUILD_WITH_INSTALL_RPATH=ON \
  -DEXE_OUTPUT_NAME=kikite \
  -DBUILD_BACKEND_WAYLAND_VULKAN=ON \
  -DBUILD_BACKEND_WAYLAND_EGL=OFF \
  -DDISABLE_PLUGINS=ON

cmake --build "$IVI_BUILD_DIR" --target kikite --parallel

# 3. Build pure-C libkikite_mpv_shim.so (zero GTK)
SHIM_OUT="$BUILD_DIR/libkikite_mpv_shim.so"
if [[ "${SKIP_MPV_SHIM:-0}" != "1" ]]; then
  echo "==> [3/5] Building libkikite_mpv_shim.so..."
  MPV_LIBS="$(pkg-config --libs mpv 2>/dev/null || echo '-lmpv')"
  "${CC:-cc}" -shared -fPIC -O2 -Wall -Werror \
    "$REPO_ROOT/linux/mpv_shim.c" \
    -Wl,--no-as-needed $MPV_LIBS -ldl \
    -o "$SHIM_OUT"
else
  echo "==> [3/5] Skipping libkikite_mpv_shim.so (SKIP_MPV_SHIM=1)"
fi

# 4. Build Flutter AOT bundle without GTK via `flutter assemble`
if [[ "${SKIP_FLUTTER_ASSEMBLE:-0}" != "1" ]]; then
  echo "==> [4/5] Building Flutter AOT bundle (linux-${FLUTTER_ARCH}, release, zero GTK)..."
  ASSEMBLE_ARGS=(
    --no-version-check
    --output="$FLUTTER_OUT_DIR"
    -dTargetPlatform="linux-${FLUTTER_ARCH}"
    -dTrackWidgetCreation=false
    -dBuildMode=release
    -dTargetFile=lib/main.dart
    -dTreeShakeIcons=true
  )
  DART_DEFINES_LIST=()
  if [[ -n "${KIKITE_VERSION:-}" ]]; then
    DART_DEFINES_LIST+=("$(printf '%s' "KIKITE_VERSION=${KIKITE_VERSION}" | base64 | tr -d '\n')")
    ASSEMBLE_ARGS+=(-dBuildName="${KIKITE_VERSION}")
  fi
  if [[ -n "${KIKITE_MB_OAUTH_CLIENT_ID:-}" ]]; then
    DART_DEFINES_LIST+=("$(printf '%s' "KIKITE_MB_OAUTH_CLIENT_ID=${KIKITE_MB_OAUTH_CLIENT_ID}" | base64 | tr -d '\n')")
  fi
  if [[ -n "${KIKITE_MB_OAUTH_CLIENT_SECRET:-}" ]]; then
    DART_DEFINES_LIST+=("$(printf '%s' "KIKITE_MB_OAUTH_CLIENT_SECRET=${KIKITE_MB_OAUTH_CLIENT_SECRET}" | base64 | tr -d '\n')")
  fi
  if [[ ${#DART_DEFINES_LIST[@]} -gt 0 ]]; then
    DART_DEFINES_CSV="$(IFS=,; echo "${DART_DEFINES_LIST[*]}")"
    ASSEMBLE_ARGS+=("--DartDefines=${DART_DEFINES_CSV}")
  fi
  if [[ -n "${KIKITE_BUILD_NUMBER:-}" ]]; then
    ASSEMBLE_ARGS+=(-dBuildNumber="${KIKITE_BUILD_NUMBER}")
  fi
  (
    cd "$REPO_ROOT"
    "$FLUTTER_BIN" assemble "${ASSEMBLE_ARGS[@]}" \
      "release_bundle_linux-${FLUTTER_ARCH}_assets"
  )
else
  echo "==> [4/5] Reusing existing Flutter AOT output (SKIP_FLUTTER_ASSEMBLE=1)"
fi

# 5. Assemble relocatable bundle
echo "==> [5/5] Assembling bundle in $BUNDLE_DIR..."
rm -rf "$BUNDLE_DIR"
mkdir -p "$BUNDLE_DIR/data" "$BUNDLE_DIR/lib"

cp "$IVI_BUILD_DIR/shell/kikite" "$BUNDLE_DIR/kikite"
chmod 0755 "$BUNDLE_DIR/kikite"

# Copy libihs_shared.so* preserving symlinks
cp -a "$IVI_BUILD_DIR/shell/lib"/libihs_shared.so* "$BUNDLE_DIR/lib/"

# Flutter AOT + assets + native assets (e.g. libsqlite3.so)
cp "$FLUTTER_OUT_DIR/lib/libapp.so" "$BUNDLE_DIR/lib/libapp.so"
cp -a "$FLUTTER_OUT_DIR/flutter_assets" "$BUNDLE_DIR/data/flutter_assets"
if [[ -d "$FLUTTER_OUT_DIR/native_assets/linux" ]]; then
  cp -a "$FLUTTER_OUT_DIR/native_assets/linux/"*.so* "$BUNDLE_DIR/lib/" 2>/dev/null || true
fi

# mpv shim
if [[ -f "$SHIM_OUT" ]]; then
  cp "$SHIM_OUT" "$BUNDLE_DIR/lib/libkikite_mpv_shim.so"
fi

# Flutter engine & ICU data
if [[ "${SYMLINK_FLUTTER_ENGINE:-0}" == "1" ]]; then
  ln -sf "$FLUTTER_ENGINE_LIB" "$BUNDLE_DIR/lib/libflutter_engine.so"
  ln -sf "$ICU_DATA_FILE" "$BUNDLE_DIR/data/icudtl.dat"
else
  cp "$FLUTTER_ENGINE_LIB" "$BUNDLE_DIR/lib/libflutter_engine.so"
  cp "$ICU_DATA_FILE" "$BUNDLE_DIR/data/icudtl.dat"
fi

# Verify zero GTK / GLib / OpenGL / EGL / X11 runtime dependencies on the runner
echo "==> Verifying zero GTK / OpenGL / X11 linkage on $BUNDLE_DIR/kikite..."
LDD_OUT="$(ldd "$BUNDLE_DIR/kikite")"
echo "$LDD_OUT"
if echo "$LDD_OUT" | grep -Eqi 'libgtk|libgdk|libglib|libgio|libgobject|libGL\.|libEGL|libGLX|libX11|libcairo|libpango'; then
  echo "ERROR: Forbidden GTK/GL/X11 dependency linked into kikite runner!" >&2
  exit 1
fi

echo "==> Done! Launch with: $BUNDLE_DIR/kikite"
