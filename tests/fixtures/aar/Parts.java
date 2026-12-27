package demo.components;

import android.app.Activity;
import android.content.BroadcastReceiver;
import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import android.util.Log;

public final class Parts {
    public static final class Data extends ContentProvider {
        public boolean onCreate() { return true; }
        public String getType(Uri uri) { return "text/plain"; }
        public Cursor query(Uri u, String[] p, String s, String[] a, String o) { return null; }
        public Uri insert(Uri u, ContentValues v) { return null; }
        public int delete(Uri u, String s, String[] a) { return 0; }
        public int update(Uri u, ContentValues v, String s, String[] a) { return 0; }
    }

    public static final class Ping extends BroadcastReceiver {
        public void onReceive(Context context, Intent intent) {
            Log.i("Bridge", "PASS private receiver");
        }
    }

    public static final class Label extends Activity {
        protected void onCreate(Bundle state) {
            super.onCreate(state);
            if (!"Bridge label".contentEquals(getTitle())) throw new AssertionError("library label");
            Log.i("Bridge", "PASS activity and label");
            finish();
        }
    }

    // Only the AAR's consumer rules retain this class and method.
    public static final class Kept {
        public void vendorEntryPoint() {}
    }

    public static final class Unused {
        public String payload() { return "unreachable vendor payload"; }
    }
}
