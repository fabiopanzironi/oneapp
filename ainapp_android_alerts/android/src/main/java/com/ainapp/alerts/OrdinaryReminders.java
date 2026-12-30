package com.ainapp.alerts;

import android.app.*;
import android.content.*;
import android.os.Build;
import android.util.Log;
import org.json.*;
import java.util.Iterator;
import java.util.Calendar;
import java.util.Locale;

/** One native wake-up timer for the next ordinary reminder, independent of alarm audio. */
final class OrdinaryReminders {
    static final String ACTION = "com.ainapp.alerts.REMINDER";
    private static final String TAG = "AinappReminders";
    private static final String ARMED = "ordinary_armed_v4";
    private static final long NEW_GRACE = 2 * 60 * 1000L;
    private static final long MAX_LATE = 24 * 60 * 60 * 1000L;

    private static PendingIntent timer(Context c) {
        return PendingIntent.getBroadcast(c, 29,
            new Intent(c, AlarmReceiver.class).setAction(ACTION),
            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }
    private static String stamp(JSONObject j) {
        return j.optInt("year") + "/" + j.optInt("month") + "/" + j.optInt("day")
            + " " + j.optInt("hour") + ":" + j.optInt("minute");
    }
    static boolean sameSchedule(JSONObject a, JSONObject b) {
        return a != null && b != null && !a.optBoolean("alarm") && !b.optBoolean("alarm")
            && stamp(a).equals(stamp(b));
    }
    static void reconcile(Context c, JSONObject old, JSONObject jobs) throws JSONException {
        JSONObject previous = Alerts.object(c, ARMED), armed = new JSONObject();
        JSONObject fired = Alerts.object(c, "fired");
        long now = System.currentTimeMillis();
        // Cancel legacy per-item ordinary timers; never cancel a true alarm here.
        for (Iterator<String> it = old.keys(); it.hasNext();) {
            String key = it.next();
            if (!old.getJSONObject(key).optBoolean("alarm"))
                Alerts.cancelTrigger(c, Integer.parseInt(key));
        }
        for (Iterator<String> it = jobs.keys(); it.hasNext();) {
            String key = it.next();
            JSONObject j = jobs.getJSONObject(key);
            if (j.optBoolean("alarm") || fired.has(key)) continue;
            long at = Alerts.wall(j).getTimeInMillis();
            boolean previouslyArmed = stamp(j).equals(previous.optString(key));
            if (at >= now - NEW_GRACE || (previouslyArmed && at >= now - MAX_LATE))
                armed.put(key, stamp(j));
        }
        Alerts.save(c, ARMED, armed);
        dispatchAndSchedule(c);
    }
    private static boolean canPost(NotificationManager nm) {
        if (Build.VERSION.SDK_INT >= 24 && !nm.areNotificationsEnabled()) return false;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = nm.getNotificationChannel(Alerts.NORMAL);
            return channel != null && channel.getImportance() != NotificationManager.IMPORTANCE_NONE;
        }
        return true;
    }
    // Relative dates are rendered at delivery, not when the activity is saved.
    // Old jobs and non-advance notices keep their original body.
    private static boolean sameDay(Calendar a, Calendar b) {
        return a.get(Calendar.YEAR) == b.get(Calendar.YEAR)
            && a.get(Calendar.DAY_OF_YEAR) == b.get(Calendar.DAY_OF_YEAR);
    }
    private static String displayBody(JSONObject job, long now) {
        JSONObject data = job.optJSONObject("advanceDue");
        if (data == null) return job.optString("body");
        Calendar due = Alerts.wall(data);
        Calendar today = Calendar.getInstance();
        today.setTimeInMillis(now);
        Calendar tomorrow = (Calendar) today.clone();
        tomorrow.add(Calendar.DAY_OF_YEAR, 1);
        String prefix = sameDay(due, tomorrow) ? "Scade domani,"
            : sameDay(due, today) ? "Scade oggi,"
            : due.before(today) ? "Scaduta il" : "Scade il";
        return String.format(Locale.ROOT, "%s %02d/%02d/%04d %02d:%02d",
            prefix, due.get(Calendar.DAY_OF_MONTH), due.get(Calendar.MONTH) + 1,
            due.get(Calendar.YEAR), due.get(Calendar.HOUR_OF_DAY), due.get(Calendar.MINUTE));
    }
    private static Notification buildReminder(Context c, String title, String body,
            long at, boolean alertOnce) {
        Notification.Builder b = Alerts.builder(c, Alerts.NORMAL);
        b.setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title).setContentText(body)
            .setStyle(new Notification.BigTextStyle().bigText(body))
            .setContentIntent(Alerts.open(c)).setAutoCancel(true)
            .setOnlyAlertOnce(alertOnce).setCategory(Notification.CATEGORY_REMINDER)
            .setPriority(Notification.PRIORITY_HIGH)
            .setWhen(at).setShowWhen(true);
        if (Build.VERSION.SDK_INT < 26)
            b.setVibrate(new long[]{0,300,150,300});
        return b.build();
    }
    private static void logChannel(NotificationManager nm) {
        try {
            if (Build.VERSION.SDK_INT >= 26) {
                NotificationChannel channel = nm.getNotificationChannel(Alerts.NORMAL);
                if (channel != null) Log.i(TAG, "Channel=" + channel.getId()
                    + " importance=" + channel.getImportance()
                    + " vibration=" + channel.shouldVibrate()
                    + " sound=" + (channel.getSound() != null)
                    + " interruptionFilter=" + nm.getCurrentInterruptionFilter());
            }
        } catch (RuntimeException e) {
            Log.w(TAG, "Channel diagnostics unavailable", e);
        }
    }
    // Explicit, user-triggered test using the identical notification renderer.
    // The test does not modify activity jobs, timers, fired IDs or alarm state.
    static void testNotification(Context c) {
        Alerts.channels(c);
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        if (!canPost(nm)) throw new IllegalStateException("Notifiche Android non consentite");
        logChannel(nm);
        nm.notify("ainapp_test", 1, buildReminder(c, "Ainapp: prova notifica",
            "Verifica il banner e la vibrazione, senza suoneria.",
            System.currentTimeMillis(), false));
        Log.i(TAG, "Test notification posted");
    }
    static void onWake(Context c) {
        try { dispatchAndSchedule(c); }
        catch (Exception e) { Log.e(TAG, "Ordinary scheduler failure", e); }
    }
    private static void dispatchAndSchedule(Context c) throws JSONException {
        Alerts.channels(c);
        JSONObject jobs = Alerts.object(c, "jobs"), armed = Alerts.object(c, ARMED);
        JSONObject fired = Alerts.object(c, "fired");
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        long now = System.currentTimeMillis(), next = Long.MAX_VALUE;
        boolean postAllowed = canPost(nm);
        for (Iterator<String> it = armed.keys(); it.hasNext();) {
            String key = it.next();
            JSONObject j = jobs.optJSONObject(key);
            if (j == null || j.optBoolean("alarm") || fired.has(key)
                    || !stamp(j).equals(armed.optString(key))) {
                it.remove(); continue;
            }
            long at = Alerts.wall(j).getTimeInMillis();
            if (at > now) { next = Math.min(next, at); continue; }
            if (at < now - MAX_LATE) { it.remove(); continue; }
            if (!postAllowed) {
                Log.w(TAG, "Notification blocked; retained id=" + key);
                continue;
            }
            try {
                logChannel(nm);
                nm.notify("ainapp", Integer.parseInt(key), buildReminder(c,
                    j.optString("title"), displayBody(j, now), at, true));
                Alerts.recordNotification(c,j,false,displayBody(j,now));
                // Only acknowledge after posting; the same ID replaces any interrupted retry.
                fired.put(key, true);
                Alerts.save(c, "fired", fired);
                it.remove();
                Log.i(TAG, "Posted id=" + key + " delayMs=" + (now - at));
            } catch (RuntimeException e) {
                Log.w(TAG, "Post failed; will retry id=" + key, e);
                next = Math.min(next, now + 60_000L);
            }
        }
        Alerts.save(c, ARMED, armed);
        AlarmManager am = c.getSystemService(AlarmManager.class);
        if (next == Long.MAX_VALUE) { am.cancel(timer(c)); return; }
        try {
            if (Alerts.exact(c)) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, timer(c));
                Log.i(TAG, "Next exact ordinary wake-up at=" + next);
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, timer(c));
                Log.w(TAG, "Exact permission missing; inexact ordinary wake-up at=" + next);
            }
        } catch (SecurityException e) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, timer(c));
            Log.w(TAG, "Exact permission changed; inexact fallback", e);
        }
    }
}
