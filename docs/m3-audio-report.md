# Milestone 3: Audio Playback — Report

Device: Huawei MatePad (DBY-W09, Android 12 / SDK 31, arm64-v8a). Build: `scoreapp/main` with M3 commits, RelWithDebInfo, debuggable dev APK signed with the local debug key.

## What works

| Flow | Result |
|------|--------|
| Bundled soundfont | `MS Basic.sf3` is copied to `files/sound/` (51 278 610 B, the same size as the asset) and FluidSynth loads it. Before M3: `Failed parse SoundFont presets for assets:/share/sound/MS Basic.sf3`. |
| Truncated soundfont (1 000 B) | Detected by its size on the next launch, copied again in full, loaded with no parse error. |
| Audio driver | `Opened audio driver: AAudio`, replacing `Null`. |
| Listening check (user) | A 4/4 score at quarter = 60 with **p** → **f** and a repeat plays at an even tempo, with audible dynamics, and the repeat is taken. |
| App sent to background while playing | The stream stops (`audio_flinger` track `Active no`, state `S`) and playback pauses. On return, it stays silent until Play is pressed. |

## Measurements

| Metric | Value |
|---|---|
| Stream | 44 100 Hz (the requested rate was granted, no resampling reported), float, stereo, low latency, shared |
| Frames per data callback | 1 024 (23.2 ms) |
| `framesPerBurst` | 590 (13.4 ms) |
| `AAudioStream_getBufferSizeInFrames` | 1 772 (**40.2 ms**) |
| Track latency reported by `audio_flinger` | 122–126 ms (end to end, including the HAL) |
| Underruns over a 64 s playback | **0** (`audio_flinger` track `Underruns` column, read before and after) |

The xrun count from `AAudioStream_getXRunCount` is logged only when the stream closes, which did not happen during the test. The `audio_flinger` underrun counter for our track was used instead. No buffer change was needed at 1 024 frames.

## How it works

- `AndroidSoundFontInstaller` (`src/framework/audio/main/internal/platform/android/`) copies `assets:/share/sound/*` to `AppDataLocation/sound`. It copies only files that are missing or whose size differs, writing `<name>.part` and then renaming it. `AudioConfiguration::soundFontDirectories()` uses that directory on Android. If the install fails, it falls back to `appDataPath()` and logs an error.
- `AAudioDriver` (`src/framework/audio/driver/platform/android/`) opens the stream with the NDK AAudio API. Its data callback only calls the engine callback.
  - A worker thread reopens the stream on `AAUDIO_ERROR_DISCONNECTED`, guarded by the same mutex as `close()`, so it never reopens after a close.
  - On `Qt::ApplicationSuspended` the stream is stopped, and on `ApplicationActive` it is started again.
- `PlaybackController` pauses playback on `ApplicationSuspended`. Without this, playback froze mid-score while the stream was stopped and resumed on its own when the app returned.
- `deploy-android.sh` now builds a debuggable APK (`SCOREAPP_DEBUGGABLE=1`), so device tests can use `adb shell run-as`. `package-release.sh` refuses to sign a debuggable APK.

## Known limits

- **Headphones / Bluetooth disconnect: unverified.** No headphones or Bluetooth speaker were available. The reopen code is in place, but it has not been seen to run.
- If the stream comes back with a different spec after a reopen (sample rate, frames), the engine is not told. It is only logged with LOGW. The reopen requests the rate the engine already uses, to make this unlikely.
- A failed reopen sets the driver to not opened and logs it. `AudioDriverController` is not notified.
- On Android versions before 12, AAudio may deliver an error callback after the stream is closed. The driver filters stale streams but cannot fully rule this out. The test device runs Android 12.
- The soundfont copies keep the asset's read-only mode (`r--r--r--`). Replacing a file works because the old file is removed before the rename.
- The stream runs whenever the app is in the foreground, even when nothing plays (upstream engine behaviour).

## Device testing notes

- After a reboot, the MatePad's logcat buffer is 256 KiB. Other apps fill it within seconds and the app's startup logs are lost. Run `adb logcat -G 16M` before `scripts/smoke-device.sh`.
- Each `adb install` shows a Huawei "install from PC tools" confirmation that must be accepted on the tablet. If the incremental install times out, use `adb install -r --no-incremental`.
- Release and dev APKs are signed with different keys. Switching between them needs `adb uninstall`, which deletes the app's data.
