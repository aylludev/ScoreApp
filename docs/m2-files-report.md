# Milestone 2: Files — Report

Device: Huawei tablet (Android, arm64-v8a). Build: `scoreapp/main` with M2 commits, RelWithDebInfo, signed with a throwaway test key.

## What works

| Flow | Result |
|------|--------|
| New score, Save As to Downloads (system picker) | Valid `.mscz` (30 609 B), notes intact. Before M2: 0-byte file, `saveProject [3]`. |
| Re-save to the same document, longer and shorter | Both valid (`unzip -t` clean). Writing uses `ContentResolver` mode `"wt"`, which truncates. |
| Open from the picker | The score opens from a local working copy. A MuseScore 2.0.2 file migrates and saves as v4 (82 759 B). |
| Desktop round trip | Official MuseScore 4 (macOS) converts tablet-saved files to PDF (exit 0). |
| Reopen from Recent after an app restart | Re-imports the document first, so edits made elsewhere are kept, then saves back to it. |
| Document no longer writable | "Your score could not be saved" with a **Save as…** button. The score stays marked unsaved, and the rescue copy keeps the edits. |
| Open a second score while one is open | Asks to save the current score, then replaces it. Android has one window. |
| "Open with" from the Files app (cold and warm start) | Opens the score. With unsaved changes, it asks to save first. |
| "Open with" a non-score file | "Cannot open this file". The current score stays open. No crash. |
| File → Share score… / Share as PDF… | Android share sheet. A local receiver got `.mscz` (29.9 KB) and PDF (26 148 B, `%PDF-1.4`). |

## How it works

- `AndroidDocumentBridge` (`src/project/internal/platform/android/`) maps each `content://` document to a working copy, `files/documents/<sha1(uri)>/<name>`. The mapping is persisted in `index.json`. Open imports the document into the copy, and save exports the copy back. MuseScore itself only ever sees local paths.
- The QML file dialog branch of `Interactive` now keeps non-file URLs as URIs. Before, `toLocalFile()` turned them into empty strings, which read as "cancelled".
- `ScoreAppActivity` (launcher, `singleTask`) forwards `VIEW` intents to native code, which dispatches `file-open`.
- Sharing writes a copy to `files/share/` and sends it through Qt's existing `FileProvider` (`<package>.qtprovider`).

## Known limits

- Document providers often label `.mscz` as `application/octet-stream` and hide the file name. ScoreApp therefore accepts any `octet-stream` from `content://`, and rejects non-scores with an error.
- Opening an older-format score asks for Save As. This is upstream behaviour.
- Imports run on the UI thread (copied in chunks). A very large score can freeze the UI while it is copied.
- Saves to cloud providers (Drive, OneDrive) have not been tested on a device. Only the local Downloads provider has.
- The same document reached through different URIs (`raw:`, `msf:`, `document/N`) gets separate working copies and duplicate Recent entries. Each copy is re-imported from the document when it is opened.
- Playback errors in the logs (`Not found: MS Basic`) belong to Milestone 3 (audio).
