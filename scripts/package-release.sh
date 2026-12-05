#!/usr/bin/env bash
# Builds the release APK and signs it with the release keystore from the environment.
# Never falls back to a debug key.
# Env (required): SCOREAPP_KEYSTORE, SCOREAPP_KEYSTORE_PASSWORD, SCOREAPP_KEY_ALIAS, SCOREAPP_KEY_PASSWORD
# Env (optional): SCOREAPP_VERSION (default: git describe), BUILD_DIR, BUILD_TYPE,
#   UNSIGNED_APK (sign this already-built APK instead of building)
# Output: dist/ScoreApp-<version>-arm64-v8a.apk and its .sha256
set -euo pipefail
cd "$(dirname "$0")/.."

missing=()
for v in SCOREAPP_KEYSTORE SCOREAPP_KEYSTORE_PASSWORD SCOREAPP_KEY_ALIAS SCOREAPP_KEY_PASSWORD; do
  [[ -n "${!v:-}" ]] || missing+=("$v")
done
if (( ${#missing[@]} )); then
  echo "missing signing env: ${missing[*]}" >&2
  exit 1
fi
[[ -f "$SCOREAPP_KEYSTORE" ]] || { echo "keystore not found: $SCOREAPP_KEYSTORE" >&2; exit 1; }
case "${BUILD_TYPE:-RelWithDebInfo}" in
  Release|RelWithDebInfo|MinSizeRel) ;;
  *) echo "release build type required, got BUILD_TYPE=$BUILD_TYPE" >&2; exit 1 ;;
esac

VERSION="${SCOREAPP_VERSION:-$(git describe --tags --always --dirty)}"
# Signing a prebuilt APK on CI needs only Java and build-tools, not the Qt toolchain env.
if [[ -z "${UNSIGNED_APK:-}" || "$(uname)" == "Darwin" ]]; then
  source scripts/env-android.sh
fi
if [[ -z "${UNSIGNED_APK:-}" ]]; then
  UNSIGNED_APK=$(SCOREAPP_DEBUGGABLE=0 bash scripts/build-android.sh | tail -1)
fi
UNSIGNED="$UNSIGNED_APK"
[[ -s "$UNSIGNED" ]] || { echo "unsigned APK not found: $UNSIGNED" >&2; exit 1; }
BT="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}/build-tools/36.0.0"
if "$BT/aapt2" dump badging "$UNSIGNED" | grep -q "^application-debuggable"; then
  echo "refusing to sign a debuggable APK: $UNSIGNED" >&2
  exit 1
fi
OUT="dist/ScoreApp-${VERSION}-arm64-v8a.apk"
mkdir -p dist
"$BT/zipalign" -f -p 4 "$UNSIGNED" "dist/.aligned.apk"
"$BT/apksigner" sign --ks "$SCOREAPP_KEYSTORE" \
  --ks-pass env:SCOREAPP_KEYSTORE_PASSWORD \
  --ks-key-alias "$SCOREAPP_KEY_ALIAS" \
  --key-pass env:SCOREAPP_KEY_PASSWORD \
  --out "$OUT" "dist/.aligned.apk"
rm -f dist/.aligned.apk
"$BT/apksigner" verify "$OUT"
(cd dist && shasum -a 256 "$(basename "$OUT")" > "$(basename "$OUT").sha256")
echo "$OUT"
