#!/usr/bin/env bash
# Device smoke test: launch the app on the connected device and check it stays up
# without QML load failures or crashes in the "mscore" log tag.
set -uo pipefail
PKG="${1:-org.scoreapp.spike}"
WAIT="${SMOKE_WAIT:-20}"
ADB="${ADB:-adb}"
command -v "$ADB" >/dev/null || ADB="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}/platform-tools/adb"

fail() { echo "SMOKE DEVICE FAIL: $*"; exit 1; }

ACTIVITY=$("$ADB" shell cmd package resolve-activity --brief "$PKG" | tail -1 | tr -d '\r')
[[ "$ACTIVITY" == */* ]] || fail "pid not found (package $PKG is not installed or has no launcher activity)"

"$ADB" shell am force-stop "$PKG"
"$ADB" logcat -c
"$ADB" shell am start -W -n "$ACTIVITY" >/dev/null || fail "am start failed"
sleep "$WAIT"

PID=$("$ADB" shell pidof "$PKG" | tr -d '\r')
LOG=$("$ADB" logcat -d -s mscore:V)
[[ -n "$PID" ]] || { echo "$LOG" | tail -20; fail "pid not found after ${WAIT}s (app died)"; }
if echo "$LOG" | grep -q "Failed to load main qml"; then fail "main qml failed to load"; fi
if echo "$LOG" | grep -q "Oops! Application crashed"; then fail "crash handler reported a crash"; fi
if [[ -n "${SMOKE_REQUIRE_LOG:-}" ]] && ! echo "$LOG" | grep -q "$SMOKE_REQUIRE_LOG"; then
  fail "no mscore log lines matching '$SMOKE_REQUIRE_LOG'"
fi
echo "SMOKE DEVICE PASS ($PKG pid $PID)"
