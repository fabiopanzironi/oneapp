package com.ainapp.alerts;
import android.app.Service;
import android.content.Intent;
import android.media.*;
import android.net.Uri;
import android.os.*;
import android.util.Log;

public final class RingingService extends Service {
    static boolean running;
    private MediaPlayer player;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private final Runnable timeout = () -> Alerts.silence(this);
    @Override public int onStartCommand(Intent intent,int flags,int startId) {
        startForeground(Alerts.RING_ID,Alerts.ringNotification(this));
        if (Alerts.pending(this).length()==0) { stopSelf(); return START_NOT_STICKY; }
        running=true;
        if (player==null) {
            try {
                Uri uri=RingtoneManager.getActualDefaultRingtoneUri(this,RingtoneManager.TYPE_ALARM);
                if(uri==null) uri=RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM);
                if(uri==null) uri=RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE);
                player=new MediaPlayer();
                player.setAudioAttributes(new AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build());
                player.setWakeMode(this,PowerManager.PARTIAL_WAKE_LOCK);
                player.setDataSource(this,uri);
                player.setLooping(true);
                player.prepare();
                player.start();
            } catch(Exception e) { Log.e("AinappAlerts","Cannot play alarm tone",e); release(); }
        }
        handler.removeCallbacks(timeout); handler.postDelayed(timeout,Alerts.durationSeconds(this)*1000L);
        return START_NOT_STICKY;
    }
    private void release() {
        if(player!=null) { player.release(); player=null; }
    }
    @Override public void onDestroy() {
        running=false; handler.removeCallbacks(timeout); release(); stopForeground(true); super.onDestroy();
    }
    @Override public IBinder onBind(Intent intent) { return null; }
}
