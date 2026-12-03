#!/usr/bin/env bash
# Builds the release APK and signs it with the release keystore from the environment.
# Never falls back to a debug key.
# Env (required): SCOREAPP_KEYSTORE, SCOREAPP_KEYSTORE_PASSWORD, SCOREAPP_KEY_ALIAS, SCOREAPP_KEY_PASSWORD
# Env (optional): SCOREAPP_VERSION (default: git describe), BUILD_DIR, BUILD_TYPE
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

source scripts/env-android.sh
VERSION="${SCOREAPP_VERSION:-$(git describe --tags --always --dirty)}"
UNSIGNED=$(bash scripts/build-android.sh | tail -1)
BT=$(ls -d "$ANDROID_SDK_ROOT"/build-tools/*/ | sort -V | tail -1)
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
