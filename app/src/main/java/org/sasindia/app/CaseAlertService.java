package org.sasindia.app;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.Intent;
import android.os.Build;

import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;

/** Shows the "new case" alert. The wording is fixed here, so no case details are ever
 *  sent through the notification service or shown on a lock screen. */
public class CaseAlertService extends FirebaseMessagingService {

    private static final String CHANNEL = "new_cases";

    @Override
    public void onMessageReceived(RemoteMessage message) {
        if (!AdminSession.isLoggedIn(this)) return;

        NotificationManager nm = getSystemService(NotificationManager.class);
        Notification.Builder b;
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(new NotificationChannel(CHANNEL, "New cases",
                    NotificationManager.IMPORTANCE_HIGH));
            b = new Notification.Builder(this, CHANNEL);
        } else {
            b = new Notification.Builder(this)
                    .setPriority(Notification.PRIORITY_HIGH)
                    .setDefaults(Notification.DEFAULT_ALL);
        }

        Intent open = new Intent(this, MainActivity.class)
                .putExtra("type", "new_case")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        PendingIntent tap = PendingIntent.getActivity(this, 0, open,
                PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);

        nm.notify((int) System.currentTimeMillis(), b
                .setSmallIcon(R.drawable.ic_report)
                .setColor(getColor(R.color.navy))
                .setContentTitle("New case registered")
                .setContentText("Open the admin panel to view it.")
                .setContentIntent(tap)
                .setAutoCancel(true)
                .build());
    }
}
