#!/usr/bin/env bash
# Source this file: `source scripts/env-android.sh`. Paths can be overridden by pre-set env vars.
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}"
export ANDROID_NDK_ROOT="${ANDROID_NDK_ROOT:-$ANDROID_SDK_ROOT/ndk/27.2.12479018}"
export QT_VERSION="${QT_VERSION:-6.10.2}"
export QT_HOST_PATH="${QT_HOST_PATH:-$HOME/Qt/$QT_VERSION/macos}"
export QT_ANDROID_PATH="${QT_ANDROID_PATH:-$HOME/Qt/$QT_VERSION/android_arm64_v8a}"
export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
export PATH="$ANDROID_SDK_ROOT/platform-tools:$JAVA_HOME/bin:$PATH"
