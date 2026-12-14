#!/usr/bin/env sh
# Installs the Kikite .desktop launcher and registers kikite:// & onzoku://
# deep-link URI handlers for the current Linux user.
#
# Usage:
#   ./install-desktop.sh [path/to/kikite-or-Kikite.AppImage]

set -eu

SCRIPT_DIR="$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)"

if [ "${1:-}" != "" ]; then
  EXEC_PATH="$(readlink -f "$1")"
elif [ -x "$SCRIPT_DIR/kikite" ]; then
  EXEC_PATH="$SCRIPT_DIR/kikite"
elif command -v kikite >/dev/null 2>&1; then
  EXEC_PATH="$(command -v kikite)"
else
  echo "Usage: $0 <path-to-kikite-binary-or-AppImage>" >&2
  exit 1
fi

XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
APP_DIR="$XDG_DATA_HOME/applications"
SCALABLE_ICON_DIR="$XDG_DATA_HOME/icons/hicolor/scalable/apps"
ICON_DIR="$XDG_DATA_HOME/icons/hicolor/256x256/apps"

mkdir -p "$APP_DIR" "$SCALABLE_ICON_DIR" "$ICON_DIR"

for candidate in \
  "$SCRIPT_DIR/kikite.svg" \
  "$SCRIPT_DIR/../../assets/icons/kikite-github-icon.svg"
do
  if [ -f "$candidate" ]; then
    cp "$candidate" "$SCALABLE_ICON_DIR/kikite.svg"
    break
  fi
done

for candidate in \
  "$SCRIPT_DIR/kikite.png" \
  "$SCRIPT_DIR/../../assets/icons/kikite.png"
do
  if [ -f "$candidate" ]; then
    cp "$candidate" "$ICON_DIR/kikite.png"
    break
  fi
done

cat > "$APP_DIR/kikite.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Kikite
GenericName=Music Player
Comment=Unified OpenSubsonic & Onzoku music player
Exec="$EXEC_PATH" %u
Icon=kikite
Categories=AudioVideo;Audio;Player;
Keywords=music;audio;subsonic;opensubsonic;onzoku;player;
Terminal=false
StartupNotify=true
SingleMainWindow=true
StartupWMClass=com.pulsar.kikite
MimeType=x-scheme-handler/kikite;x-scheme-handler/kikitedev;x-scheme-handler/onzoku;x-scheme-handler/onzokudev;
EOF

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$APP_DIR" >/dev/null 2>&1 || true
fi

if command -v xdg-mime >/dev/null 2>&1; then
  xdg-mime default kikite.desktop \
    x-scheme-handler/kikite \
    x-scheme-handler/kikitedev \
    x-scheme-handler/onzoku \
    x-scheme-handler/onzokudev || true
fi

echo "Installed $APP_DIR/kikite.desktop -> $EXEC_PATH"
echo "Registered deep-link schemes: kikite://, kikitedev://, onzoku://, onzokudev://"
