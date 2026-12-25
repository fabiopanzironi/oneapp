package com.ainapp.alerts;

import android.app.Activity;
import android.app.KeyguardManager;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.content.SharedPreferences;
import android.content.res.ColorStateList;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.RippleDrawable;
import android.os.Build;
import android.os.Bundle;
import android.os.PowerManager;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.WindowManager;
import android.widget.Button;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.ArrayList;
import java.util.Locale;

/** Native alarm surface, visible even before the Flutter engine starts.
 * It never dismisses or bypasses a secure keyguard. Details are controlled
 * by an explicit, persistent Ainapp preference (enabled by default).
 */
public final class AlarmLandingActivity extends Activity {
    private static final int BLUE = 0xff0d47a1;
    private static final int INK = 0xff212121;
    private static final int MUTED = 0xff5b6475;
    private static final int BACKDROP = 0xff68737f;
    private static final int SOFT = 0xffe3f2fd;
    private static final int PANEL = 0xfff3f6fb;
    private static final int MATCH = ViewGroup.LayoutParams.MATCH_PARENT;
    private static final int WRAP = ViewGroup.LayoutParams.WRAP_CONTENT;
    private boolean registered;
    private boolean screenOff;
    private boolean stopping;

    private final BroadcastReceiver screenEvents = new BroadcastReceiver() {
        @Override public void onReceive(Context c, Intent i) {
            if (Intent.ACTION_SCREEN_OFF.equals(i.getAction())) screenOff = true;
            if (Intent.ACTION_USER_PRESENT.equals(i.getAction())) screenOff = false;
            if (!isFinishing()) render();
        }
    };
    private final SharedPreferences.OnSharedPreferenceChangeListener preferenceListener =
        (prefs, key) -> {
            if ("pending".equals(key) || Alerts.LOCKSCREEN_DETAILS.equals(key)) {
                runOnUiThread(() -> { if (!isFinishing()) render(); });
            }
        };

    private int dp(float v) { return Math.round(v * getResources().getDisplayMetrics().density); }

    private GradientDrawable rounded(int fill, float radius) {
        GradientDrawable bg = new GradientDrawable();
        bg.setColor(fill);
        bg.setCornerRadius(dp(radius));
        return bg;
    }
    private TextView label(String value, int size, int color, boolean bold) {
        TextView t = new TextView(this);
        t.setText(value);
        t.setTextSize(size);
        t.setTextColor(color);
        t.setGravity(Gravity.START);
        t.setTypeface(Typeface.create("sans-serif", bold ? Typeface.BOLD : Typeface.NORMAL));
        return t;
    }
    private LinearLayout column() {
        LinearLayout l = new LinearLayout(this);
        l.setOrientation(LinearLayout.VERTICAL);
        return l;
    }
    private void add(LinearLayout layout, View view, int width, int height, int top) {
        LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(width, height);
        lp.topMargin = dp(top);
        layout.addView(view, lp);
    }
    private void rule(LinearLayout layout, int top) {
        View divider = new View(this);
        divider.setBackgroundColor(0xffe4e6e9);
        add(layout, divider, MATCH, dp(1), top);
    }
    private Button action(String title, boolean primary) {
        Button b = new Button(this);
        b.setText(title);
        b.setAllCaps(false);
        b.setTextSize(16);
        b.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        b.setTextColor(primary ? Color.WHITE : BLUE);
        b.setPadding(dp(16), dp(10), dp(16), dp(10));
        b.setMinHeight(dp(52));
        b.setElevation(0f);
        b.setStateListAnimator(null);
        b.setBackground(new RippleDrawable(
            ColorStateList.valueOf(primary ? 0x22ffffff : 0x220d47a1),
            rounded(primary ? BLUE : SOFT, 26),
            rounded(Color.WHITE, 26)));
        return b;
    }

    @Override public void onCreate(Bundle b) {
        super.onCreate(b);
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(true);
            setTurnScreenOn(true);
        } else {
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED |
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON);
        }
        // Keep the notification/alarm surface distinct from the protected app.
        getWindow().getDecorView().setSystemUiVisibility(0);
        getWindow().setStatusBarColor(BACKDROP);
        getWindow().setNavigationBarColor(BACKDROP);
        screenOff = !getSystemService(PowerManager.class).isInteractive();
        render();
    }

    @Override protected void onStart() {
        super.onStart();
        Alerts.prefs(this).registerOnSharedPreferenceChangeListener(preferenceListener);
        IntentFilter filter = new IntentFilter(Intent.ACTION_USER_PRESENT);
        filter.addAction(Intent.ACTION_SCREEN_OFF);
        if (Build.VERSION.SDK_INT >= 33)
            registerReceiver(screenEvents, filter, Context.RECEIVER_NOT_EXPORTED);
        else registerReceiver(screenEvents, filter);
        registered = true;
    }

    @Override protected void onResume() {
        super.onResume();
        if (getSystemService(PowerManager.class).isInteractive() &&
            !getSystemService(KeyguardManager.class).isKeyguardLocked()) screenOff = false;
        render();
    }

    @Override protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        render();
    }

    @Override protected void onStop() {
        if (registered) unregisterReceiver(screenEvents);
        registered = false;
        Alerts.prefs(this).unregisterOnSharedPreferenceChangeListener(preferenceListener);
        super.onStop();
    }

    private boolean canShowDetails() {
        return Alerts.showDetailsOnLockscreen(this) ||
            (!screenOff && getSystemService(PowerManager.class).isInteractive() &&
             !getSystemService(KeyguardManager.class).isKeyguardLocked());
    }

    private void requestUnlock() {
        KeyguardManager km = getSystemService(KeyguardManager.class);
        if (!km.isKeyguardLocked()) {
            screenOff = false;
            render();
        } else if (Build.VERSION.SDK_INT >= 26) {
            km.requestDismissKeyguard(this, new KeyguardManager.KeyguardDismissCallback() {
                @Override public void onDismissSucceeded() {
                    screenOff = false;
                    if (!isFinishing()) render();
                }
            });
        }
        // On older devices the system unlock gesture remains available.
    }

    private void render() {
        if (isFinishing() || stopping) return;
        JSONArray items = Alerts.pending(this);
        if (items.length() == 0) { finish(); return; }

        ScrollView root = new ScrollView(this);
        root.setFillViewport(true);
        root.setBackgroundColor(BACKDROP);
        LinearLayout outer = column();
        outer.setGravity(Gravity.CENTER);
        outer.setPadding(dp(22), dp(20), dp(22), dp(20));
        root.setOnApplyWindowInsetsListener((v, insets) -> {
            outer.setPadding(dp(22) + insets.getSystemWindowInsetLeft(),
                dp(20) + insets.getSystemWindowInsetTop(),
                dp(22) + insets.getSystemWindowInsetRight(),
                dp(20) + insets.getSystemWindowInsetBottom());
            return insets;
        });
        root.addView(outer, new ScrollView.LayoutParams(MATCH, WRAP));
        LinearLayout card = column();
        card.setBackground(rounded(Color.WHITE, 24));
        card.setPadding(dp(21), dp(20), dp(21), dp(24));
        int available = Math.max(dp(160), getResources().getDisplayMetrics().widthPixels - dp(60));
        add(outer, card, Math.min(dp(420), available), WRAP, 0);

        LinearLayout brand = new LinearLayout(this);
        brand.setOrientation(LinearLayout.HORIZONTAL);
        brand.setGravity(Gravity.CENTER_VERTICAL);
        ImageView logo = new ImageView(this);
        logo.setImageResource(R.drawable.ainapp_alarm_logo);
        logo.setScaleType(ImageView.ScaleType.FIT_CENTER);
        logo.setContentDescription("Logo Ainapp");
        brand.addView(logo, new LinearLayout.LayoutParams(dp(76), dp(60)));
        TextView brandText = label("Ainapp", 25, BLUE, true);
        LinearLayout.LayoutParams nameParams = new LinearLayout.LayoutParams(0, WRAP, 1);
        nameParams.leftMargin = dp(8);
        brand.addView(brandText, nameParams);
        add(card, brand, MATCH, WRAP, 0);
        rule(card, 10);

        if (canShowDetails()) {
            for (int i = 0; i < items.length(); i++) {
                JSONObject item = items.optJSONObject(i);
                if (item == null) continue;
                if (i > 0) rule(card, 18);
                addItem(card, item);
            }
        } else {
            TextView title = label("Sveglia Ainapp", 27, INK, true);
            add(card, title, MATCH, WRAP, 16);
            add(card, label("Sblocca il telefono per vedere l’attività.", 15, MUTED, false),
                MATCH, WRAP, 8);
            if (Build.VERSION.SDK_INT >= 26) {
                Button unlock = action("Mostra attività", false);
                unlock.setOnClickListener(v -> requestUnlock());
                add(card, unlock, MATCH, WRAP, 18);
            }
        }

        // Dismiss exactly the alarms represented by this card; an alarm that
        // arrives meanwhile gets its own refreshed card and is not discarded.
        JSONArray displayedIds = new JSONArray();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item != null && item.has("id")) displayedIds.put(item.optInt("id"));
        }
        Button stop = action("Interrompi sveglia", true);
        stop.setOnClickListener(v -> {
            if (stopping) return;
            stopping = true;
            try { Alerts.dismiss(this, displayedIds); }
            finally {
                stopping = false;
                if (Alerts.pending(this).length() == 0) finish();
                else render();
            }
        });
        add(card, stop, MATCH, WRAP, 26);
        setContentView(root);
        root.requestApplyInsets();
    }

    private void addItem(LinearLayout card, JSONObject item) {
        String title = item.optString("title", "").replaceFirst(
            "(?i)^(Sveglia|Scadenza):\\s*", "").trim();
        if (title.isEmpty()) title = "Attività";
        add(card, label(title, 27, INK, true), MATCH, WRAP, 16);

        String category = "", date = "", time = "";
        ArrayList<String> other = new ArrayList<>();
        for (String line : item.optString("body", "").split("\\n")) {
            line = line.trim();
            if (line.isEmpty()) continue;
            if (line.startsWith("Categoria:")) category = line;
            else if (line.startsWith("Scadenza:")) date = line;
            else if (line.matches("(?i)^Ore\\s+\\d{1,2}:\\d{2}$"))
                time = line.replaceFirst("(?i)^Ore\\s+", "");
            else other.add(line);
        }
        if (time.isEmpty() && item.has("hour") && item.has("minute"))
            time = String.format(Locale.ITALY, "%02d:%02d",
                item.optInt("hour"), item.optInt("minute"));
        if (date.isEmpty() && item.has("year") && item.has("month") && item.has("day"))
            date = String.format(Locale.ITALY, "Scadenza: %02d/%02d/%04d",
                item.optInt("day"), item.optInt("month"), item.optInt("year"));
        if (!category.isEmpty()) add(card, label(category, 14, MUTED, false), MATCH, WRAP, 5);

        if (!time.isEmpty() || !date.isEmpty()) {
            LinearLayout panel = column();
            panel.setPadding(dp(13), dp(14), dp(13), dp(14));
            panel.setBackground(rounded(PANEL, 16));
            if (!time.isEmpty()) {
                LinearLayout row = new LinearLayout(this);
                row.setGravity(Gravity.CENTER_VERTICAL);
                ImageView icon = new ImageView(this);
                icon.setImageResource(R.drawable.ainapp_alarm_large);
                icon.setPadding(dp(11), dp(11), dp(11), dp(11));
                icon.setBackground(rounded(SOFT, 33));
                icon.setContentDescription("Orario sveglia");
                row.addView(icon, new LinearLayout.LayoutParams(dp(66), dp(66)));
                TextView clock = label(time, 40, BLUE, true);
                LinearLayout.LayoutParams lp = new LinearLayout.LayoutParams(0, WRAP, 1);
                lp.leftMargin = dp(12);
                row.addView(clock, lp);
                add(panel, row, MATCH, WRAP, 0);
            }
            if (!date.isEmpty()) add(panel, label(date, 14, MUTED, false), MATCH, WRAP,
                time.isEmpty() ? 0 : 14);
            add(card, panel, MATCH, WRAP, 14);
        }
        for (String line : other) add(card, label(line, 14, MUTED, false), MATCH, WRAP, 8);
    }
}
