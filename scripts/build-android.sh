#!/usr/bin/env bash
# Cross-compiles upstream MuseScore with the APP-ANDROID configuration for arm64-v8a.
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/env-android.sh
BUILD_DIR="${BUILD_DIR:-build-android}"
"$QT_ANDROID_PATH/bin/qt-cmake" -S upstream -B "$BUILD_DIR" -G Ninja \
  -DCMAKE_BUILD_TYPE=RelWithDebInfo \
  -DMUSESCORE_BUILD_CONFIGURATION=app-android \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_PLATFORM=android-29 \
  -DANDROID_SDK_ROOT="$ANDROID_SDK_ROOT" \
  -DANDROID_NDK_ROOT="$ANDROID_NDK_ROOT" \
  -DQT_HOST_PATH="$QT_HOST_PATH" \
  "$@"
cmake --build "$BUILD_DIR"
