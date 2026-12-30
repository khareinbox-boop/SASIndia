package org.sasindia.app;

import android.content.Context;

import com.google.firebase.FirebaseApp;
import com.google.firebase.messaging.FirebaseMessaging;

/** Remembers that an admin is signed in and turns new case alerts on and off.
 *  Passwords are never seen or stored here; the website's own cookie holds the login. */
final class AdminSession {

    static final String TOPIC = "new-cases";

    private AdminSession() { }

    static boolean isLoggedIn(Context c) {
        return c.getSharedPreferences("admin", Context.MODE_PRIVATE).getBoolean("in", false);
    }

    static void setLoggedIn(Context c, boolean in) {
        c.getSharedPreferences("admin", Context.MODE_PRIVATE).edit().putBoolean("in", in).apply();
    }

    /** False until google-services.json has been added to the project. */
    static boolean alertsAvailable(Context c) {
        return !FirebaseApp.getApps(c).isEmpty();
    }

    static void startAlerts(Context c) {
        if (!alertsAvailable(c)) return;
        FirebaseMessaging.getInstance().setAutoInitEnabled(true);
        FirebaseMessaging.getInstance().subscribeToTopic(TOPIC);
    }

    static void stopAlerts(Context c) {
        if (!alertsAvailable(c)) return;
        FirebaseMessaging.getInstance().unsubscribeFromTopic(TOPIC);
        FirebaseMessaging.getInstance().setAutoInitEnabled(false);
    }
}
