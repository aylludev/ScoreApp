#!/usr/bin/env bash
# Host smoke test: launch the host build in window mode (offscreen crashes on macOS)
# and check it stays up without QML load failures or crashes.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${SMOKE_HOST_BIN:-$ROOT/build-host/src/app/mscore.app/Contents/MacOS/mscore}"
WAIT="${SMOKE_WAIT:-20}"
LOG="$(mktemp -t smoke-host)"

fail() { echo "SMOKE HOST FAIL: $*"; tail -20 "$LOG"; exit 1; }

[[ -x "$BIN" ]] || { echo "SMOKE HOST FAIL: binary not found: $BIN"; exit 1; }
"$BIN" >"$LOG" 2>&1 &
PID=$!
for ((i = 0; i < WAIT; i++)); do
  sleep 1
  kill -0 "$PID" 2>/dev/null || break
done
if kill -0 "$PID" 2>/dev/null; then
  kill "$PID"; wait "$PID" 2>/dev/null
else
  wait "$PID"; fail "process exited early (code $?)"
fi
if grep -q "Failed to load main qml" "$LOG"; then fail "main qml failed to load"; fi
if grep -q "Oops!" "$LOG"; then fail "crash handler reported a crash"; fi
echo "SMOKE HOST PASS"
