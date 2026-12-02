# Milestone 0 — Feasibility Spike Report

Upstream: MuseScore `v4.7.7` · Plan: `docs/superpowers/plans/2026-12-02-milestone-0-feasibility-spike.md`

## Environment

- Host: macOS (Apple Silicon), 16 GB RAM
- Qt 6.10.2 (macOS host + android_arm64_v8a), modules: qt5compat qtnetworkauth qtshadertools qtwebsockets — same version/modules as upstream CI
- Android NDK r27c (27.2.12479018) — the NDK Qt 6.10.2 was built with
- JDK 17, CMake, Ninja (Homebrew); Android platform 35, build-tools 35.0.0

## Host baseline (APP-WEB on macOS)

_pending_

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

_pending_

## Link

_pending_

## Package

_pending_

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

## Stubs

| Module / file | What was stubbed | Why | Impact |
|---|---|---|---|

## Verdict

_pending_
