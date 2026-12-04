#!/usr/bin/env bash
# APK content check: native library, packaged share/ assets and minSdk.
set -uo pipefail
APK="${1:?usage: check-apk.sh <apk>}"
SDK="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}"
AAPT2="${AAPT2:-$(ls -d "$SDK"/build-tools/*/ | sort -V | tail -1)aapt2}"

fail() { echo "CHECK APK FAIL: $*"; exit 1; }

[[ -f "$APK" ]] || fail "file not found: $APK"
LIST=$(unzip -Z1 "$APK") || fail "not a zip: $APK"
grep -qx "lib/arm64-v8a/libmscore_arm64-v8a.so" <<<"$LIST" || fail "native library missing"
grep -q "^assets/share/templates/" <<<"$LIST" || fail "templates missing"
MIN=$("$AAPT2" dump badging "$APK" | sed -n "s/^minSdkVersion:'\([0-9]*\)'.*/\1/p")
[[ "$MIN" == "29" ]] || fail "minSdkVersion is '$MIN', expected 29"
BADGING=$("$AAPT2" dump badging "$APK")
COMPILE=$(sed -n "s/.*compileSdkVersion='\([0-9]*\)'.*/\1/p" <<<"$BADGING" | head -1)
TARGET=$(sed -n "s/^targetSdkVersion:'\([0-9]*\)'.*/\1/p" <<<"$BADGING")
[[ "$COMPILE" == "36" ]] || fail "compileSdkVersion is '$COMPILE', expected 36 (pinned in src/app/CMakeLists.txt)"
[[ "$TARGET" == "36" ]] || fail "targetSdkVersion is '$TARGET', expected 36"
echo "CHECK APK PASS ($APK)"
