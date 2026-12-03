# ScoreApp — Roadmap, Milestones 1–6

**Spec:** `docs/superpowers/specs/2026-12-02-android-tablet-port-design.md`
**Evidence:** `docs/spike/m0-report.md` (milestone 0, verdict GO WITH RISKS)

Each milestone gets its own detailed implementation plan, written when the milestone starts, so it can use what the previous one learned. Milestone 1's plan exists: `2026-12-03-milestone-1-build-foundation.md`.

## Global constraints (all milestones)

- GPLv3; every release links its exact source.
- No "MuseScore" name or logo in the app identity. "Based on MuseScore" goes in About/README only.
- Android 10+ (minSdk 29), arm64-v8a, tablets ≥ 8".
- Upstream pinned to MuseScore `v4.7.7`; our changes live on fork branch `scoreapp/main`.
- Qt 6.10.2, NDK r27c, JDK 17.
- Distribution: signed APK on GitHub Releases.
- Reference device: Huawei MatePad 11 (DBY-W09, Android 12). Add a second, non-Huawei tablet before M6.

## Dependency order

```
M1 Build foundation ──► M2 Files (SAF) ──► M4 Touch UI ──► M6 Hardening + v0.1
          │                                      ▲
          └──────────► M3 Audio ─────────────────┘
          └──────────► M5 Identity & branding ───┘ (can run any time after M1)
```

## M1 — Build foundation (≈1 week)

**Goal:** turn the spike into a reproducible, reviewable base.
**Deliverables:** GitHub fork with branch `scoreapp/main` (spike patches, cleaned); a real cloud stub service instead of null guards; Android logging via the Muse logger (no stdio hack); a configurable app id/name; release signing from env; stripped APK; host and device smoke tests; CI that builds the APK on every push and publishes a draft release on tags.
**Done when:** a clean checkout builds a signed, stripped APK with one script; the smoke tests pass on the MatePad; CI is green.

## M2 — Files: open, save, share (≈1–1.5 weeks)

**Goal:** a user can open, save and share scores like any Android app.
**Deliverables:** Storage Access Framework (SAF) open/save for `content://` URIs; open from other apps via intents (`.mscz`, `.mscx`, `.mxl`, `.musicxml`, `.mid`); recent files with persisted URI permissions; export through the Android share sheet; a visible error when saving fails (today a failed save is silent).
**Done when:** a score round-trips in both directions (tablet → desktop MuseScore → tablet) with no diff; opening a `.mscz` from the Files app works.
**Spike facts:** the save picker already opens (Qt uses SAF). The write fails because MuseScore treats the URI as a path (`saveProject [3]`, 0-byte file). Launch-argument open does nothing.

## M3 — Audio playback (≈1–1.5 weeks)

**Goal:** playback with the bundled MS Basic soundfont.
**Deliverables:** an Oboe/AAudio `IAudioDriver`; soundfont extraction from APK assets to the files dir on first run (native file APIs can't read `assets:/`); pause audio when the app goes to background; a latency measurement.
**Done when:** a demo score plays with correct tempo, dynamics and repeats; no underruns at 1024 frames on the MatePad.
**Spike facts:** the engine runs on `NullAudioDriver`. `IAudioDriver` has 12 methods. FluidSynth ships `fluid_oboe.cpp` as a reference.

## M4 — Touch UI (≈3–6 weeks, the largest milestone)

**Goal:** the desktop UI becomes comfortable with fingers. Stylus comes later and is out of scope here.
**Deliverables:** pinch zoom and two-finger pan on the score; long-press instead of right-click; hit targets ≥ 48dp; palettes, properties, mixer and instruments as collapsible drawers; dialogs that fit in portrait (New Score is clipped today); a fixed home page button overlap; an on-screen note-input bar that needs no keyboard (Ctrl shortcuts can't be relied on).
**Done when:** a scripted walkthrough (new score → enter 2 measures → add dynamics → undo → save) can be done by touch alone, in landscape and portrait.

## M5 — Identity and Muse Group cleanup (≈1 week)

**Goal:** a distinct, legally clean product.
**Deliverables:** final app name, app id and icon (needs the user's decision); removal of MuseSounds and MuseHub promos, "Save to the cloud", "My online scores", "Publish online" and Learn videos; About page with GPL text and MuseScore attribution.
**Done when:** a search of the UI strings and the APK finds no Muse Group branding outside the attribution.

## M6 — Hardening and v0.1 release (≈1–2 weeks)

**Goal:** the first public APK.
**Deliverables:** autosave on pause and restore after process death; memory measured on large scores (spike: ~477 MB PSS for a tiny score) with fixes if needed; tests on a second tablet; a changelog; GitHub Release v0.1.
**Done when:** the release checklist in the M6 plan passes on both tablets.

## Total estimate

About 9–14 weeks of focused work. M4 dominates the uncertainty.

## Open decisions for the user (not blocking M1)

1. Final app name and icon (needed by M5).
2. A second test tablet, ideally Samsung with S Pen (needed by M6, and later for the stylus phase).
