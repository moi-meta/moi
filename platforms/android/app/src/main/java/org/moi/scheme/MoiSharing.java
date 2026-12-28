package org.moi.scheme;

import android.content.Intent;
import android.os.Build;

final class MoiSharing {
    private static final int SHARE_TEXT = 0x4d51;
    private final MoiActivity host;
    private int request = SHARE_TEXT;

    MoiSharing(MoiActivity host) { this.host = host; }

    int open(String title, String text) {
        if (!sharing.compareAndSet(false, true)) return 4;
        host.runOnUiThread(() -> openShare(title, text));
        return 1;
    }

    boolean receive(int requestCode, int resultCode) {
        if (requestCode != request || !sharing.get()) return false;
        // The chooser can report RESULT_CANCELED even for a selection.
        android.content.BroadcastReceiver current = selection;
        host.getWindow().getDecorView().postDelayed(() -> {
            if (current != null && current == selection)
                finishShare(resultCode == android.app.Activity.RESULT_OK ? 1 : 2);
        }, 250);
        return true;
    }

    private final java.util.concurrent.atomic.AtomicBoolean sharing = new java.util.concurrent.atomic.AtomicBoolean();
    private android.content.BroadcastReceiver selection;
    private android.app.PendingIntent selected;

    void finishShare(int result) {
        if (selection != null) host.unregisterReceiver(selection);
        if (selected != null) selected.cancel();
        selection = null;
        selected = null;
        if (sharing.getAndSet(false) && !host.isDestroyed() && result >= 0) MoiActivity.shareResult(result);
    }

    private void openShare(String title, String text) {
        if (host.isFinishing() || host.isDestroyed()) { finishShare(0); return; }
        Intent send = new Intent(Intent.ACTION_SEND).setType("text/plain")
            .putExtra(Intent.EXTRA_SUBJECT, title).putExtra(Intent.EXTRA_TEXT, text);
        // Only learn that the user chose something. No receiving app identity is needed.
        String action = host.getPackageName() + ".selected." + java.util.UUID.randomUUID();
        android.content.BroadcastReceiver receiver = new android.content.BroadcastReceiver() {
            @Override public void onReceive(android.content.Context c, Intent i) {
                if (selection == this && action.equals(i.getAction())) finishShare(1);
            }
        };
        try {
            android.content.IntentFilter filter = new android.content.IntentFilter(action);
            if (Build.VERSION.SDK_INT >= 33) host.registerReceiver(receiver, filter, android.content.Context.RECEIVER_NOT_EXPORTED);
            else host.registerReceiver(receiver, filter);
            selection = receiver;
            selected = android.app.PendingIntent.getBroadcast(host, 0,
                new Intent(action).setPackage(host.getPackageName()),
                android.app.PendingIntent.FLAG_IMMUTABLE | android.app.PendingIntent.FLAG_ONE_SHOT);
            // A chooser result can arrive after selection and the next open.
            request = request == SHARE_TEXT + 14 ? SHARE_TEXT : request + 1;
            host.startActivityForResult(Intent.createChooser(send, title, selected.getIntentSender()), request);
        } catch (RuntimeException unavailable) { finishShare(0); }
    }
}
