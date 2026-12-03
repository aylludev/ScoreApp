#!/usr/bin/env bash
# Builds, signs (debug key), installs and launches the spike APK on the connected device.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env-android.sh
BUILD_DIR="${BUILD_DIR:-build-android}"
cmake --build "$BUILD_DIR"
# Package share/ (templates, fonts, soundfont, workspaces...) as APK assets, then rebuild the APK
cmake --install "$BUILD_DIR" --prefix "$BUILD_DIR/stage" >/dev/null
rm -rf "$BUILD_DIR/android-package/assets/share"
mkdir -p "$BUILD_DIR/android-package/assets"
cp -R "$BUILD_DIR"/stage/share/mscore-* "$BUILD_DIR/android-package/assets/share"
rm -rf "$BUILD_DIR/android-package/assets/share/autobotscripts"
# androiddeployqt only re-copies android-package/ when its output is missing:
# its depfile does not list the assets copied after configure.
rm -f "$BUILD_DIR/src/app/android-build/MuseScoreStudio.apk"
cmake --build "$BUILD_DIR" --target apk
BT="$ANDROID_SDK_ROOT/build-tools/35.0.0"
IN=$(ls -t "$BUILD_DIR"/src/app/android-build/build/outputs/apk/release/*-unsigned.apk | head -1)
mkdir -p "$BUILD_DIR/apk"
"$BT/zipalign" -f -p 4 "$IN" "$BUILD_DIR/apk/aligned.apk"
"$BT/apksigner" sign --ks "$HOME/.android/debug.keystore" --ks-pass pass:android \
  --out "$BUILD_DIR/apk/scoreapp-spike.apk" "$BUILD_DIR/apk/aligned.apk"
PKG=$("$BT/aapt2" dump packagename "$BUILD_DIR/apk/scoreapp-spike.apk")
adb install -r "$BUILD_DIR/apk/scoreapp-spike.apk"
adb logcat -c
adb shell am start -W -n "$PKG/org.qtproject.qt.android.bindings.QtActivity"
