# Milestone 0 — Feasibility Spike Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove or disprove that MuseScore v4.7.7 can be cross-compiled for Android arm64, launched on a tablet or emulator, and made to render a score. End with a written go/no-go report.

**Architecture:** Throwaway spike. Pin upstream as a submodule. Add an `APP-ANDROID` build configuration modeled on upstream's existing `APP-WEB` configuration, which already disables desktop-only modules. Build with Qt 6.10 for Android plus the NDK. Every blocker gets either a minimal workaround (recorded) or a "blocked" entry in the report. No production code quality is expected.

**Tech Stack:** MuseScore v4.7.7 (C++17/Qt 6/QML, CMake), Qt 6.10 for Android (arm64-v8a) plus Qt 6.10 for macOS (host tools), Android NDK (the version Qt 6.10 documents as supported), Android SDK (already installed at `~/Library/Android/sdk`), CMake, Ninja, `aqtinstall`.

**Spec:** `docs/superpowers/specs/2026-12-02-android-tablet-port-design.md` (section 8, milestone 0)

## Global Constraints

- Upstream pinned to tag `v4.7.7`. No upgrading mid-spike.
- Target ABI `arm64-v8a` and `minSdk` 29 (Android 10).
- Disabled modules: cloud, Muse Sounds/MuseSampler, update, crashpad client, VST, audio plugins, network, learn, autobot, tours.
- Spike code is throwaway: it lives on branch `spike/m0` and is never merged to `main`. Only the report (`docs/spike/m0-report.md`) and the reusable environment script are merged.
- Upstream edits are made inside the submodule on branch `scoreapp/spike-m0` and exported as `spike/patches/*.patch` so they're reviewable.
- The spike is time-boxed to roughly 5 working days of effort. When the time box runs out, write the report with whatever was reached.
- Commits follow conventional commits, with no AI attribution lines.

## Review Focus

1. **Silent stub success:** a module stubbed out to make linking pass makes the app "launch" while editing is broken. The report must list every stub, and Task 5 checks real editing (add a note, then undo).
2. **Assets not in the APK:** fonts (Leland/Bravura), the soundfont, and QML/share files missing, so the score renders as boxes or the app crashes at startup. Task 4 checks that glyphs render, not just that something is on screen.
3. **The emulator hides device problems:** an x86_64 emulator succeeds where an arm64 tablet fails. Task 4 requires arm64: a physical device, or an arm64 system image if no device is available, with the report saying which was used.
4. **The host build gets mistaken for the Android build:** CMake picks up host Qt instead of Android Qt. Task 3 checks the `.so` architecture with `file`.
5. **Process death and permissions:** opening a file from Downloads fails because there's no Storage Access Framework (SAF) support. Task 5 records how a score was loaded, through a bundled asset or an external file.

---

### Task 1: Toolchain environment

**Files:**
- Create: `scripts/env-android.sh`. It exports `ANDROID_SDK_ROOT`, `ANDROID_NDK_ROOT`, `QT_HOST_PATH`, `QT_ANDROID_PATH`, and `JAVA_HOME`.
- Create: `scripts/check-env.sh`. It exits non-zero and names each missing tool.
- Create: `.gitignore` with `build*/`, `.qt/`, `*.apk`, and `local.properties`.

**Interfaces:**
- Produces: `source scripts/env-android.sh` sets the five variables above. Later tasks use `$QT_ANDROID_PATH/bin/qt-cmake`.

- [ ] **Step 1:** Write `scripts/check-env.sh`. It checks `cmake ≥ 3.24`, `ninja`, a JDK 17, `$ANDROID_NDK_ROOT/source.properties`, `$QT_ANDROID_PATH/bin/qt-cmake`, and `$QT_HOST_PATH/bin/qmake`.
- [ ] **Step 2:** Run `bash scripts/check-env.sh`. Expected: FAIL, listing cmake, ninja, NDK, and both Qt paths as missing.
- [ ] **Step 3:** Install the tools.
  - `brew install cmake ninja openjdk@17` and `pipx install aqtinstall`.
  - Install the NDK version Qt 6.10 supports, using `sdkmanager "ndk;<version>"`.
  - `aqt install-qt mac desktop 6.10.<latest> clang_64 -O ~/Qt` and `aqt install-qt all_os android 6.10.<latest> android_arm64_v8a -O ~/Qt`, including the modules upstream's CI installs (copy the list from `buildscripts/ci/linux/setup.sh` at `v4.7.7`).
  - Write `scripts/env-android.sh` pointing at those paths.
- [ ] **Step 4:** Run `source scripts/env-android.sh && bash scripts/check-env.sh`. Expected: exit 0 and "all tools present".
- [ ] **Step 5:** Commit on `main`: `chore: add android toolchain environment scripts`.

### Task 2: Upstream submodule and host-build baseline

**Files:**
- Create: `.gitmodules` with the `upstream` submodule pointing to `https://github.com/musescore/MuseScore.git`.
- Create: `docs/spike/m0-report.md` with the sections Environment, Configure, Compile, Link, Package, Launch, Render, Edit, Playback, Blockers, Stubs, Verdict.

- [ ] **Step 1:** Create branch `spike/m0`. Run `git submodule add https://github.com/musescore/MuseScore.git upstream && git -C upstream checkout v4.7.7`.
- [ ] **Step 2:** Do a host sanity build of the `APP-WEB` configuration with the macOS Qt (`cmake -S upstream -B build-host -G Ninja -DBUILD_CONFIGURATION=APP-WEB -DCMAKE_PREFIX_PATH=$QT_HOST_PATH`, then `cmake --build build-host`). Expected: it builds. If it doesn't, record why. This separates "upstream reduced config is broken" from "Android is broken".
- [ ] **Step 3:** Record in the report the result, the build time, and which modules `APP-WEB` turns on and off (from `SetupConfigure.cmake`).
- [ ] **Step 4:** Commit: `chore(spike): pin upstream v4.7.7 and record host baseline`.

### Task 3: `APP-ANDROID` configuration that configures and compiles

**Files:**
- Modify (submodule branch `scoreapp/spike-m0`): `upstream/SetupConfigure.cmake`. Add an `APP-ANDROID` branch that copies `APP-WEB`, but with `MUSE_THREADS_SUPPORT ON`, `QT_CONCURRENT_SUPPORTED ON`, `MUSE_MODULE_AUDIO_EXPORT ON`, and the global-constraint modules OFF.
- Modify: other upstream CMake or source files only as blockers require.
- Create: `scripts/build-android.sh`. It runs `qt-cmake -S upstream -B build-android -G Ninja -DBUILD_CONFIGURATION=APP-ANDROID -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-29 -DQT_HOST_PATH=$QT_HOST_PATH`, then `cmake --build build-android`.
- Create: `spike/patches/` with the output of `git -C upstream format-patch v4.7.7..scoreapp/spike-m0`.

- [ ] **Step 1:** Run `bash scripts/build-android.sh`. Expected: FAIL at configure. This step makes sure the script reaches CMake.
- [ ] **Step 2:** Add the `APP-ANDROID` configuration. Rerun until configure succeeds. Log each error and fix in the report under Configure.
- [ ] **Step 3:** Iterate compile errors. For each one, apply the minimal fix, or stub the module (add it to the report's Stubs table with the reason). Log everything under Compile and Link.
- [ ] **Step 4:** Verify the build is really for Android: run `file build-android/**/libmscore*.so`. Expected: `ELF 64-bit LSB shared object, ARM aarch64`.
- [ ] **Step 5:** Export the patches. Commit: `feat(spike): add APP-ANDROID build configuration`.

### Task 4: Package, launch, and render on arm64

**Files:**
- Create or modify the Android packaging that Qt's `qt_add_executable` and `androiddeployqt` need: `android/AndroidManifest.xml` (package `org.scoreapp.spike`, `minSdk` 29, landscape) and the CMake `QT_ANDROID_PACKAGE_SOURCE_DIR` wiring.
- Assets: make sure the upstream `share/` contents (fonts, templates, soundfont) end up in the APK assets.

- [ ] **Step 1:** Run `cmake --build build-android --target apk`. Iterate until `build-android/**/*.apk` exists. Log under Package.
- [ ] **Step 2:** Run `adb install -r <apk>` on an arm64 device, or an `arm64-v8a` system image emulator. Record which one in the report.
- [ ] **Step 3:** Launch it and capture `adb logcat -d | rg -i "mscore|qml|fatal"`. Expected: the home screen is visible and there's no fatal error. Iterate on crashes (log under Launch).
- [ ] **Step 4:** Open a score. Use a bundled demo from `upstream/demos/` copied into assets, and record the loading path. Take the screenshot `adb exec-out screencap -p > docs/spike/m0-render.png`. Expected: the notes and clefs render as real glyphs, not boxes.
- [ ] **Step 5:** Commit the screenshot and report: `docs(spike): record android launch and render results`.

### Task 5: Edit, playback probe, and verdict

- [ ] **Step 1:** Edit probe on the device. Select a measure, enter one note with touch or a hardware keyboard, undo, redo, and save to the app's internal storage. Record pass/fail for each action and the reason.
- [ ] **Step 2:** Playback probe. Record whether `MUSE_MODULE_AUDIO` builds and whether any audio comes out. A missing Android driver is the expected result: confirm that `src/framework/audio/driver/platform/` has no Android driver, and record the effort estimate for an Oboe driver. Note that the bundled FluidSynth (`thirdparty/fluidsynth-2.3.3/src/drivers/fluid_oboe.cpp`) has an Oboe driver to reuse as a reference.
- [ ] **Step 3:** Measure the APK size, the cold-start time (`adb shell am start -W`), and the memory after opening the score (`adb shell dumpsys meminfo org.scoreapp.spike | rg TOTAL`).
- [ ] **Step 4:** Write the Verdict section with one of three outcomes:
  - **GO:** it renders and edits; blockers are listed and sized.
  - **GO WITH RISKS:** it renders, but specific blockers are each estimated in days.
  - **NO-GO:** it doesn't render, with the root causes and what would be needed.

  Include an input list for the milestone 1–6 plan: required patches, modules to stub, audio driver estimate, and asset handling.
- [ ] **Step 5:** Merge only `docs/spike/` and `scripts/` into `main` with `git checkout main && git checkout spike/m0 -- docs/spike scripts`. Commit: `docs: add milestone 0 feasibility report`.
