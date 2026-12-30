package com.ainapp.alerts;

import android.app.*;
import android.content.*;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import java.util.*;
import org.json.*;
import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.MethodChannel;

public final class AinappAlertsPlugin implements FlutterPlugin {
    private MethodChannel channel;
    @Override public void onAttachedToEngine(FlutterPluginBinding binding) {
        Context c = binding.getApplicationContext();
        channel = new MethodChannel(binding.getBinaryMessenger(), "ainapp/android_alerts");
        channel.setMethodCallHandler((call, result) -> {
            try {
                switch (call.method) {
                    case "replace":
                        Alerts.replace(c, new JSONArray((String) call.arguments));
                        result.success(null); break;
                    case "pending":
                        result.success(Alerts.pending(c).toString()); break;
                    case "dismiss":
                        Alerts.dismiss(c, new JSONArray((String) call.arguments));
                        result.success(null); break;
                    case "testNotification":
                        OrdinaryReminders.testNotification(c);
                        result.success(null); break;
                    case "getLockscreenDetails":
                        result.success(Alerts.showDetailsOnLockscreen(c)); break;
                    case "setLockscreenDetails":
                        if (!(call.arguments instanceof Boolean))
                            throw new IllegalArgumentException("Expected a boolean");
                        Alerts.setDetailsOnLockscreen(c, (Boolean) call.arguments);
                        result.success(null); break;
                    case "getDuration": result.success(Alerts.durationSeconds(c)); break;
                    case "setDuration": Alerts.setDurationSeconds(c, ((Number)call.arguments).intValue()); result.success(null); break;
                    case "history": result.success(Alerts.readHistory(c).toString()); break;
                    case "markSeen": Alerts.markSeen(c,new JSONArray((String)call.arguments)); result.success(null); break;
                    case "status":
                        Map<String, Boolean> status = new HashMap<>();
                        NotificationManager nm = c.getSystemService(NotificationManager.class);
                        status.put("exact", Alerts.exact(c));
                        status.put("notifications", Build.VERSION.SDK_INT < 24 || nm.areNotificationsEnabled());
                        status.put("fullscreen", Build.VERSION.SDK_INT < 34 || nm.canUseFullScreenIntent());
                        if (Build.VERSION.SDK_INT >= 26) {
                            Alerts.channels(c);
                            NotificationChannel ordinary = nm.getNotificationChannel(Alerts.NORMAL);
                            status.put("ordinaryChannel", ordinary.getImportance() >= NotificationManager.IMPORTANCE_HIGH);
                            status.put("ordinaryVibration", ordinary.shouldVibrate());
                            status.put("alarmChannel", nm.getNotificationChannel(Alerts.ALARM).getImportance() >= NotificationManager.IMPORTANCE_HIGH);
                        }
                        result.success(status); break;
                    case "settings":
                        String kind = (String) call.arguments;
                        Intent i;
                        if ("exact".equals(kind) && Build.VERSION.SDK_INT >= 31) {
                            i = new Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:" + c.getPackageName()));
                        } else if ("fullscreen".equals(kind) && Build.VERSION.SDK_INT >= 34) {
                            i = new Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, Uri.parse("package:" + c.getPackageName()));
                        } else if (("channels".equals(kind) || "alarmChannel".equals(kind)) && Build.VERSION.SDK_INT >= 26) {
                            Alerts.channels(c);
                            i = new Intent(Settings.ACTION_CHANNEL_NOTIFICATION_SETTINGS)
                                .putExtra(Settings.EXTRA_APP_PACKAGE, c.getPackageName())
                                .putExtra(Settings.EXTRA_CHANNEL_ID, "channels".equals(kind) ? Alerts.NORMAL : Alerts.ALARM);
                        } else if ("battery".equals(kind)) {
                            i = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + c.getPackageName()));
                        } else if (Build.VERSION.SDK_INT >= 26) {
                            i = new Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, c.getPackageName());
                        } else {
                            i = new Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:" + c.getPackageName()));
                        }
                        c.startActivity(i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK));
                        result.success(null); break;
                    default: result.notImplemented();
                }
            } catch (Exception e) { result.error("AINAPP_ALERTS", e.toString(), null); }
        });
    }
    @Override public void onDetachedFromEngine(FlutterPluginBinding binding) {
        if (channel != null) channel.setMethodCallHandler(null);
    }
}
