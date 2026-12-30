package com.ainapp.alerts;

import android.app.*;
import android.content.*;
import android.media.AudioAttributes;
import android.os.Build;
import android.util.Log;
import org.json.*;
import java.util.*;

final class Alerts {
    static final String NORMAL = "ainapp_scadenze_v4", ALARM = "ainapp_sveglie_v3";
    static final int RING_ID = 102; // separate notification tag/ID space
    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("ainapp_native_alerts", 0); }
    static final String LOCKSCREEN_DETAILS = "lockscreen_details";
    static int durationSeconds(Context c) { return Math.max(3, Math.min(30, prefs(c).getInt("duration_seconds", 3))); }
    static void setDurationSeconds(Context c, int value) {
        if (!prefs(c).edit().putInt("duration_seconds", Math.max(3, Math.min(30, value))).commit())
            throw new IllegalStateException("Cannot save alarm duration");
    }
    static synchronized JSONArray readHistory(Context c) {
        final JSONArray rows=history(c);
        if (!prefs(c).getBoolean("history_migrated",false) && Build.VERSION.SDK_INT>=23) {
            try {
                NotificationManager nm=c.getSystemService(NotificationManager.class);
                for(android.service.notification.StatusBarNotification active:nm.getActiveNotifications()){
                    if(!"ainapp".equals(active.getTag()))continue;
                    boolean exists=false;
                    for(int i=0;i<rows.length();i++)if(rows.getJSONObject(i).optInt("id")==active.getId())exists=true;
                    if(exists)continue;
                    JSONObject event=new JSONObject();
                    event.put("key",java.util.UUID.randomUUID().toString());
                    event.put("id",active.getId());
                    event.put("title",active.getNotification().extras.getCharSequence(Notification.EXTRA_TITLE,"Ainapp").toString());
                    event.put("body",active.getNotification().extras.getCharSequence(Notification.EXTRA_TEXT,"").toString());
                    event.put("at",active.getPostTime());
                    event.put("alarm",false);
                    event.put("seen",false);
                    rows.put(event);
                }
                prefs(c).edit().putString("notification_history",rows.toString()).putBoolean("history_migrated",true).commit();
            } catch(Exception e){Log.e("AinappAlerts","Cannot migrate existing notifications",e);}
        }
        return rows;
    }
    static synchronized JSONArray history(Context c) {
        try { return new JSONArray(prefs(c).getString("notification_history", "[]")); }
        catch (JSONException e) { return new JSONArray(); }
    }
    static synchronized void recordNotification(Context c, JSONObject job, boolean alarm, String body) {
        try {
            JSONArray old=history(c), next=new JSONArray();
            JSONObject event=new JSONObject();
            event.put("key", java.util.UUID.randomUUID().toString());
            event.put("id", job.optInt("id"));
            event.put("activityId",job.optInt("activityId"));
            event.put("title",job.optString("title"));
            event.put("body",body);
            event.put("at",System.currentTimeMillis());
            event.put("alarm",alarm);
            event.put("seen",false);
            next.put(event);
            for(int i=0;i<Math.min(old.length(),199);i++)next.put(old.optJSONObject(i));
            prefs(c).edit().putString("notification_history",next.toString()).commit();
        } catch (JSONException e) { Log.e("AinappAlerts","Cannot record notification",e); }
    }
    static synchronized void markSeen(Context c, JSONArray keys) throws JSONException {
        Set<String> selected=new HashSet<>();
        for(int i=0;i<keys.length();i++)selected.add(keys.optString(i));
        JSONArray data=history(c);
        NotificationManager nm=c.getSystemService(NotificationManager.class);
        // Only acknowledge the exact snapshot shown to the user.
        for(int i=0;i<data.length();i++){
            JSONObject row=data.getJSONObject(i);
            if(selected.contains(row.optString("key"))){
                row.put("seen",true);
                if(!row.optBoolean("alarm")){
                    boolean newerUnread=false;
                    for(int j=0;j<i;j++){
                        JSONObject newer=data.getJSONObject(j);
                        if(newer.optInt("id")==row.optInt("id")&&!newer.optBoolean("seen")&&!selected.contains(newer.optString("key")))newerUnread=true;
                    }
                    if(!newerUnread)nm.cancel("ainapp",row.optInt("id"));
                }
            }
        }
        prefs(c).edit().putString("notification_history",data.toString()).commit();
    }
    static boolean showDetailsOnLockscreen(Context c) {
        return prefs(c).getBoolean(LOCKSCREEN_DETAILS, true);
    }
    static void setDetailsOnLockscreen(Context c, boolean show) {
        if (!prefs(c).edit().putBoolean(LOCKSCREEN_DETAILS, show).commit())
            throw new IllegalStateException("Cannot save alarm privacy setting");
        if (RingingService.running && pending(c).length() > 0) {
            c.getSystemService(NotificationManager.class).notify(RING_ID, ringNotification(c));
        }
    }
    static JSONObject object(Context c, String key) {
        try { return new JSONObject(prefs(c).getString(key, "{}")); }
        catch (JSONException e) { return new JSONObject(); }
    }
    static void save(Context c, String key, JSONObject o) { prefs(c).edit().putString(key, o.toString()).commit(); }
    static JSONArray pending(Context c) {
        JSONObject p = object(c, "pending"); JSONArray a = new JSONArray();
        for (Iterator<String> it = p.keys(); it.hasNext();) a.put(p.optJSONObject(it.next()));
        return a;
    }
    static boolean exact(Context c) {
        return Build.VERSION.SDK_INT < 31 || c.getSystemService(AlarmManager.class).canScheduleExactAlarms();
    }
    static void channels(Context c) {
        if (Build.VERSION.SDK_INT < 26) return;
        NotificationManager nm = c.getSystemService(NotificationManager.class);
        // Android does not allow an app to raise the importance of an existing
        // channel. Use a new channel for the corrected presentation defaults.
        if (nm.getNotificationChannel(NORMAL) == null) {
            NotificationChannel previous = nm.getNotificationChannel("ainapp_scadenze_v3");
            int importance = NotificationManager.IMPORTANCE_HIGH;
            // Do not undo a user's explicitly muted/blocked notification category.
            if (previous != null && previous.getImportance() < NotificationManager.IMPORTANCE_DEFAULT)
                importance = previous.getImportance();
            NotificationChannel normal = new NotificationChannel(NORMAL, "Notifiche di scadenza", importance);
            normal.setDescription("Promemoria e scadenze: vibrazione, senza suoneria");
            normal.setSound(null, new AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build());
            normal.setVibrationPattern(new long[]{0, 300, 150, 300});
            normal.enableVibration(previous == null || previous.shouldVibrate());
            nm.createNotificationChannel(normal);
            // Keep the old category and its historical notifications intact.
            if (previous != null) {
                previous.setName("Notifiche di scadenza (precedente)");
                nm.createNotificationChannel(previous);
            }
        }
        NotificationChannel alarm = new NotificationChannel(ALARM, "Sveglie attività", NotificationManager.IMPORTANCE_HIGH);
        alarm.setDescription("Sveglie a schermo intero con suoneria di sistema");
        // Audio is played by the foreground service, not by the notification.
        alarm.setSound(null, new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).build());
        alarm.enableVibration(false); alarm.setLockscreenVisibility(Notification.VISIBILITY_PRIVATE);
        nm.createNotificationChannel(alarm);
    }
    static Calendar wall(JSONObject j) {
        Calendar d = Calendar.getInstance(); d.clear();
        d.set(j.optInt("year"), j.optInt("month")-1, j.optInt("day"), j.optInt("hour"), j.optInt("minute"), 0);
        return d;
    }
    static PendingIntent trigger(Context c, int id) {
        return PendingIntent.getBroadcast(c, id, new Intent(c, AlarmReceiver.class).putExtra("id", id),
            PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }
    static PendingIntent open(Context c) {
        Intent launch = c.getPackageManager().getLaunchIntentForPackage(c.getPackageName());
        if (launch == null) throw new IllegalStateException("Ainapp launcher missing");
        launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        return PendingIntent.getActivity(c, 17, launch, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }
    static PendingIntent fullScreen(Context c) {
        Intent i=new Intent(c,AlarmLandingActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        return PendingIntent.getActivity(c,18,i,PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }
    static PendingIntent stop(Context c) {
        return PendingIntent.getBroadcast(c, 0, new Intent(c, AlarmReceiver.class).setAction("com.ainapp.alerts.STOP"), PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }
    static void cancelTrigger(Context c, int id) {
        c.getSystemService(AlarmManager.class).cancel(trigger(c,id));
    }
    static void schedule(Context c, JSONObject j) {
        if (!j.optBoolean("alarm")) return;
        int id = j.optInt("id");
        Calendar date = wall(j); long now = System.currentTimeMillis();
        if (j.optBoolean("daily")) {
            Calendar today = Calendar.getInstance();
            if (date.before(today)) {
                date.set(today.get(Calendar.YEAR), today.get(Calendar.MONTH), today.get(Calendar.DAY_OF_MONTH), j.optInt("hour"), j.optInt("minute"), 0);
                if (date.getTimeInMillis() <= now) date.add(Calendar.DAY_OF_YEAR, 1);
            }
        }
        long at = date.getTimeInMillis();
        if (at <= now || !exact(c)) return;
        if (!j.optBoolean("daily") && object(c,"fired").has(String.valueOf(id))) return;
        AlarmManager am = c.getSystemService(AlarmManager.class);
        try {
            am.setAlarmClock(new AlarmManager.AlarmClockInfo(at, open(c)), trigger(c,id));
        } catch (SecurityException e) { Log.w("AinappAlerts", "Alarm permission changed", e); }
    }
    static void replace(Context c, JSONArray jobs) throws JSONException {
        channels(c);
        JSONObject old = object(c,"jobs"), next = new JSONObject(), pending = object(c,"pending"), fired=object(c,"fired");
        for (int i=0;i<jobs.length();i++) {
            JSONObject j = jobs.getJSONObject(i);
            next.put(String.valueOf(j.getInt("id")),j);
        }
        int oldPendingCount=pending.length();
        for (Iterator<String> it=old.keys();it.hasNext();) {
            String key=it.next();
            if (!next.has(key) || !old.getJSONObject(key).toString().equals(next.getJSONObject(key).toString())) {
                cancelTrigger(c,Integer.parseInt(key));
                c.getSystemService(NotificationManager.class).cancel("ainapp",Integer.parseInt(key));
                pending.remove(key);
                if (!OrdinaryReminders.sameSchedule(old.optJSONObject(key), next.optJSONObject(key))) fired.remove(key);
            }
        }
        save(c,"jobs",next); save(c,"pending",pending); save(c,"fired",fired);
        for (Iterator<String> it=next.keys();it.hasNext();) schedule(c,next.getJSONObject(it.next()));
        if (pending.length()==0) {
            c.stopService(new Intent(c,RingingService.class));
            c.getSystemService(NotificationManager.class).cancel(RING_ID);
        } else if (RingingService.running && pending.length() != oldPendingCount) {
            c.getSystemService(NotificationManager.class).notify(RING_ID,ringNotification(c));
        }
        OrdinaryReminders.reconcile(c, old, next);
    }
    static void restore(Context c) {
        channels(c);
        JSONObject jobs=object(c,"jobs");
        for (Iterator<String> it=jobs.keys();it.hasNext();) schedule(c,jobs.optJSONObject(it.next()));
        try { OrdinaryReminders.reconcile(c, jobs, jobs); }
        catch (Exception e) { Log.e("AinappAlerts", "Cannot restore ordinary reminders", e); }
    }
    static void fire(Context c,int id) throws JSONException {
        JSONObject jobs=object(c,"jobs");
        JSONObject j=jobs.optJSONObject(String.valueOf(id)); if (j==null) return;
        if (!j.optBoolean("alarm")) { OrdinaryReminders.onWake(c); return; }
        if (!j.optBoolean("daily") && wall(j).getTimeInMillis() > System.currentTimeMillis()+1000) return;
        if (j.optBoolean("daily")) schedule(c,j);
        else {
            JSONObject fired=object(c,"fired");
            if(fired.has(String.valueOf(id))) return;
            fired.put(String.valueOf(id),true);
            save(c,"fired",fired);
        }
        channels(c);
        JSONObject pending=object(c,"pending"); pending.put(String.valueOf(id),j);
        save(c,"pending",pending);
        recordNotification(c,j,true,j.optString("body"));
        Intent i=new Intent(c,RingingService.class);
        try { if (Build.VERSION.SDK_INT>=26) c.startForegroundService(i); else c.startService(i); }
        catch (RuntimeException e) {
            Log.e("AinappAlerts","Cannot start alarm audio",e);
            c.getSystemService(NotificationManager.class).notify(RING_ID,ringNotification(c));
        } finally { OrdinaryReminders.onWake(c); }
    }
    static Notification.Builder builder(Context c,String channel) {
        return Build.VERSION.SDK_INT>=26 ? new Notification.Builder(c,channel) : new Notification.Builder(c);
    }
    static Notification ringNotification(Context c) {
        JSONArray items=pending(c);
        // The native full-screen UI may show details by explicit preference.
        // On the notification surface, also respect Android's own lockscreen policy.
        String title=showDetailsOnLockscreen(c) && items.length()==1
            ? items.optJSONObject(0).optString("title") : "Ainapp: " + items.length() + (items.length()==1 ? " sveglia" : " sveglie");
        Notification.Builder b=builder(c,ALARM).setSmallIcon(android.R.drawable.ic_lock_idle_alarm)
            .setContentTitle(title).setContentText("Apri Ainapp o interrompi la sveglia")
            .setCategory(Notification.CATEGORY_ALARM).setPriority(Notification.PRIORITY_MAX)
            .setVisibility(Notification.VISIBILITY_PRIVATE).setOngoing(true).setOnlyAlertOnce(true)
            .setContentIntent(fullScreen(c)).addAction(android.R.drawable.ic_menu_close_clear_cancel,"Interrompi",stop(c));
        if (Build.VERSION.SDK_INT<34 || c.getSystemService(NotificationManager.class).canUseFullScreenIntent()) b.setFullScreenIntent(fullScreen(c),true);
        return b.build();
    }
    static void dismiss(Context c, JSONArray ids) {
        JSONObject p=object(c,"pending");
        for(int i=0;i<ids.length();i++) p.remove(String.valueOf(ids.optInt(i)));
        save(c,"pending",p);
        if(p.length()==0) {
            c.stopService(new Intent(c,RingingService.class));
            c.getSystemService(NotificationManager.class).cancel(RING_ID);
        } else if (RingingService.running) c.getSystemService(NotificationManager.class).notify(RING_ID,ringNotification(c));
    }
    static void silence(Context c) {
        // Stop sound but keep pending items so the next app opening still shows the popup.
        c.stopService(new Intent(c,RingingService.class));
        c.getSystemService(NotificationManager.class).cancel(RING_ID);
    }
}
