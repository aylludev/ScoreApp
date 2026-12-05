#!/usr/bin/env bash
# Cross-compiles upstream MuseScore with the APP-ANDROID configuration for arm64-v8a
# and builds the unsigned APK with share/ packaged as assets.
# Env: BUILD_DIR (default build-android), BUILD_TYPE (default RelWithDebInfo),
#   SCOREAPP_DEBUGGABLE (1 = mark the APK debuggable; development only).
# Extra arguments are passed to CMake configure (e.g. -DSCOREAPP_APP_ID=...).
# Build output goes to stderr; stdout is only the unsigned APK path.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env-android.sh
BUILD_DIR="${BUILD_DIR:-build-android}"
BUILD_TYPE="${BUILD_TYPE:-RelWithDebInfo}"

"$QT_ANDROID_PATH/bin/qt-cmake" -S upstream -B "$BUILD_DIR" -G Ninja \
  -DCMAKE_BUILD_TYPE="$BUILD_TYPE" \
  -DMUSESCORE_BUILD_CONFIGURATION=app-android \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-29 \
  -DANDROID_SDK_ROOT="$ANDROID_SDK_ROOT" \
  -DANDROID_NDK_ROOT="$ANDROID_NDK_ROOT" \
  -DQT_HOST_PATH="$QT_HOST_PATH" \
  "$@" >&2
cmake --build "$BUILD_DIR" >&2

# Package share/ (templates, fonts, soundfont, workspaces...) as APK assets
cmake --install "$BUILD_DIR" --prefix "$BUILD_DIR/stage" >/dev/null
rm -rf "$BUILD_DIR/android-package/assets/share"
mkdir -p "$BUILD_DIR/android-package/assets"
cp -R "$BUILD_DIR"/stage/share/mscore-* "$BUILD_DIR/android-package/assets/share"
rm -rf "$BUILD_DIR/android-package/assets/share/autobotscripts"
# Checked-in Android sources (manifest, activity) on top of what Qt generates.
rm -rf "$BUILD_DIR/android-package/src" "$BUILD_DIR/android-package/AndroidManifest.xml"
cp -R android/. "$BUILD_DIR/android-package/"
# Development builds only (deploy-android.sh): debuggable, so `adb shell run-as` works.
# The Gradle variant is always release; package-release.sh refuses a debuggable APK.
if [[ "${SCOREAPP_DEBUGGABLE:-0}" == "1" ]]; then
  perl -pi -e 's/<application\b/<application android:debuggable="true"/' \
    "$BUILD_DIR/android-package/AndroidManifest.xml"
fi

# androiddeployqt only re-copies android-package/ when its output is missing:
# its depfile does not list the assets copied after configure.
# Remove the previous output too, so a stale APK can never be reported as this build's.
UNSIGNED="$PWD/$BUILD_DIR/src/app/android-build/build/outputs/apk/release/android-build-release-unsigned.apk"
rm -f "$BUILD_DIR/src/app/android-build/MuseScoreStudio.apk" "$UNSIGNED"
cmake --build "$BUILD_DIR" --target apk >&2
[[ -s "$UNSIGNED" ]] || { echo "build-android.sh: release APK not produced: $UNSIGNED" >&2; exit 1; }
echo "$UNSIGNED"
