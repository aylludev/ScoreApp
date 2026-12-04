# Milestone 2 — Files: Open, Save, Share Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Users open, save and share scores like in any Android app: through the system file picker, from the Files app, and through the share sheet.

**Architecture:** MuseScore's save path writes `<path>_saving` and then renames, which cannot work on Storage Access Framework (SAF) `content://` URIs. So MuseScore keeps working on a **local working copy** in the app's private storage, and a small `AndroidDocumentBridge` maps each working copy to the user's document URI:
- **Open:** copy URI → working copy, register the mapping, open the working copy.
- **Save:** MuseScore saves the working copy as usual, then the bridge copies the bytes to the URI.

Qt 6.10 already reads and writes `content://` through `QFile` (`QtContentFileEngine`). Java is only needed for intents (open-with, share) and for persisting URI permissions.

**Tech Stack:** MuseScore v4.7.7 fork (`scoreapp/main`), Qt 6.10.2 (`QFile`, `QJniObject`, `QNativeInterface::QAndroidApplication`), Java in `android-package/src` (a `QtActivity` subclass, `FileProvider`).

**Spec:** `docs/superpowers/specs/2026-12-02-android-tablet-port-design.md` · **Roadmap:** `docs/superpowers/plans/2026-12-03-roadmap-milestones-1-6.md` (M2) · **Evidence:** `docs/spike/m0-report.md` (Edit → Save row)

## Global Constraints

- Outer branch `m2/files` cut from `m1/build-foundation`; upstream branch `scoreapp/main`.
- Formats opened from other apps: `.mscz`, `.mscx`, `.mxl`, `.musicxml`, `.xml` (MusicXML), `.mid`/`.midi`.
- Working copies live in `QStandardPaths::AppDataLocation + "/documents/<sha1(uri)>/<display name>"`. The mapping (working path → URI) persists in a JSON file next to them (`documents/index.json`), so a reopened recent file still saves back to its URI.
- A failed save must always show the user an error. A silent failure is the bug this milestone exists to fix.
- Smoke tests from milestone 1 must stay green on every task.

## Review Focus

1. **Save reports success but the user's file is empty or stale:** the copy to the URI fails after the local save succeeded. Every export checks bytes written == working-copy size. On mismatch, show "could not be saved" and don't mark the score as saved.
2. **Permission lost after a restart:** reopening a recent file and saving throws `SecurityException`. Persist read+write permission when the picker returns a URI. On a failed export, fall back to Save As (picker) instead of failing silently.
3. **Two documents with the same display name** (`Untitled score.mscz` from two folders) overwrite each other's working copy. The per-URI hash folder prevents it; Task 1 tests it.
4. **Open-with while a score with unsaved changes is open:** the new intent must go through MuseScore's normal open flow, so the "save changes?" prompt still applies. It must not replace the score directly.
5. **Huge or unsupported file shared from another app** (a PDF, a 200 MB file): give a clear "unsupported format" message, and copy the file in a background thread with no ANR (application not responding).

---

### Task 1: Feasibility check and `AndroidDocumentBridge` (open + save round trip)

**Files:**
- Create in upstream: `src/project/internal/platform/android/androiddocumentbridge.{h,cpp}` with class `mu::project::AndroidDocumentBridge`:
  - `static bool isContentUri(const muse::io::path_t& path)`
  - `muse::RetVal<muse::io::path_t> importDocument(const muse::io::path_t& uri)`: copies to the working copy, registers the mapping, returns the working path.
  - `std::optional<muse::io::path_t> documentUriFor(const muse::io::path_t& workingPath) const`
  - `muse::Ret exportDocument(const muse::io::path_t& workingPath)`: copies the bytes to the mapped URI and verifies the size.
  - `muse::RetVal<muse::io::path_t> workingPathForNewDocument(const muse::io::path_t& uri)`: used by Save As to a new URI.
- Modify: `src/project/internal/projectactionscontroller.cpp`:
  - In `openProject(givenPath, …)`: if `isContentUri`, import first, then open the working path.
  - In `saveProjectLocally(filePath, …)`:
    - A content URI (Save As): save to `workingPathForNewDocument(uri)`, then export.
    - A working path with a mapped URI (plain Save): after `project->save`, export.
    - If the export fails, call `warnScoreCouldnotBeSaved` and return false.
- Register the bridge in the project module's IoC on Android only.

- [ ] **Step 1:** Prove Qt can write a URI before building on it (throwaway): in the device app, File → Save → Save to computer → Downloads. Today: 0-byte file plus `saveProject [3]` (RED, from the spike).
- [ ] **Step 2:** Implement the bridge and the controller hooks.
- [ ] **Step 3:** Deploy. New score, enter 3 notes, Save → Save to computer → Downloads `m2-test.mscz`. Expected: no error; `adb shell ls -l /sdcard/Download/m2-test.mscz` has size > 0; `adb pull` it and `unzip -l` lists `m2-test.mscx`.
- [ ] **Step 4:** Edit (add a note), press Save (no picker). Expected: the Downloads file's size or mtime changes, and the title loses the `*`.
- [ ] **Step 5:** Open the pulled file in desktop MuseScore (host build `build-host`): same notes. Then copy a host-made `.mscz` to `/sdcard/Download`, File → Open it on the tablet: it renders.
- [ ] **Step 6:** Same-name test (Review Focus 3): save `dup.mscz` to Downloads and to Documents. Edit and save each. Pull both: each has its own content.
- [ ] **Step 7:** Delete the test files from the device. Commit upstream (`feat: open and save documents through SAF content URIs`), and bump the submodule.

### Task 2: Visible save errors and persisted permissions

**Files:**
- Modify: `androiddocumentbridge.cpp`. On import and Save-As, call `ContentResolver.takePersistableUriPermission(uri, READ|WRITE)` through `QJniObject`, and ignore `SecurityException` for URIs that don't offer it (log a warning).
- Modify: `projectactionscontroller.cpp`. If the export of a plain Save fails with a permission error, show the error, then offer Save As.

- [ ] **Step 1:** RED: revoke access by uninstalling and reinstalling the app while keeping the working copy (`adb install -r` keeps data; `adb shell cmd uri revoke-all` isn't available, so use a file the picker granted without the persist flag: save, force-stop, relaunch, open from Recent, edit, Save). Expected today: export fails; record what the user sees.
- [ ] **Step 2:** Implement.
- [ ] **Step 3:** Repeat Step 1. Expected: Save succeeds after the relaunch (the permission persisted). Force a failure by making the target read-only (pick a file from a read-only provider, e.g. a Drive file without edit rights). Expected: a visible error and a Save As offer.
- [ ] **Step 4:** Commit and bump.

### Task 3: Open with, from other apps (VIEW intents)

**Files:**
- Create: `android/src/org/scoreapp/app/ScoreAppActivity.java`, extending `org.qtproject.qt.android.bindings.QtActivity`. It forwards `getIntent()` at start and `onNewIntent` to native code through a `native void openDocument(String uri)` registered with Qt's JNI.
- Create: `android/AndroidManifest.xml` (generated by Qt once, then checked in), with `ScoreAppActivity` as the launcher, `launchMode="singleTask"`, and intent filters for `ACTION_VIEW` with `content` and `file` schemes and the MIME types: `application/x-musescore`, `application/vnd.recordare.musicxml+xml`, `application/vnd.recordare.musicxml`, `audio/midi`, `audio/x-midi`. Add an `application/octet-stream` fallback with a path pattern for `.mscz`.
- Modify: `scripts/build-android.sh` to copy `android/` into `$BUILD_DIR/android-package/` before the apk target.
- Modify in upstream: the native side registers `openDocument`, which dispatches `file-open` with the URI on the main thread through the normal open flow (Review Focus 4).

- [ ] **Step 1:** RED: `adb push` a host-made `.mscz` to Downloads, then run `adb shell am start -a android.intent.action.VIEW -d content://...` (resolve the URI with `content query --uri content://media/external/downloads`), or use "Open with" in the Files app. Expected today: the app doesn't appear or doesn't open the score.
- [ ] **Step 2:** Implement.
- [ ] **Step 3:** Repeat with the app closed (cold start) and with the app open and an unsaved score. Expected: cold start opens the score; with unsaved changes, the "save changes?" prompt appears first.
- [ ] **Step 4:** Share a PDF to the app if the filters let it through. Expected: "unsupported format", no crash (Review Focus 5).
- [ ] **Step 5:** `check-apk.sh` still passes, and the smoke test still passes with the new launcher activity (`smoke-device.sh` resolves the activity). Commit.

### Task 4: Share through the Android share sheet

**Files:**
- Modify: `android/AndroidManifest.xml` with a `FileProvider` (`androidx.core.content.FileProvider` — if AndroidX is not on the Qt Gradle classpath, add `implementation 'androidx.core:core:1.13.1'` to `android/build.gradle`) for `files/share/`.
- Create: `android/res/xml/file_paths.xml`.
- Create: a Java `ScoreAppShare.share(Activity, String path, String mime)` helper.
- Modify in upstream: add a `share-score` action (File menu, Android only). It exports the current score to `files/share/<name>.mscz` (or `.pdf` through MuseScore's existing PDF export), then calls the helper.

- [ ] **Step 1:** RED: there is no Share entry in the File menu.
- [ ] **Step 2:** Implement.
- [ ] **Step 3:** File → Share → .mscz → pick Gmail/Drive/Nearby Share in the sheet: the attachment arrives with size > 0 (Drive upload, or `adb pull` from the receiver's side where possible). Repeat with PDF.
- [ ] **Step 4:** Commit and bump. Record results in `docs/m2-files-report.md`.
