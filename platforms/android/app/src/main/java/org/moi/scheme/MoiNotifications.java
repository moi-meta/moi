package org.moi.scheme;

import android.content.Intent;
import android.os.Build;

final class MoiNotifications {
    static int action(MoiActivity host, int op, int id, String a, String b) {
        android.app.NotificationManager manager = host.getSystemService(android.app.NotificationManager.class);
        if (manager == null) return 0;
        if (op == 4) {
            manager.cancel("moi", id);
            return 1;
        }
        String channel = "moi.alerts";
        if (Build.VERSION.SDK_INT >= 33 && host.checkSelfPermission("android.permission.POST_NOTIFICATIONS")
                != android.content.pm.PackageManager.PERMISSION_GRANTED) {
            return op == 1 ? 3 : 2;
        }
        android.app.NotificationChannel current = manager.getNotificationChannel(channel);
        if (!manager.areNotificationsEnabled() ||
                (current != null && current.getImportance() == android.app.NotificationManager.IMPORTANCE_NONE))
            return 2;
        if (op == 1) return 1;
        if (op == 3) {
            if (current == null)
                manager.createNotificationChannel(new android.app.NotificationChannel(
                    channel, "Notifications", android.app.NotificationManager.IMPORTANCE_DEFAULT));
            Intent open = new Intent(host, MoiActivity.class)
                    .addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
            android.app.PendingIntent tap = android.app.PendingIntent.getActivity(host, id, open,
                    android.app.PendingIntent.FLAG_IMMUTABLE | android.app.PendingIntent.FLAG_UPDATE_CURRENT);
            try {
                manager.notify("moi", id, new android.app.Notification.Builder(host, channel)
                    .setSmallIcon(host.getApplicationInfo().icon).setContentTitle(a).setContentText(b)
                    .setStyle(new android.app.Notification.BigTextStyle().bigText(b))
                    .setContentIntent(tap).setAutoCancel(true).build());
                return 1;
            } catch (SecurityException denied) { return 2; }
        }
        return 0;
    }
}
