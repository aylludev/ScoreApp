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

Device: **Huawei MatePad 11 (DBY-W09)**, HarmonyOS reporting Android 12, arm64-v8a, 1600×2560. A physical device, not an emulator.

1. **First launch:** the process died about 1.3 s after start, with no tombstone. MuseScore's own `crashCallback` swallowed SIGSEGV and its log goes to stdout (discarded on Android). Two spike diagnostics were added: the crash handler is off on Android (opt-out on host via `SCOREAPP_NATIVE_CRASH`, plus a backtrace dump on macOS), and stdout/stderr are forwarded to logcat with tag `mscore`.
2. **Root cause (same on host and device):** `ConvertFileToScoreService::init()` dereferences a null `IMuseScoreComService` when `MUSE_MODULE_CLOUD=OFF`, because the cloud stub registers only `IAuthorizationService`. Fixed with a null guard in `init()`. Other call sites (upload, review, delete, fetchQueue) are still unguarded; they are only reached through the online "convert" features.
3. **Main QML failed to load** (host and device): the stub `CloudScoresView.qml` lacked the signals `revealInFileBrowserRequested`, `viewOnlineRequested` and `deleteScoreRequested`, and the function `refresh()`, all of which `ScoresPage.qml` binds. Added them to the stub.
4. **Missing resources:** the Linux branch resolved app data to `/usr/local/share/mscore-4.7`. On Android, `appDataPath` is now `assets:/share/`. `share/` (from `cmake --install`, minus `autobotscripts`) is packaged as APK assets via `QT_ANDROID_PACKAGE_SOURCE_DIR`. During the spike this step was silently skipped (see the Playback correction); fixed in milestone 1, where the APK grows from 173 to 227 MB.

Result: the app launches to the full desktop UI (menus, tabs, palettes, note input toolbar, first-run wizard). Touch taps work (`adb input tap` and the user's finger).

## Render

**PASS.** File → New score → Flute → Done renders a real score: treble clef, 4/4, whole rests, barlines, measure numbers (11, 21, 31), final barline. Glyphs are real Leland/SMuFL glyphs, not boxes. Screenshot: `docs/spike/m0-render.png`.

Not yet working: opening a file passed at launch (`am start -e applicationArguments <path>`). Qt's extra name is correct (verified in `Qt6Android.jar`), but MuseScore does not open it. Opening via the Storage Access Framework (SAF) is not implemented yet.

UI issues seen (touch adaptation backlog):
- The New Score dialog is clipped on the right in portrait.
- Home page bottom buttons overlap ("New" over "Score manager (online)").
- Muse Group promos (MuseSounds Pro, MuseHub) appear on first run. These must be removed for our product (trademark and proprietary services).

## Edit

| Action | Result | Notes |
|---|---|---|
| Select a measure (tap) | **PASS** | Rest highlighted; status bar shows "Rest; Measure 1; Beat 1; Staff 1 (Flute)" |
| Enter notes | **PASS** | Pencil and quarter note tapped on the touch toolbar, then hardware key events C, E, G. Notes engraved and the score re-laid out |
| Undo | **PASS** via Edit → Undo "Enter note" | `input keycombination` Ctrl+Z had no effect (the command is not available on this Android 12 build), so keyboard shortcuts with modifiers are untested |
| Redo | **PASS** via Edit → Redo | |
| Save | **FAIL (expected)** | File → Save → "Save to computer" opens the **native Android SAF picker**. Choosing Downloads creates a **0-byte** file and logs `ProjectActionsController::saveProject [3]`: MuseScore writes to the returned `content://` URI as a filesystem path. No error is shown to the user, and the score stays unsaved (`*Untitled score`). The test file was deleted. |
| Open file passed at launch | **FAIL** | See Render |

## Playback

- `MUSE_MODULE_AUDIO` builds and the audio engine starts (`AudioEngine::init` 44.1 kHz / 1024 / stereo) on the spike `NullAudioDriver`. **No sound**, as expected.
- Confirmed: `src/framework/audio/driver/platform/` has drivers for win, lin, osx, web and jack only; no Android driver exists upstream.
- **Correction (milestone 1):** the spike's tablet runs used an APK **without** `share/` assets. Ninja skipped `androiddeployqt` because its depfile does not list assets copied after configure, so the 401 error below came from a missing file. With assets really packaged, the soundfont is found and then fails in FluidSynth: `SoundFontRepository::doAddSoundFont | Failed parse SoundFont presets for assets:/share/sound/MS Basic.sf3`. The conclusion stands: FluidSynth uses native file APIs, which cannot read `assets:/`. Fix: copy `sound/` to the app files dir on first run.
- Reference for the real driver: the bundled FluidSynth (`thirdparty/fluidsynth-2.3.3/src/drivers/fluid_oboe.cpp`) has an Oboe driver, and `IAudioDriver` is a small interface (12 methods; see `NullAudioDriver`).
- Estimate for an Oboe/AAudio `IAudioDriver` + soundfont extraction: **5–8 days**.

## Measurements

| Metric | Value |
|---|---|
| APK size (debug-signed, unstripped) | 227 MB with `share/` assets, 173 MB without. The packaged native libraries are already stripped by the Android Gradle plugin (`libmscore` is 99 MB stripped, 968 MB with debug info), so stripping will not shrink it further. |
| Activity start (`am start -W` TotalTime) | 0.3–0.8 s |
| Process start → main UI context | ~1.3 s |
| Process start → UI ready (graphics check done) | **~2.6 s** (warm install, second run) |
| Memory with one small score open (`dumpsys meminfo` TOTAL PSS) | **~477 MB** (RSS 545 MB); home screen only, with assets: ~331 MB |
| Build time (clean, Apple Silicon Mac) | ~7 min (host build, measured). Android build not timed |

## Blockers

| # | Blocker | Fix / workaround | Effort for real fix |
|---|---|---|---|
| 1 | APP-ANDROID module set crashed on startup (host + device) | **fixed**: null guard in ConvertFileToScoreService + cloud QML stub signals | upstream-quality fix: make cloud stub register IMuseScoreComService stub — ~1 day |
| 2 | Opening a score passed at launch does nothing | not fixed in spike | SAF + intent handling is milestone 2 work — ~3–5 days |

## Stubs

| Module / file | What was stubbed | Why | Impact |
|---|---|---|---|
| audio driver | `NullAudioDriver` (silent, accepts any spec) | no Android audio driver upstream | no sound until Oboe driver exists |
| MIDI, MIDI remote | modules OFF | Linux backend is ALSA | no MIDI keyboard input |
| main.cpp crash handler | disabled on Android | need native tombstones | spike diagnostic only |
| ConvertFileToScoreService | null guard only in init() | cloud OFF | online convert would still crash |

## Verdict

### GO WITH RISKS

MuseScore 4.7.7 cross-compiles for Android arm64 with small, contained changes: **15 files, ~200 added lines** (`spike/patches/` on branch `spike/m0`). On a real tablet it launches into the **full desktop UI**, renders a score with correct engraving, and **edits it** (select, note input, undo, redo). Everything that failed failed for an identified reason with a known fix. Nothing points to a fundamental incompatibility.

### Risks, each sized

| Risk | Why it matters | Estimate |
|---|---|---|
| Storage Access Framework open/save (content:// URIs) | Can't save or open user files today | 3–5 days |
| Audio: Oboe driver + soundfont out of assets | No sound today | 5–8 days |
| Touch UI adaptation (drawers, hit targets, long-press, portrait layouts, clipped dialogs) | Desktop UI is usable but cramped; some dialogs clip in portrait | largest item: 3–6 weeks |
| Remove Muse Group branding, promos, cloud/MuseHub UI | Trademark + proprietary services (spec anti-goal) | 1 week |
| Memory (~477 MB PSS for a tiny score) | Mid-range tablets may kill the app in the background | measure on large scores; 1 week to investigate |
| Module-set bugs when cloud is OFF (unguarded `museScoreComService()` call sites) | Online "convert" features would crash | 1 day (proper cloud stub service) |
| Lifecycle (autosave on pause, process death) | Not tested | 2–3 days |

### Input for the milestone 1–6 plan

- **Patches to carry** (`spike/patches/`): platform detection (`OS_IS_ANDROID`), APP-ANDROID config, Linux-branch guards (`Q_OS_LINUX && !Q_OS_ANDROID`), fdk-aac AOSP log guard, cloud-off fixes (service null guard + stub QML signals), appDataPath → assets, Android packaging properties. The spike-only diagnostics (crash handler off, stdio → logcat) should become proper Android logging.
- **Modules to keep OFF:** cloud, MuseSampler/MuseSounds, update, crashpad, VST, audio plugins, network, learn, autobot, tours, multi-windows. **MIDI** is OFF only for now: an Android MIDI backend (USB/BLE via `android.media.midi`) is needed later.
- **Assets:** package `share/` minus `autobotscripts`. Everything read through native file APIs (soundfont at least) must be extracted to the files dir on first run.
- **Package/branding:** `org.scoreapp.spike` today. A real app id, name and icon are needed before any release.
- **Recommended order:** build/CI foundation → SAF open/save → audio → touch UI → branding cleanup → hardening.
