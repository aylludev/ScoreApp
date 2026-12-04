// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 ScoreApp contributors

package org.scoreapp.app;

import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;

import org.qtproject.qt.android.bindings.QtActivity;

/**
 * Hands scores that other apps open with ScoreApp (VIEW intents) to native code.
 * Native code registers {@link #openDocument} once it is ready and then calls
 * {@link #nativeReady}, which delivers the intent the app was started with.
 */
public class ScoreAppActivity extends QtActivity
{
    private static final Object LOCK = new Object();
    private static boolean s_nativeReady = false;
    private static String s_pendingUri = null;

    private static native void openDocument(String uri);

    @Override
    public void onCreate(Bundle savedInstanceState)
    {
        super.onCreate(savedInstanceState);
        if (savedInstanceState == null) {
            handleIntent(getIntent());
        }
    }

    @Override
    protected void onNewIntent(Intent intent)
    {
        super.onNewIntent(intent);
        setIntent(intent);
        handleIntent(intent);
    }

    private static void handleIntent(Intent intent)
    {
        if (intent == null || !Intent.ACTION_VIEW.equals(intent.getAction())) {
            return;
        }
        Uri uri = intent.getData();
        if (uri == null) {
            return;
        }
        String uriString = uri.toString();
        synchronized (LOCK) {
            if (!s_nativeReady) {
                s_pendingUri = uriString;
                return;
            }
        }
        openDocument(uriString);
    }

    // Called from native code once openDocument is registered.
    public static void nativeReady()
    {
        String pending;
        synchronized (LOCK) {
            s_nativeReady = true;
            pending = s_pendingUri;
            s_pendingUri = null;
        }
        if (pending != null) {
            openDocument(pending);
        }
    }
}
