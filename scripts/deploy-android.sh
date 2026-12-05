#!/usr/bin/env bash
# Builds, signs with the local debug key, installs and launches the APK on the connected device.
# For development only: releases are signed by scripts/package-release.sh.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env-android.sh
BUILD_DIR="${BUILD_DIR:-build-android}"
UNSIGNED=$(SCOREAPP_DEBUGGABLE=1 bash scripts/build-android.sh "$@" | tail -1)
BT="$ANDROID_SDK_ROOT/build-tools/35.0.0"
mkdir -p "$BUILD_DIR/apk"
"$BT/zipalign" -f -p 4 "$UNSIGNED" "$BUILD_DIR/apk/aligned.apk"
"$BT/apksigner" sign --ks "$HOME/.android/debug.keystore" --ks-pass pass:android \
  --out "$BUILD_DIR/apk/scoreapp-debug.apk" "$BUILD_DIR/apk/aligned.apk"
PKG=$("$BT/aapt2" dump packagename "$BUILD_DIR/apk/scoreapp-debug.apk")
adb install -r "$BUILD_DIR/apk/scoreapp-debug.apk"
adb logcat -c
adb shell am start -W -n "$(adb shell cmd package resolve-activity --brief "$PKG" | tail -1 | tr -d '\r')"
