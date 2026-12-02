# ScoreApp — MuseScore 4 Port for Android Tablets (Design)

Date: 2026-12-02
Status: Draft, pending approval

## 1. Intent

Build a full music notation editor for Android tablets with feature parity with
MuseScore 4 desktop, by porting the MuseScore 4 codebase rather than writing a new
editor. Stylus input (handwriting notes and markings with a pen) is the
differentiating feature and comes in a second phase, on top of a working port.

Why port instead of rewrite: MuseScore's engraving engine, file formats, and playback
are the product of 15+ years of work. Rewriting them would postpone parity (and the
stylus work) by years.

## 2. Goals

- **Phase 1:** MuseScore 4 editing parity on Android tablets with a touch-adapted UI.
- Full round-trip compatibility with desktop `.mscz` files, in both directions.
- Import and export of MusicXML, MIDI, PDF, PNG/SVG, and audio, as upstream supports them.
- Offline playback using the bundled free soundfont (MS Basic).
- Distribution as a signed APK on GitHub Releases, with the matching source tagged.
- **Phase 2:** stylus input (separate design, written once Phase 1 is stable).

## 3. Non-goals (Phase 1)

- Phones and small screens.
- Google Play distribution (possible later; F-Droid is a natural fit).
- Muse Sounds, Muse Hub, and musescore.com cloud upload/login. These are proprietary
  Muse Group services.
- New notation features that upstream MuseScore does not have.

## 4. Anti-goals

- Forking the engraving or layout logic in ways that break `.mscz` compatibility with
  desktop MuseScore.
- Using the "MuseScore" name or logo in the app's identity (trademark).
- A "port" that technically runs but is unusable by touch: desktop-only interactions
  (hover, right-click, tiny hit targets) must all have a touch equivalent.

## 5. Constraints

- **License:** GPLv3, inherited from MuseScore. All source is public, and every release
  links to its exact source.
- **Trademark:** the app has its own name and icon. "Based on MuseScore" attribution
  goes in About/README only.
- **Platform:** Android 10 (API 29)+, arm64-v8a. Tablets ≥ 8", landscape first, portrait
  supported.
- **Toolchain:** the Qt 6 version and CMake setup the pinned upstream tag requires, using
  Qt for Android with the matching NDK.
- **Upstream:** follow a pinned MuseScore 4.x release tag. Keep Android changes isolated
  so upstream merges stay feasible.

## 6. Approaches considered

| Approach | Summary | Trade-offs | Decision |
|---|---|---|---|
| **A. Full port via Qt for Android** | Build MuseScore 4 (C++/Qt 6/QML) for Android; adapt its QML UI to touch | Only realistic path to parity, and stylus is reachable through Qt pointer events. Costs: GPL, heavy build work, UI adaptation, new audio driver | **Chosen** |
| B. Engine via JNI + native Kotlin/Compose UI | Reuse the engine only; write a new Android UI | More native UX and Android Ink API. But the engine still needs Qt, plus a JNI bridge, plus rewriting the whole UI: parity much later | Rejected |
| C. Rewrite in Kotlin | New editor from scratch | License freedom. But parity is years away, which contradicts the goal | Rejected |

## 7. Architecture

```
ScoreApp repo
├── upstream/            MuseScore source, git submodule pinned to a 4.x tag
├── patches/ or fork     Minimal upstream changes (prefer a fork branch over patch files)
├── android/             Gradle project, AndroidManifest, icons, signing config
├── src/                 Android-only C++/QML modules:
│   ├── audio driver     AAudio/Oboe implementation of upstream's audio driver interface
│   ├── platform         Storage (SAF), permissions, lifecycle, file associations
│   └── touch UI         QML overrides/variants of desktop panels for touch
├── docs/
└── .github/workflows/   CI: build, test, sign, publish release
```

Key decisions:

1. **Upstream as a pinned submodule plus a fork branch.** Changes to upstream files live
   in a fork branch, rebased per upstream release. Android-only code lives outside
   upstream where possible, via upstream's module/build options.
2. **Disable desktop-only modules** through CMake options: cloud, Muse Hub/Sounds,
   updater, crash-reporter uploads, VST, and anything not buildable for Android.
3. **Audio:** new driver implementing upstream's audio driver interface on top of Oboe
   (AAudio). The synth stays upstream's FluidSynth-based one with MS Basic.
4. **Files:** Storage Access Framework for open/save. Register `.mscz`, `.mscx`,
   `.musicxml`, `.mxl`, and `.mid` intents so files open from other apps.
5. **Touch UI (Phase 1 scope):**
   - Pinch zoom, two-finger pan, tap to select, long-press in place of right-click.
   - Larger hit targets. Palettes, Inspector, Mixer, and Instruments as collapsible
     side drawers.
   - On-screen note-input toolbar (durations, accidentals, rests, voices, undo/redo) as
     the replacement for keyboard shortcuts. Hardware keyboards and USB/BLE MIDI keep
     working when present.
   - Menus adapted to a touch-friendly app menu.
6. **Lifecycle:** autosave on background or pause. Restore the session after the OS kills
   the process.

## 8. Phase 1 milestones

0. **Feasibility spike (throwaway):** cross-compile the pinned upstream for Android with
   desktop-only modules disabled, launch the app, and render one score. Output: list of
   blockers and a go/no-go. *This is the main project risk; everything else depends on it.*
1. **Build foundation:** reproducible build (local and CI), signed debug APK, submodule
   and fork workflow.
2. **Core editing:** open, edit, and save `.mscz` through SAF, with existing UI and basic
   touch (zoom/pan/select).
3. **Playback:** Oboe audio driver, MS Basic soundfont, transport controls.
4. **Touch UI adaptation:** drawers, note-input toolbar, long-press menus, hit targets.
5. **Formats and export:** MusicXML, MIDI, PDF, image, and audio export via the Android
   share sheet.
6. **Hardening and release:** performance on mid-range tablets, lifecycle and autosave,
   round-trip tests against desktop, GitHub Release v0.1.

## 9. Testing

- Run upstream's own unit and engraving tests in CI (host build) to catch regressions
  from fork changes.
- Round-trip tests: a corpus of `.mscz` files opened and saved on device, then diffed
  against the desktop output.
- Android instrumentation/smoke tests: launch, open, edit, save, playback.
- Manual test matrix: at least one Samsung tablet (S Pen) and one other-brand tablet.

## 10. Release

- GitHub Actions builds a signed release APK on version tags.
- The GitHub Release includes the APK, checksums, the source tag, and a changelog.
- The signing key is kept in GitHub encrypted secrets, never in the repo.

## 11. Phase 2 — stylus (outline only)

A separate design document after Phase 1. Starting points: Qt pointer/tablet events for
pen pressure, tilt, and eraser; pen-vs-finger disambiguation (palm rejection); and
handwriting-to-notation recognition. Not designed here.

## 12. Decided by the user

- Approach A (full port via Qt for Android).
- Tablets only.
- Releases on GitHub.
- Stylus comes after parity.

## 13. Calls made by Claude (please check)

- Working name "ScoreApp" (from the folder name). Final name and icon are still to be chosen.
- Android 10+, arm64-v8a only.
- No Muse Sounds, no cloud. MS Basic soundfont for playback.
- Oboe/AAudio for the audio driver.
- Submodule plus fork branch for upstream tracking.
- Feasibility spike as milestone 0, before any committed work.

## 14. Left to the builder

- Exact CMake flags and module list to disable.
- Qt/NDK version matrix, per the pinned upstream tag.
- QML structure of the touch variants.
- CI caching strategy for the Qt and upstream builds.
