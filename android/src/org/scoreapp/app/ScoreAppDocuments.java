// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 ScoreApp contributors

package org.scoreapp.app;

import android.content.ContentResolver;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.util.Log;

import java.io.FileOutputStream;
import java.io.IOException;
import java.io.OutputStream;

/** Storage Access Framework helpers for documents ScoreApp edits through a working copy. */
public class ScoreAppDocuments
{
    private static final String TAG = "mscore";

    /**
     * Replaces the document's content. The stream is closed here, so providers that
     * upload on close (cloud drives) see the whole file; any failure returns false.
     */
    public static boolean write(Context context, String uriString, byte[] data)
    {
        ContentResolver resolver = context.getContentResolver();
        OutputStream out = null;
        try {
            out = resolver.openOutputStream(Uri.parse(uriString), "wt");
            if (out == null) {
                Log.e(TAG, "no output stream for " + uriString);
                return false;
            }
            out.write(data);
            out.flush();
            if (out instanceof FileOutputStream) {
                ((FileOutputStream) out).getFD().sync();
            }
            out.close();
            out = null;
            return true;
        } catch (IOException | SecurityException | IllegalArgumentException e) {
            Log.e(TAG, "cannot write " + uriString, e);
            return false;
        } finally {
            if (out != null) {
                try {
                    out.close();
                } catch (IOException ignored) {
                }
            }
        }
    }

    /**
     * Keeps access to a document across restarts. Asks for read and write; documents
     * that grant only read (many "Open with" senders) keep read access.
     */
    public static void persist(Context context, String uriString)
    {
        ContentResolver resolver = context.getContentResolver();
        Uri uri = Uri.parse(uriString);
        try {
            resolver.takePersistableUriPermission(uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION | Intent.FLAG_GRANT_WRITE_URI_PERMISSION);
            return;
        } catch (SecurityException e) {
            Log.w(TAG, "no persistable read+write grant for " + uriString);
        }
        try {
            resolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION);
        } catch (SecurityException e) {
            Log.w(TAG, "no persistable grant for " + uriString);
        }
    }
}
