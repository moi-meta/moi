package demo.bridge;

import android.app.Activity;
import android.app.Application;
import android.content.Intent;
import android.net.Uri;
import android.os.Bundle;
import android.os.Looper;
import android.util.Log;
import demo.components.Parts;
import java.io.InputStream;

public final class Startup implements Application.ActivityLifecycleCallbacks {
    public static void initialize(Application app) {
        if (Looper.myLooper() != Looper.getMainLooper()) throw new AssertionError("wrong thread");
        Uri uri = Uri.parse("content://" + app.getPackageName() + ".components/item");
        if (!"text/plain".equals(app.getContentResolver().getType(uri))) throw new AssertionError("provider");
        try (InputStream input = app.getResources().openRawResource(org.moi.scheme.R.raw.sample_bridge_token)) {
            if (input.read() != 'b') throw new AssertionError("raw resource");
        } catch (java.io.IOException e) {
            throw new AssertionError(e);
        }
        Log.i("Bridge", "PASS provider and initializer");
        app.registerActivityLifecycleCallbacks(new Startup());
    }

    public void onActivityResumed(Activity activity) {
        activity.getApplication().unregisterActivityLifecycleCallbacks(this);
        activity.getWindow().getDecorView().post(() -> {
            activity.sendBroadcast(new Intent(activity, Parts.Ping.class));
            activity.startActivity(new Intent(activity, Parts.Label.class));
        });
    }

    public void onActivityCreated(Activity a, Bundle b) {}
    public void onActivityStarted(Activity a) {}
    public void onActivityPaused(Activity a) {}
    public void onActivityStopped(Activity a) {}
    public void onActivitySaveInstanceState(Activity a, Bundle b) {}
    public void onActivityDestroyed(Activity a) {}
}
