package com.ainapp.alerts;
import android.content.*;
import android.util.Log;
public final class AlarmReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context c,Intent i) {
        try {
            if ("com.ainapp.alerts.STOP".equals(i.getAction())) Alerts.silence(c);
            else if (OrdinaryReminders.ACTION.equals(i.getAction())) OrdinaryReminders.onWake(c);
            else Alerts.fire(c,i.getIntExtra("id",-1));
        } catch(Exception e) { Log.e("AinappAlerts","Alarm delivery failed",e); }
    }
}
