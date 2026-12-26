#!/bin/bash
# Produces dist/Pokekute-<version>.zip and dist/Pokekute-<version>.dmg from a fresh app build.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP="dist/Pokekute.app"
"${ROOT}/scripts/build-app.sh"

VERSION="$(sed -n 's/.*static let version = "\([^"]*\)".*/\1/p' Sources/Pokekute/AppInfo.swift)"
if [ -z "$VERSION" ]; then
    echo "error: could not read version from Sources/Pokekute/AppInfo.swift" >&2
    exit 1
fi

ZIP="dist/Pokekute-${VERSION}.zip"
DMG="dist/Pokekute-${VERSION}.dmg"
rm -f "$ZIP" "$DMG"

# Stage outside the repository so file-provider sync attributes from Documents never travel
# into the distributed artifacts.
STAGE_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/pokekute-package.XXXXXX")"
trap 'rm -rf "$STAGE_ROOT"' EXIT
STAGE="${STAGE_ROOT}/dmg"
mkdir -p "$STAGE"

echo "==> Staging clean app copy"
ditto --norsrc --noextattr --noacl --noqtn "$APP" "${STAGE}/Pokekute.app"
codesign --verify --deep --strict "${STAGE}/Pokekute.app"
ln -s /Applications "${STAGE}/Applications"

echo "==> Creating ${ZIP}"
ditto -c -k --norsrc --noextattr --keepParent "${STAGE}/Pokekute.app" "$ZIP"

echo "==> Creating ${DMG}"
hdiutil create -volname "Pokekute ${VERSION}" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null

echo "Packaged:"
ls -lh "$ZIP" "$DMG" | awk '{ print "  " $9 " (" $5 ")" }'
