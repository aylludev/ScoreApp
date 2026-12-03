# Milestone 1 — Build Foundation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the milestone-0 spike into a reproducible base: a clean upstream fork branch, real fixes instead of spike hacks, release-quality packaging, smoke tests, and CI.

**Architecture:** Upstream MuseScore stays a git submodule, now pointing at a GitHub fork whose branch `scoreapp/main` (cut from `v4.7.7`) carries our changes as reviewable commits. The ScoreApp repo holds scripts, CI and docs. Two smoke tests (host window and real device) are the regression gate, because MuseScore cannot run offscreen on macOS (it crashes in `MacOSPlatformTheme::applyPlatformStyleOnWindowForTheme`).

**Tech Stack:** MuseScore v4.7.7 (C++17/Qt/QML, CMake), Qt 6.10.2, NDK r27c, JDK 17, bash, adb, GitHub Actions, `gh`.

**Spec:** `docs/superpowers/specs/2026-12-02-android-tablet-port-design.md` · **Roadmap:** `docs/superpowers/plans/2026-12-03-roadmap-milestones-1-6.md` · **Evidence:** `docs/spike/m0-report.md`

## Global Constraints

- Upstream base tag `v4.7.7`; fork branch `scoreapp/main`; spike branch `scoreapp/spike-m0` stays untouched as a reference.
- minSdk 29, arm64-v8a only, Qt 6.10.2, NDK 27.2.12479018, build-tools 35.0.0.
- App identity is configurable and must not contain "MuseScore": CMake cache vars `SCOREAPP_APP_ID` (default `org.scoreapp.app`) and `SCOREAPP_APP_NAME` (default `ScoreApp`).
- Signing keys never live in the repo. Release signing reads `SCOREAPP_KEYSTORE`, `SCOREAPP_KEYSTORE_PASSWORD`, `SCOREAPP_KEY_ALIAS` and `SCOREAPP_KEY_PASSWORD` from the environment (GitHub secrets in CI).
- Commit messages follow conventional commits, with no AI attribution lines.
- **User gate:** creating GitHub repositories, pushing, and adding secrets are outward-facing. Each one needs the user's explicit OK at execution time.

## Review Focus

1. **The device smoke test passes while the UI is broken:** "process alive" is not enough. The test must also fail on `Failed to load main qml` and on `Oops! Application crashed` in logcat. Task 1 includes both.
2. **The cloud stub silently "succeeds":** stub methods must return an explicit error (`make_ret(Ret::Code::NotSupported)` or the equivalent), never a fake success, so callers show "not available" instead of acting on empty data. Task 3 tests that the upload method returns an error.
3. **Lost logs after removing the stdio hack:** if `AndroidLogDest` is not registered before the first log line, startup errors vanish again. Task 4's test looks for a line that is logged early (`GuiApp::setup`).
4. **A release APK built in debug or left unsigned:** the release script must fail when signing env vars are missing, never fall back to the debug key. Task 5 tests that.
5. **CI drifting from the local build:** CI must call the same `scripts/build-android.sh`, not a duplicated command line. Task 6 checks it.

---

### Task 1: Smoke tests (characterization against the spike build)

**Files:**
- Create: `scripts/smoke-device.sh`. Takes the package id as arg 1 (default `org.scoreapp.spike`). It clears logcat, force-stops and launches the app, and waits 20 s. It **fails** if the pid is gone, or if the `mscore` logcat tag contains `Failed to load main qml` or `Oops! Application crashed`. It prints `SMOKE DEVICE PASS` on success.
- Create: `scripts/smoke-host.sh`. Launches `build-host/src/app/mscore.app/Contents/MacOS/mscore` (window mode) for 20 s with stdout captured. It fails on exit before the timeout, `Failed to load main qml` or `Oops!`, and prints `SMOKE HOST PASS`.
- Create: `scripts/check-apk.sh <apk>`. It fails unless the APK contains `lib/arm64-v8a/libmscore_arm64-v8a.so` and `assets/share/templates/`, and the manifest's `minSdkVersion` is `29` (`aapt2 dump badging`).

**Interfaces:**
- Produces: `bash scripts/smoke-device.sh <pkg>`, `bash scripts/smoke-host.sh` and `bash scripts/check-apk.sh <apk>`. Each exits 0 and prints `... PASS`. Tasks 2–6 use them as their test commands.

- [ ] **Step 1:** Write the three scripts.
- [ ] **Step 2:** Prove that each one can fail. Run `smoke-device.sh org.nonexistent.app`. Expected: FAIL "pid not found". Run `check-apk.sh` on a copy of the APK with `assets/share/templates` deleted via `zip -d`. Expected: FAIL "templates missing".
- [ ] **Step 3:** Run all three against the current spike build (`spike/m0`, package `org.scoreapp.spike`). Expected: three PASS lines. This is the baseline.
- [ ] **Step 4:** Commit on `main`: `test: add host, device and apk smoke tests`.

### Task 2: GitHub fork and the `scoreapp/main` branch (USER GATE)

**Files:**
- Modify: `.gitmodules`. The `upstream` URL points at the user's fork.
- Upstream fork branch `scoreapp/main`: the spike commits re-applied as separate, focused commits, **without** the spike-only diagnostics (stdio→logcat redirect, macOS backtrace dump, `SCOREAPP_NATIVE_CRASH`). Keep "crash handler disabled on Android" as a permanent change, since Android tombstones are better.

- [ ] **Step 1:** Ask the user to confirm before creating anything on GitHub. Then run `gh repo create <user>/ScoreApp --public --source . --remote origin` and `gh repo fork musescore/MuseScore --clone=false`.
- [ ] **Step 2:** In `upstream`, run `git checkout -b scoreapp/main v4.7.7`. Re-apply from `scoreapp/spike-m0`, split by topic. Each commit must build on its own:
  1. `build: detect Android and add APP-ANDROID configuration`
  2. `build: guard Linux-only code paths on Android`
  3. `build: fix fdk-aac AOSP-only log include`
  4. `feat: package share/ as APK assets and resolve appDataPath`
  5. `feat: add silent audio driver placeholder for Android`
  6. `fix: disable signal crash handler on Android`

  Leave the `ConvertFileToScoreService` null guard and the cloud QML stub signals **out**: Task 3 replaces them.
- [ ] **Step 3:** Run `git -C upstream remote add fork <fork-url> && git -C upstream push fork scoreapp/main`, and set the submodule URL to the fork.
- [ ] **Step 4:** Rebuild and run `bash scripts/smoke-host.sh`. Expected: **FAIL** with a crash in `ConvertFileToScoreService::init` (the cloud fix is deliberately absent). This is the RED for Task 3.
- [ ] **Step 5:** Commit on `main`: `build: track upstream fork branch scoreapp/main`.

### Task 3: Real cloud stub service

**Files:**
- Create in `upstream`: `src/framework/stubs/cloud/musescorecomservicestub.{h,cpp}` implementing `muse::cloud::IMuseScoreComService`, and `src/framework/stubs/cloud/musescorecomconvertservicestub.{h,cpp}` implementing `IMuseScoreComConvertService`. Every async/RetVal method returns an error (`Ret::Code::NotSupported` or the closest existing code). Progress-returning methods return a progress that finishes immediately with that error. `authorization()` returns the existing `AuthorizationServiceStub`.
- Modify: `src/framework/stubs/cloud/cloudstubmodule.cpp` to register `IMuseScoreComService`. Modify `src/framework/stubs/cloud/CMakeLists.txt` to add the sources.
- Modify: `src/framework/stubs/cloud/qml/Muse/Cloud/CloudScoresView.qml` to add the signals `revealInFileBrowserRequested(var)`, `viewOnlineRequested(var)` and `deleteScoreRequested(var, var)` and `function refresh() {}` (same as the spike).

**Interfaces:**
- Consumes: the interfaces in `src/framework/cloud/musescorecom/imusescorecomservice.h` and `imusescorecomconvertservice.h`.

- [ ] **Step 1:** The RED from Task 2, Step 4 is the failing test. Re-run `bash scripts/smoke-host.sh`. Expected: FAIL (crash).
- [ ] **Step 2:** Implement both stubs and the registration.
- [ ] **Step 3:** Run `bash scripts/smoke-host.sh`. Expected: FAIL on `Failed to load main qml` (the QML stub is still missing). Then add the QML stub members and re-run. Expected: `SMOKE HOST PASS`.
- [ ] **Step 4:** Error, not fake success. Add a log line in the stub's `uploadScore` (`LOGW() << "cloud not available"`). On the host, trigger File → Save to cloud and check the log contains `cloud not available` and the app is still alive.
- [ ] **Step 5:** Build for Android, deploy, and run `bash scripts/smoke-device.sh org.scoreapp.spike`. Expected: PASS.
- [ ] **Step 6:** Commit upstream (`feat: add cloud service stubs for builds without cloud`), push to the fork, and bump the submodule on `main`.

### Task 4: Android log destination

**Files:**
- Create in `upstream`: `src/framework/global/internal/platform/android/androidlogdest.{h,cpp}` with `class AndroidLogDest : public kors::logger::LogDest`. It writes each message with `__android_log_write`: tag `mscore`, priority mapped from the log type (ERROR→`ANDROID_LOG_ERROR`, WARN→`ANDROID_LOG_WARN`, INFO→`ANDROID_LOG_INFO`, DEBUG→`ANDROID_LOG_DEBUG`). Uses the same layout as the console dest.
- Modify: `src/framework/global/globalmodule.cpp:169`. On `Q_OS_ANDROID`, add `AndroidLogDest` instead of `ConsoleLogDest`. Link `log` in `src/framework/global/CMakeLists.txt` for Android.

- [ ] **Step 1:** Extend `smoke-device.sh` so it also fails unless logcat tag `mscore` contains `GuiApp::setup`. Run it on the Task 3 build (no stdio hack). Expected: FAIL "no mscore log lines".
- [ ] **Step 2:** Implement `AndroidLogDest` and the registration.
- [ ] **Step 3:** Deploy and run `bash scripts/smoke-device.sh org.scoreapp.spike`. Expected: PASS, and `adb logcat -s mscore:E` shows only ERROR-priority lines (priority mapping works).
- [ ] **Step 4:** Commit upstream (`feat: send log output to logcat on Android`), push, and bump the submodule.

### Task 5: App identity, release build, signing, size

**Files:**
- Modify in `upstream`: `src/app/CMakeLists.txt` (Android branch). Replace the hard-coded `org.scoreapp.spike` / `ScoreApp spike` with the cache vars `SCOREAPP_APP_ID` and `SCOREAPP_APP_NAME` (defaults from Global Constraints).
- Modify: `scripts/build-android.sh`. Add `BUILD_TYPE` (default `RelWithDebInfo`; `Release` for releases), plus the install + assets copy + `apk` target steps (moved from `deploy-android.sh` so CI and local share them).
- Create: `scripts/package-release.sh`. Builds with `BUILD_TYPE=Release`, zipaligns, and signs with the env keystore. It **exits 1 with "missing signing env"** if any of the four signing vars is unset. Output: `dist/ScoreApp-<version>-arm64-v8a.apk` plus `.sha256`.
- Modify: `scripts/deploy-android.sh` so it calls `build-android.sh`, and so the default package id comes from `aapt2`, not hard-coded.

- [ ] **Step 1:** Run `scripts/package-release.sh` with no env vars. Expected: exit 1, "missing signing env". This test exists before the script's signing code does.
- [ ] **Step 2:** Implement the cache vars and the scripts.
- [ ] **Step 3:** Create a local throwaway keystore in the scratch dir, export the four vars, and run `scripts/package-release.sh`. Then run `bash scripts/check-apk.sh dist/*.apk`. Expected: PASS. Also run `unzip -p dist/*.apk lib/arm64-v8a/libmscore_arm64-v8a.so > /tmp/x.so && file /tmp/x.so`. Expected: no `with debug_info`. Record the APK size in `docs/spike/m0-report.md` → Measurements.
- [ ] **Step 4:** Uninstall the spike package, install the release APK, and run `bash scripts/smoke-device.sh org.scoreapp.app`. Expected: PASS, and the launcher label is `ScoreApp`.
- [ ] **Step 5:** Commit upstream and `main`: `build: configurable app identity and signed release packaging`.

### Task 6: CI on GitHub Actions (USER GATE for secrets)

**Files:**
- Create: `.github/workflows/android.yml`. Runs on `push`, `pull_request` and tags `v*`, on `ubuntu-24.04`. Steps:
  - Check out with submodules.
  - Install JDK 17, Ninja and CMake.
  - Install Qt 6.10.2 (desktop `linux_gcc_64` as the host Qt, plus `android_arm64_v8a`, with the modules `qt5compat qtnetworkauth qtshadertools qtwebsockets`) via `aqtinstall`, cached.
  - Install NDK `27.2.12479018` via `sdkmanager`.
  - Run `scripts/build-android.sh` (same script as local; `env-android.sh` must accept Linux paths through env overrides).
  - Run `scripts/check-apk.sh`.
  - Upload the APK artifact.
  - On `v*` tags: run `scripts/package-release.sh` with secrets, then `gh release create --draft` with the APK, `.sha256`, and a link to the tag's source.
- Modify: `scripts/env-android.sh`. Only set macOS defaults when `uname` is `Darwin`; on Linux, require the env vars to be set.

- [ ] **Step 1:** Run `rg -n "qt-cmake|cmake --build" .github/workflows/android.yml`. Expected: **no matches**. The workflow must only call scripts (Review Focus 5).
- [ ] **Step 2:** Ask the user to confirm, then add the four signing secrets with `gh secret set` from a release keystore. The user creates and keeps the keystore; it never enters the repo or the chat.
- [ ] **Step 3:** Push `main`, then run `gh run watch`. Expected: the workflow is green and the artifact contains an APK that passes `check-apk.sh` when downloaded.
- [ ] **Step 4:** Push the test tag `v0.0.1-ci`. Expected: a **draft** release with the APK and checksum. Delete the draft and the tag afterwards (`gh release delete --yes`, `git push --delete origin v0.0.1-ci`).
- [ ] **Step 5:** Commit: `ci: build and package Android APK on GitHub Actions`.
