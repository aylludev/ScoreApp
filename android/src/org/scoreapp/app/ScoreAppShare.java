// SPDX-License-Identifier: GPL-3.0-only
// Copyright (C) 2026 ScoreApp contributors

package org.scoreapp.app;

import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.util.Log;

import androidx.core.content.FileProvider;

import java.io.File;

/** Opens the Android share sheet for a file in the app's files dir. */
public class ScoreAppShare
{
    private static final String TAG = "mscore";

    public static boolean share(Context context, String path, String mime)
    {
        try {
            // Qt's FileProvider (<package>.qtprovider) already serves the files dir.
            Uri uri = FileProvider.getUriForFile(context, context.getPackageName() + ".qtprovider", new File(path));

            Intent send = new Intent(Intent.ACTION_SEND);
            send.setType(mime);
            send.putExtra(Intent.EXTRA_STREAM, uri);
            send.setClipData(ClipData.newRawUri("", uri));
            send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);

            Intent chooser = Intent.createChooser(send, null);
            chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
            context.startActivity(chooser);
            return true;
        } catch (IllegalArgumentException | ActivityNotFoundException e) {
            Log.e(TAG, "share failed for " + path, e);
            return false;
        }
    }
}
