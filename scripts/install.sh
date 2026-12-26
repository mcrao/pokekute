#!/bin/bash
# Installs dist/Pokekute.app to /Applications, falling back to ~/Applications when that folder
# is not writable. Builds the app first if needed.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP="dist/Pokekute.app"
if [ ! -d "$APP" ]; then
    "${ROOT}/scripts/build-app.sh"
fi

if [ -w "/Applications" ]; then
    DEST_DIR="/Applications"
else
    DEST_DIR="${HOME}/Applications"
    mkdir -p "$DEST_DIR"
fi
DEST="${DEST_DIR}/Pokekute.app"

if pgrep -x Pokekute >/dev/null 2>&1; then
    echo "==> Quitting running Pokekute"
    pkill -x Pokekute 2>/dev/null || true
    sleep 1
fi

echo "==> Installing to ${DEST}"
rm -rf "$DEST"
ditto --norsrc --noextattr --noacl --noqtn "$APP" "$DEST"
codesign --verify --deep --strict "$DEST"

echo "Installed ${DEST}"
if [ "$DEST_DIR" = "/Applications" ]; then
    echo "Launch it with: open -a Pokekute"
else
    echo "Launch it with: open \"${DEST}\""
fi
echo "Look for the Pikachu face in your menu bar."
