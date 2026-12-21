# Soft keyboard on the score canvas: open issue

Typing text on the score (title, staff text, lyrics) does not work on Android. Text fields in the QML UI work since `fix/android-soft-keyboard`. Device: Huawei MatePad (Android 12), Gboard, Qt 6.10.2.

## Symptom

With the attempt in `canvas-ime-attempt.diff` applied, double-tapping the title opens the keyboard. Backspace and Enter work because they arrive as key events. Letters are lost, and Gboard keeps them in its own composing buffer (its suggestion bar shows `nghjab`). Without that diff, the keyboard does not open at all.

## What the logs show

The Qt input method trace (`qt.qpa.input.methods`, forwarded to logcat) shows where the two flows split:

| Step | Search field (works) | Score canvas (fails) |
|---|---|---|
| Qt resets, then shows the keyboard | yes | yes, with the attempt applied |
| Android restarts input (`startInputReason = 4`) | yes | yes |
| Android asks Qt's `QtEditText` for a new connection (`@@@ GETEX`) | yes | **never** |
| Gboard reads the text and commits (`GETB`, `COMMIT "A"`) | yes | **never** |

In the canvas case Android restarts input but never calls `QtEditText.onCreateInputConnection`, so Gboard has no connection to Qt. Not established: which Android view holds focus at that moment. Suspect: the view the score is drawn on, rather than `QtEditText`.

## Ruled out

- **`QInputMethod::update()`:** a no-op in `QAndroidInputContext` (a `#warning TODO` in the Qt source).
- **Focus object:** it is the `NotationPaintView`, with `ItemAcceptsInputMethod` set.
- **Unanswered input method queries:** answering them (cursor, surrounding text, anchor, selection, read-only) did not help.
- **Show/restart order:** calling `QInputMethod::reset()` before `show()` fixed the order and removed the "inactive InputConnection" warnings, but letters were still lost.

## Next steps

- Log which Android view has focus when text editing starts. Compare it with the search field case, for example with `adb shell dumpsys window` and `dumpsys input_method` (`mServedView`).
- Read `QtWindow` / `QtInputDelegate.setFocusedView` in Qt 6.10.2 to see how each Qt window gets its own `QtEditText`, and whether the canvas lives in a different window.
- Diagnostics recipe: forward `qt.qpa.input.methods` through a chained `qInstallMessageHandler`. MuseScore's logger drops Qt debug messages unless the global log level is Debug.
