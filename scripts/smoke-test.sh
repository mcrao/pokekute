#!/bin/bash
# Launch smoke test: starts the built app, checks that the pet overlay window appears at a
# sensible size, then asks the app to quit and verifies that the process exits.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

APP="${1:-$ROOT/dist/Pokekute.app}"
if [ ! -d "$APP" ]; then
    echo "==> ${APP} not found; building it first"
    "${ROOT}/scripts/build-app.sh"
fi

TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/pokekute-smoke.XXXXXX")"
cleanup() {
    if [ -n "${PID:-}" ] && ps -p "$PID" >/dev/null 2>&1; then
        kill -TERM "$PID" 2>/dev/null || true
    fi
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

cat > "${TMP_DIR}/windows.swift" <<'SWIFT'
import CoreGraphics
import Foundation

guard CommandLine.arguments.count == 2, let pid = Int32(CommandLine.arguments[1]) else { exit(2) }
let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] ?? []
var found = false
for window in list where (window[kCGWindowOwnerPID as String] as? Int32) == pid {
    let layer = window[kCGWindowLayer as String] as? Int ?? -1
    let bounds = window[kCGWindowBounds as String] as? [String: Any] ?? [:]
    let width = bounds["Width"] as? Double ?? 0
    let height = bounds["Height"] as? Double ?? 0
    // Layer 25 is NSWindow.Level.statusBar, where the pet overlay lives.
    if layer == 25 && width >= 48 && height >= 48 {
        print("pet window: layer=\(layer) size=\(Int(width))x\(Int(height))")
        found = true
    }
}
exit(found ? 0 : 1)
SWIFT

echo "==> Launching ${APP}"
open -n "$APP"

PID=""
for _ in $(seq 1 30); do
    PID="$(pgrep -nx Pokekute || true)"
    if [ -n "$PID" ]; then
        break
    fi
    sleep 0.2
done
if [ -z "$PID" ]; then
    echo "error: Pokekute did not start" >&2
    exit 1
fi
echo "    pid=${PID}"

WINDOW_OK=0
for _ in $(seq 1 25); do
    if swift "${TMP_DIR}/windows.swift" "$PID" >"${TMP_DIR}/window.txt" 2>/dev/null; then
        WINDOW_OK=1
        break
    fi
    sleep 0.2
done
if [ "$WINDOW_OK" -ne 1 ]; then
    echo "error: no visible pet overlay window appeared for pid ${PID}" >&2
    exit 1
fi
echo "    $(cat "${TMP_DIR}/window.txt")"

echo "==> Requesting quit"
osascript -e 'tell application id "com.pokekute.app" to quit' >/dev/null 2>&1 || true
for _ in $(seq 1 25); do
    if ! ps -p "$PID" >/dev/null 2>&1; then
        echo "Smoke test passed: app launched, showed its overlay, and quit cleanly"
        PID=""
        exit 0
    fi
    sleep 0.2
done
echo "error: Pokekute did not quit within 5 seconds" >&2
exit 1
