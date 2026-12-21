package com.ainapp.alerts;
import android.content.*;
public final class RestoreReceiver extends BroadcastReceiver {
    @Override public void onReceive(Context c,Intent i) { Alerts.restore(c); }
}
