# Milestone 0 — Feasibility Spike Report

Upstream: MuseScore `v4.7.7` · Plan: `docs/superpowers/plans/2026-12-02-milestone-0-feasibility-spike.md`

## Environment

- Host: macOS (Apple Silicon), 16 GB RAM
- Qt 6.10.2 (macOS host + android_arm64_v8a), modules: qt5compat qtnetworkauth qtshadertools qtwebsockets — same version/modules as upstream CI
- Android NDK r27c (27.2.12479018) — the NDK Qt 6.10.2 was built with
- JDK 17, CMake, Ninja (Homebrew); Android platform 35, build-tools 35.0.0

## Host baseline (APP-ANDROID module set on macOS)

- Builds cleanly: 2562 steps in ~7 min (`real 409s`), no errors.
- **Launch: crashes with SIGSEGV about 1 s after start**, right after the extensions/plugins loader logs "file does not exist" for the `plugins/` dir. No backtrace yet: lldb cannot attach because macOS Developer Mode is disabled on this host. Open item (see Blockers #1).

## Configure

Result: **configure succeeds** after 4 small CMake fixes (all "Android is not a known OS"):

1. `buildscripts/cmake/GetPlatformInfo.cmake` detects the OS from the *host* (`CMAKE_HOST_SYSTEM_NAME`), so a cross-build from macOS looked like macOS. Added `elseif(ANDROID) set(OS_IS_ANDROID 1)`.
2. `src/appshell/qml/MuseScore/AppShell/CMakeLists.txt`: Android reuses `platform/linux/Main.qml`.
3. `src/app/CMakeLists.txt` (platform block): empty Android branch (`qt_add_executable` already yields an Android shared library).
4. `src/app/CMakeLists.txt` (install block): empty Android branch, since packaging is done by `androiddeployqt`.

Build configuration `APP-ANDROID` (in `SetupConfigure.cmake`) is based on upstream **APP** (the full desktop app shell), not APP-WEB. APP-WEB builds `src/web/appshell`, an embedded web viewer that cannot demonstrate editing parity.

Disabled: crashpad, update, cloud, MuseSampler, VST, audio plugins, network, learn, autobot, tours, multi-windows, JACK, PipeWire, MuseSounds, console app, unit tests. Spike-only: MIDI and MIDI remote (Linux backend is ALSA).

Note: the CMake variable is `MUSESCORE_BUILD_CONFIGURATION=app-android`. `BUILD_CONFIGURATION` is derived from it and cannot be set directly.

## Compile

Result: **compiles for arm64-v8a**. First pass: 2524/2551 steps, with only 2 distinct errors:

1. `fdk-aac/libSBRdec/src/lpp_tran.cpp` includes AOSP-only `log/log.h` under `__ANDROID__`. Guarded it with `FDK_AOSP_BUILD` (security event logging only).
2. Spike `NullAudioDriver` had a wrong include path. Fixed.

Pre-emptive C++ guards: `Q_OS_LINUX` is also defined on Android, so Linux branches were narrowed with `&& !defined(Q_OS_ANDROID)` in `uimodule.{h,cpp}` (Linux platform theme uses D-Bus), `accessibilitycontroller.cpp` (Qt private API hack), `audiodriverfactory.cpp` (ALSA), `audioconfiguration.cpp`, and `main.cpp` (gtk3 theme).

## Link

Links. `file libmscore_arm64-v8a.so` gives `ELF 64-bit LSB shared object, ARM aarch64`.

## Package

Qt's `androiddeployqt` ran as part of the default build target with no extra wiring. Output: `android-build-release-unsigned.apk`, **165 MB** (unsigned, with debug info, not stripped).

## Launch

_pending_

## Render

_pending_

## Edit

_pending_

## Playback

_pending_

## Measurements

_pending_

## Blockers

| # | Blocker | Fix / workaround | Effort for real fix |
|---|---|---|---|
| 1 | Host (macOS) build of the APP-ANDROID module set crashes on startup (SIGSEGV) | none yet; needs backtrace | unknown |

## Stubs

| Module / file | What was stubbed | Why | Impact |
|---|---|---|---|
| audio driver | `NullAudioDriver` (silent, accepts any spec) | no Android audio driver upstream | no sound until Oboe driver exists |
| MIDI, MIDI remote | modules OFF | Linux backend is ALSA | no MIDI keyboard input |

## Verdict

_pending_
