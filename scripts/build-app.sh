#!/bin/bash
# Builds dist/Pokekute.app: release binary, generated .icns, Info.plist, ad-hoc signature.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP_NAME="Pokekute"
BUNDLE_ID="com.pokekute.app"
MIN_MACOS="14.0"
APP="dist/${APP_NAME}.app"
BUILD_DIR="build"

VERSION="$(sed -n 's/.*static let version = "\([^"]*\)".*/\1/p' Sources/Pokekute/AppInfo.swift)"
if [ -z "$VERSION" ]; then
    echo "error: could not read version from Sources/Pokekute/AppInfo.swift" >&2
    exit 1
fi
BUNDLE_ID_SOURCE="$(sed -n 's/.*static let bundleIdentifier = "\([^"]*\)".*/\1/p' Sources/Pokekute/AppInfo.swift)"
if [ -n "$BUNDLE_ID_SOURCE" ]; then
    BUNDLE_ID="$BUNDLE_ID_SOURCE"
fi
BUILD_NUMBER="${BUILD_NUMBER:-1}"

echo "==> Building ${APP_NAME} ${VERSION} (release)"
swift build -c release --product "${APP_NAME}"
BIN_DIR="$(swift build -c release --show-bin-path)"
BIN="${BIN_DIR}/${APP_NAME}"
if [ ! -x "$BIN" ]; then
    echo "error: built binary not found at ${BIN}" >&2
    exit 1
fi

echo "==> Assembling ${APP}"
rm -rf "$APP"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "$BIN" "${APP}/Contents/MacOS/${APP_NAME}"
RESOURCE_BUNDLE="${BIN_DIR}/${APP_NAME}_${APP_NAME}.bundle"
if [ ! -d "$RESOURCE_BUNDLE" ]; then
    echo "error: SwiftPM resource bundle not found at ${RESOURCE_BUNDLE}" >&2
    exit 1
fi
for sound in pikachu pika; do
    if [ ! -f "${RESOURCE_BUNDLE}/${sound}.wav" ]; then
        echo "error: bundled sound ${sound}.wav not found in ${RESOURCE_BUNDLE}" >&2
        exit 1
    fi
    cp "${RESOURCE_BUNDLE}/${sound}.wav" "${APP}/Contents/Resources/${sound}.wav"
done

echo "==> Generating app icon"
ICONSET="${BUILD_DIR}/AppIcon.iconset"
rm -rf "$ICONSET"
"$BIN" --export-iconset "$ICONSET" >/dev/null
iconutil -c icns "$ICONSET" -o "${APP}/Contents/Resources/AppIcon.icns"

echo "==> Writing Info.plist"
cat > "${APP}/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.entertainment</string>
    <key>LSMinimumSystemVersion</key>
    <string>${MIN_MACOS}</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSHumanReadableCopyright</key>
    <string>MIT licensed. Unofficial fan project; Pokémon and Pikachu are trademarks of Nintendo, Creatures and GAME FREAK.</string>
</dict>
</plist>
PLIST
plutil -lint "${APP}/Contents/Info.plist" >/dev/null

echo "==> Signing (ad-hoc)"
# File-provider sync (for example Desktop & Documents) can reattach FinderInfo/fileprovider
# extended attributes to a freshly created bundle; codesign rejects those, so strip and retry.
signed=0
for attempt in 1 2 3; do
    xattr -cr "$APP" 2>/dev/null || true
    find "$APP" -name '.DS_Store' -delete 2>/dev/null || true
    if codesign --force --deep --sign - "$APP"; then
        signed=1
        break
    fi
    echo "    signing attempt ${attempt} hit stray extended attributes; retrying" >&2
    sleep 1
done
if [ "$signed" -ne 1 ]; then
    echo "error: ad-hoc signing failed" >&2
    exit 1
fi
codesign --verify --deep --strict "$APP"

echo "Built ${APP} (${VERSION}, ${BUNDLE_ID})"
