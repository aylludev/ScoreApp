#!/usr/bin/env bash
# Verifies the Android cross-compilation toolchain. Exits non-zero naming each missing tool.
set -u
missing=()

version_ge() { [ "$(printf '%s\n%s\n' "$2" "$1" | sort -V | head -1)" = "$2" ]; }

if command -v cmake >/dev/null; then
  v=$(cmake --version | head -1 | awk '{print $3}')
  version_ge "$v" "3.24" || missing+=("cmake>=3.24 (found $v)")
else
  missing+=("cmake")
fi
command -v ninja >/dev/null || missing+=("ninja")

if [ -n "${JAVA_HOME:-}" ] && "$JAVA_HOME/bin/java" -version 2>&1 | grep -q 'version "17'; then :; else
  missing+=("JDK 17 (JAVA_HOME)")
fi
[ -f "${ANDROID_NDK_ROOT:-/nonexistent}/source.properties" ] || missing+=("Android NDK (ANDROID_NDK_ROOT)")
[ -x "${QT_ANDROID_PATH:-/nonexistent}/bin/qt-cmake" ] || missing+=("Qt for Android (QT_ANDROID_PATH)")
[ -x "${QT_HOST_PATH:-/nonexistent}/bin/qmake" ] || missing+=("Qt host (QT_HOST_PATH)")

if [ ${#missing[@]} -gt 0 ]; then
  printf 'missing: %s\n' "${missing[@]}"
  exit 1
fi
echo "all tools present"
