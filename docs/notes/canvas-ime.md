# Soft keyboard on the score canvas

Typing text on the score (title, staff text, lyrics) works on Android since `fix/canvas-ime` (fork commit `60399881`). Device: Huawei MatePad (Android 12), Gboard, Qt 6.10.2.

## Root cause

Qt's Android input context (`qandroidinputcontext.cpp`) starts every keyboard callback (`getExtractedText`, `commitText`, `setComposingText`, ...) with `hasValidFocusObject()`. It returns false unless the focus object has an `inputMethodHints` property. QML text items have one; `NotationPaintView` did not. Every callback returned early, before its `qt.qpa.input.methods` log line, so the keyboard got no text back and kept the letters in its own buffer. Backspace and Enter worked because they arrive as key events.

The earlier suspicion, that the `TextStylePopup` window took the keyboard focus, was wrong: `adb shell dumpsys activity top` showed the main window's `QtEditText` focused.

## Fix

In `AbstractNotationPaintView` and `NotationViewInputController`, Android only:

- The view sets a dynamic `inputMethodHints` property.
- When text editing starts, it resets and shows the input method. When editing ends, it hides it.
- The controller answers the cursor, anchor, surrounding text, selection and read-only queries, and turns keyboard replacement ranges into Backspace and Delete.
- Element popups are not opened while text editing is active.

## Why popups stay closed while typing

Each MuseScore popup is a separate top-level window. Qt creates its EGL surface the first time it renders, and this needs the Android UI thread. If the UI thread is blocked in a keyboard callback at that moment (`QAndroidInputContext::runOnQtThread()`), Qt aborts:

```
Failed to acquire deadlock protector for 'QAndroidPlatformOpenGLWindow::eglSurface()' while already locked by 'QAndroidInputContext::runOnQtThread()'.
```

The text style popup opens when editing starts, the same moment the keyboard connects, so it crashed every time. Qt 6.11 still has this `qFatal`. qtbase `dev` rewrites the surface lifecycle ("Android: rewrite surface lifecycle for single-thread ownership").

## Known limits

- The text style bar (bold, italic, size) is not available while typing on Android. Use the Properties panel.
- Any other window that renders for the first time while the keyboard is active can still hit the same abort, for example a context menu opened during typing.
- Long-term fix: draw popups inside the main window on Android, or move to a Qt version with the new surface lifecycle.

## Diagnostics recipe

- `adb shell dumpsys activity top`: which `QtEditText` has focus (`F` flag) in each `QtWindow`.
- Forward `qt.qpa.input.methods` and `qt.qpa.window` through a chained `qInstallMessageHandler`. MuseScore's logger drops Qt debug messages unless the global log level is Debug.
