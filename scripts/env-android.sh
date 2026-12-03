#!/usr/bin/env bash
# Source this file: `source scripts/env-android.sh`. Paths can be overridden by pre-set env vars.
# On macOS, unset paths default to the local developer layout; elsewhere (CI) they must be set.
export QT_VERSION="${QT_VERSION:-6.10.2}"
if [ "$(uname)" = "Darwin" ]; then
  export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-$HOME/Library/Android/sdk}"
  export ANDROID_NDK_ROOT="${ANDROID_NDK_ROOT:-$ANDROID_SDK_ROOT/ndk/27.2.12479018}"
  export QT_HOST_PATH="${QT_HOST_PATH:-$HOME/Qt/$QT_VERSION/macos}"
  export QT_ANDROID_PATH="${QT_ANDROID_PATH:-$HOME/Qt/$QT_VERSION/android_arm64_v8a}"
  export JAVA_HOME="${JAVA_HOME:-/opt/homebrew/opt/openjdk@17}"
else
  for v in ANDROID_SDK_ROOT ANDROID_NDK_ROOT QT_HOST_PATH QT_ANDROID_PATH JAVA_HOME; do
    if [ -z "${!v:-}" ]; then
      echo "env-android.sh: $v must be set on $(uname)" >&2
      return 1 2>/dev/null || exit 1
    fi
  done
fi
export PATH="$ANDROID_SDK_ROOT/platform-tools:$JAVA_HOME/bin:$PATH"
