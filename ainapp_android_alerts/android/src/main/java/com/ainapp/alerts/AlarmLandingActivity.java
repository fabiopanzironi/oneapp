package com.ainapp.alerts;

import android.app.*;
import android.content.*;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Build;
import android.os.Bundle;
import android.view.*;
import android.widget.*;

/** Branded lockscreen surface. Activity details remain private until unlock. */
public final class AlarmLandingActivity extends Activity {
    private static final int NAVY = 0xff0b2551;
    private static final int BLUE = 0xff0d47a1;
    private static final int MUTED = 0xff5b6475;
    private boolean registered;
    private boolean opening;

    private final BroadcastReceiver unlocked = new BroadcastReceiver() {
        @Override public void onReceive(Context c,Intent i) { openIfUnlocked(); }
    };

    private int dp(float v) { return Math.round(v * getResources().getDisplayMetrics().density); }
    private GradientDrawable rounded(int fill, int border) {
        GradientDrawable bg = new GradientDrawable();
        bg.setColor(fill);
        bg.setCornerRadius(dp(18));
        if (border != 0) bg.setStroke(dp(1), border);
        return bg;
    }
    private TextView label(String value, int size, int color, boolean bold) {
        TextView t = new TextView(this);
        t.setText(value); t.setTextSize(size); t.setTextColor(color);
        t.setGravity(Gravity.CENTER);
        t.setTypeface(Typeface.create("sans-serif", bold ? Typeface.BOLD : Typeface.NORMAL));
        return t;
    }
    private void add(LinearLayout layout, View view, int width, int height, int top) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(width, height);
        lp.gravity = Gravity.CENTER_HORIZONTAL;
        lp.topMargin = dp(top);
        layout.addView(view, lp);
    }
    private Button action(String title, boolean primary) {
        Button b = new Button(this);
        b.setText(title); b.setAllCaps(false); b.setTextSize(16);
        b.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        b.setTextColor(primary ? Color.WHITE : BLUE);
        b.setPadding(dp(18), dp(12), dp(18), dp(12));
        b.setMinHeight(dp(56)); b.setElevation(0f); b.setStateListAnimator(null);
        b.setBackground(new RippleDrawable(
            ColorStateList.valueOf(primary ? 0x22ffffff : 0x220d47a1),
            rounded(primary ? BLUE : Color.WHITE, primary ? 0 : 0xffb1c2d7),
            rounded(Color.WHITE, 0)));
        return b;
    }

    @Override public void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true); setTurnScreenOn(true);
        } else {
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED |
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        }

        int systemUi = View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
        if (Build.VERSION.SDK_INT >= 26) {
            systemUi |= View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
        }
        getWindow().getDecorView().setSystemUiVisibility(systemUi);
        getWindow().setStatusBarColor(Color.WHITE);
        getWindow().setNavigationBarColor(Build.VERSION.SDK_INT >= 26
            ? Color.WHITE : NAVY);
        ScrollView root = new ScrollView(this);
        root.setFillViewport(true);
        root.setBackgroundColor(Color.WHITE);

        LinearLayout layout = new LinearLayout(this);
        layout.setOrientation(LinearLayout.VERTICAL);
        layout.setGravity(Gravity.CENTER);
        layout.setPadding(dp(26), dp(30), dp(26), dp(30));
        // Respect system insets in edge-to-edge configurations.
        root.setOnApplyWindowInsetsListener((v, insets) -> {
            layout.setPadding(dp(26) + insets.getSystemWindowInsetLeft(),
                dp(30) + insets.getSystemWindowInsetTop(),
                dp(26) + insets.getSystemWindowInsetRight(),
                dp(30) + insets.getSystemWindowInsetBottom());
            return insets;
        });
        root.addView(layout, new ScrollView.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT));

        ImageView logo = new ImageView(this);
        logo.setImageResource(R.drawable.ainapp_alarm_logo);
        logo.setScaleType(ImageView.ScaleType.FIT_CENTER);
        logo.setContentDescription("Logo Ainapp");
        add(layout, logo, dp(184), dp(150), 0);
        TextView brand = label("Ainapp", 24, BLUE, true);
        add(layout, brand, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 0);

        TextClock time = new TextClock(this);
        time.setFormat24Hour("HH:mm"); time.setFormat12Hour("h:mm a");
        time.setTextColor(NAVY); time.setTextSize(62);
        time.setTypeface(Typeface.create("sans-serif-light", Typeface.NORMAL));
        time.setGravity(Gravity.CENTER);
        add(layout, time, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 22);

        TextView title = label("Sveglia attività", 23, BLUE, true);
        add(layout, title, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 6);
        TextView message = label("Sblocca il telefono per vedere l’attività.", 15, MUTED, false);
        add(layout, message, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 12);

        Button open = action("Apri Ainapp", true);
        open.setOnClickListener(v -> {
            KeyguardManager km=getSystemService(KeyguardManager.class);
            if(!km.isKeyguardLocked()) openIfUnlocked();
            else if(Build.VERSION.SDK_INT>=26) km.requestDismissKeyguard(this,new KeyguardManager.KeyguardDismissCallback(){
                @Override public void onDismissSucceeded(){ openIfUnlocked(); }
            });
            else finish();
        });
        add(layout, open, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 36);

        Button stop = action("Interrompi suoneria", false);
        stop.setOnClickListener(v -> { Alerts.silence(this); finish(); });
        add(layout, stop, ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.WRAP_CONTENT, 12);
        setContentView(root);

        IntentFilter filter=new IntentFilter(Intent.ACTION_USER_PRESENT);
        if(Build.VERSION.SDK_INT>=33) registerReceiver(unlocked,filter,Context.RECEIVER_NOT_EXPORTED);
        else registerReceiver(unlocked,filter);
        registered=true;
    }
    @Override protected void onResume() {
        super.onResume();
        if(Alerts.pending(this).length()==0) { finish(); return; }
        openIfUnlocked();
    }
    private void openIfUnlocked() {
        if(opening || isFinishing() || getSystemService(KeyguardManager.class).isKeyguardLocked()) return;
        opening=true;
        Intent launch=getPackageManager().getLaunchIntentForPackage(getPackageName());
        if(launch!=null) startActivity(launch.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP | Intent.FLAG_ACTIVITY_SINGLE_TOP));
        finish();
    }
    @Override protected void onDestroy() {
        if(registered) unregisterReceiver(unlocked);
        super.onDestroy();
    }
}
