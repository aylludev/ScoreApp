# Milestone 3 — Audio Playback Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Scores play through the tablet's speakers with the bundled MS Basic soundfont.

**Architecture:** An `AAudioDriver` implements MuseScore's `IAudioDriver` with the NDK's AAudio API (in the NDK since API 26; our minSdk is 29, so there is no Oboe dependency). It replaces the spike's `NullAudioDriver`. FluidSynth opens soundfonts with native file APIs that cannot read `assets:/`, so on Android the bundled `share/sound/` is copied once to the app's private files dir, and `AudioConfiguration::soundFontDirectories()` points there instead of at `appDataPath()`.

**Tech Stack:** MuseScore v4.7.7 fork (`scoreapp/main`), NDK r27c AAudio (`<aaudio/AAudio.h>`, link `aaudio`), Qt 6.10.2 (`QFile`, `QStandardPaths`, `QGuiApplication::applicationStateChanged`).

**Spec:** `docs/superpowers/specs/2026-12-02-android-tablet-port-design.md` · **Roadmap:** `docs/superpowers/plans/2026-12-03-roadmap-milestones-1-6.md` (M3) · **Evidence:** `docs/spike/m0-report.md` (Playback section, including the milestone-1 correction)

## Global Constraints

- Work continues on top of milestone 1: outer branch `m3/audio` rebased onto `main` (milestones 1 and 2 merged); upstream branch `scoreapp/main` (head `962f29be`). The milestone 2 logs already show the symptom Task 1 fixes (`Not found: MS Basic`).
- Callback contract (from `IAudioDriver` and the ALSA driver): interleaved **float32**, `len` in bytes = `frames × channels × sizeof(float)`.
- Output: stereo, the sample rate the device reports natively (no resampling in AAudio), performance mode `AAUDIO_PERFORMANCE_MODE_LOW_LATENCY`, sharing mode shared.
- Soundfont copy target: `QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/sound"`. Copy only when a file is missing or its size differs from the asset.
- Done-when (from the roadmap): a demo score plays with correct tempo, dynamics and repeats; no underruns at the chosen buffer on the MatePad.
- Commits: conventional commits, no AI attribution, upstream commits authored as `ScoreApp`.

## Review Focus

1. **Silent "success":** the driver opens and the engine runs, but the buffer is all zeros (soundfont not loaded, wrong format, wrong channel count). The device test in Task 3 must prove there is non-silent output, not just that a stream opened.
2. **Headphones plugged or unplugged, Bluetooth connect:** AAudio disconnects the stream (`AAUDIO_ERROR_DISCONNECTED`) and playback dies silently. The error callback must reopen the stream on another thread (never inside the callback). Task 2 tests it by plugging headphones in mid-playback.
3. **App sent to background while playing:** audio keeps running and drains battery, or the stream is never restarted on return. Task 2 stops the stream on `Qt::ApplicationSuspended` and restarts it on `ApplicationActive`.
4. **First-run copy interrupted or the app upgraded:** a partial `.sf3` makes FluidSynth fail. The copy writes to `<name>.part` and renames on success; the size check catches upgrades. Task 1 tests a truncated file.
5. **Blocking work in the real-time callback** (allocations, locks, logging): causes underruns. The callback only calls the engine callback and copies; underruns are measured with `AAudioStream_getXRunCount` and logged on close.

---

### Task 1: Soundfont extraction from APK assets

**Files:**
- Create in upstream: `src/framework/audio/main/internal/platform/android/androidsoundfontinstaller.{h,cpp}` with `muse::audio::AndroidSoundFontInstaller`. Its static method `io::path_t installBundledSoundFonts(const io::path_t& assetsDir, const io::path_t& targetDir)` copies every file in `assetsDir` (non-recursive) to `targetDir`. Copy only files that are missing or differ in size. Write to `.part`, then rename. Return `targetDir`, or an empty path if a copy failed (logged with LOGE).
- Modify: `src/framework/audio/main/internal/audioconfiguration.cpp` `soundFontDirectories()`. On `Q_OS_ANDROID`, push the installer's result for `appDataPath() + "/sound"` instead of `appDataPath()`. Call the installer once and cache the result in a function-local static.
- Modify: `src/framework/audio/main/CMakeLists.txt` to add the files on Android. It already splits by platform (`platform/web` vs `platform/general` soundfont controllers).

**Interfaces:**
- Produces: `AndroidSoundFontInstaller::installBundledSoundFonts(assetsDir, targetDir) -> io::path_t`.

- [ ] **Step 1:** Device test, RED: run `SMOKE_REQUIRE_LOG="SoundFontRepository" bash scripts/smoke-device.sh`, then check that `adb logcat -d -s mscore:E` contains **no** `Failed parse SoundFont`. Expected today: FAIL (the error is present).
- [ ] **Step 2:** Implement the installer and the `soundFontDirectories()` change.
- [ ] **Step 3:** Deploy, then run the same checks. Expected: no `Failed parse SoundFont` line, and `adb shell run-as org.scoreapp.app ls -l files/sound` (or the AppDataLocation path that `log path:` reveals) lists `MS Basic.sf3` with the asset's size.
- [ ] **Step 4:** Test a truncated file: `adb shell run-as org.scoreapp.app truncate -s 1000 <path>/MS\ Basic.sf3`, then relaunch. Expected: the file is restored to full size and there is still no parse error.
- [ ] **Step 5:** Commit upstream (`feat: install bundled soundfonts to app storage on Android`) and bump the submodule.

### Task 2: AAudio driver

**Files:**
- Create in upstream: `src/framework/audio/driver/platform/android/aaudiodriver.{h,cpp}` with `muse::audio::AAudioDriver : public IAudioDriver`.
  - `name()` returns `"AAudio"`. There is one device: `{"default", "Device speaker / output"}`.
  - `open(spec, activeSpec)`:
    - Builds an output stream: float, 2 channels, low latency, shared mode, the requested sample rate as a hint.
    - Sets `setFramesPerDataCallback(spec.output.samplesPerChannel)`.
    - Data callback: calls `spec.callback(reinterpret_cast<uint8_t*>(audioData), numFrames * channels * sizeof(float))` and returns `AAUDIO_CALLBACK_RESULT_CONTINUE`.
    - Error callback: on `AAUDIO_ERROR_DISCONNECTED`, schedules a reopen with the same spec on a separate `std::thread`.
    - Fills `activeSpec` with the stream's real sample rate, frames and channel count, then requests start.
  - `close()` stops and closes the stream and logs `xruns: <count>`.
  - `availableOutputDeviceBufferSizes()` returns `{256, 512, 1024, 2048}`. `availableOutputDeviceSampleRates()` returns `{44100, 48000}`.
  - Lifecycle: in `init()`, connect to `QGuiApplication::applicationStateChanged`. On `Qt::ApplicationSuspended`, request a stop; on `Qt::ApplicationActive`, if the driver is opened, request a start.
- Modify: `src/framework/audio/main/internal/audiodriverfactory.cpp`. The Android branch (today `#ifdef Q_OS_ANDROID` includes `nullaudiodriver.h`) lists and creates `"AAudio"`. Remove `nullaudiodriver.h`.
- Modify: `audioconfiguration.cpp`. The Android default API is `"AAudio"`.
- Modify: `src/framework/audio/driver/CMakeLists.txt`. It has no Android branch today (the null driver is header-only): add an `elseif(OS_IS_ANDROID)` branch (set in `buildscripts/cmake/GetPlatformInfo.cmake`) with the driver files, and link `aaudio`.

**Interfaces:**
- Consumes: `IAudioDriver` (`src/framework/audio/iaudiodriver.h`).
- Produces: the driver name `"AAudio"`, used in logs and tests.

- [ ] **Step 1:** RED: `SMOKE_REQUIRE_LOG="Opened audio driver: AAudio" bash scripts/smoke-device.sh`. Expected: FAIL (today the driver is "Null").
- [ ] **Step 2:** Implement the driver, the factory and the default.
- [ ] **Step 3:** Deploy and run Step 1's command. Expected: PASS. Logcat shows the active spec (sample rate, frames).
- [ ] **Step 4:** Background test: start playback (open a new score, enter notes, press Play), press Home, wait 5 s. `adb shell dumpsys media.audio_flinger` shows no active track for our uid. Return to the app and press Play: it plays again.
- [ ] **Step 5:** Disconnect test: during playback, plug in or unplug headphones, or connect a Bluetooth speaker. Expected: logcat shows the reopen and playback continues on the new output. If no headphones are available, ledger it as unverified and keep the code.
- [ ] **Step 6:** Commit upstream (`feat: add AAudio output driver for Android`), bump the submodule.

### Task 3: Playback proof and measurements

**Files:**
- Modify: `scripts/smoke-device.sh` only if a reusable "is audio flowing" check falls out of this task; otherwise no file changes besides the report.
- Modify: `docs/spike/m0-report.md` → add a "Milestone 3 results" section (or create `docs/m3-audio-report.md` if the spike report no longer fits). It records the measured output latency (`AAudioStream_getBufferSizeInFrames` / sample rate, plus `framesPerBurst`), the xrun count after 60 s of playback, and the user's listening check.

- [ ] **Step 1:** Non-silent output, objective check: during playback, `adb shell dumpsys media.audio_flinger` shows an active track for our uid. The user hears it: ask the user to confirm audible playback of a score with dynamics (p → f) and a repeat, at the correct tempo.
- [ ] **Step 2:** Play for 60 s, then stop. Expected: logged `xruns: 0` (or a small number, recorded). If xruns > 0 at 1024 frames, raise the buffer and record the tradeoff.
- [ ] **Step 3:** Write the results, then commit: `docs: record milestone 3 audio results`.
