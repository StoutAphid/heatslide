package com.godot.game;

import android.Manifest;
import android.app.Activity;
import android.content.ComponentName;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;
import java.util.concurrent.atomic.AtomicReference;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;
import org.json.JSONObject;

/** Independent of the Analytics permission. Never registers a push token. */
public final class HeatslideReminders extends GodotPlugin {
    private static final int REQUEST = 4815;
    private final AtomicReference<String> opened = new AtomicReference<>("");
    private volatile boolean pending;

    public HeatslideReminders(Godot godot) { super(godot); }

    @Override
    public String getPluginName() { return "HeatslideReminders"; }

    @UsedByGodot
    public String reminderStatus() {
        if (pending) return "pending";
        Activity activity = getActivity();
        if (activity == null) return "off";
        return permission(activity);
    }

    private String permission(Activity activity) {
        SharedPreferences prefs = ReminderReceiver.prefs(activity);
        boolean missing = Build.VERSION.SDK_INT >= 33 && activity.checkSelfPermission(
                Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED;
        // Older playtest builds recorded the Android decision under enabled/denied.
        boolean asked = prefs.getBoolean("requested", false) || prefs.getBoolean("denied", false)
                || prefs.getBoolean("enabled", false);
        return ReminderPolicy.permission(ReminderReceiver.allowed(activity), missing, asked);
    }

    @UsedByGodot
    public void requestReminderPermission() {
        if (pending) return;
        pending = true;
        runOnUiThread(() -> {
            Activity activity = getActivity();
            if (activity == null || activity.isFinishing() || !ReminderReceiver.foreground) {
                pending = false;
                return;
            }
            try {
                if (!"ask".equals(permission(activity))) {
                    syncPermission(activity);
                    return;
                }
                // Persist before Android takes focus, including a dismissal or process restart.
                ReminderReceiver.prefs(activity).edit().putBoolean("requested", true).apply();
                activity.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, REQUEST);
            } catch (RuntimeException problem) {
                pending = false;
                Log.w(getPluginName(), "Could not request notification permission", problem);
            }
        });
    }

    @Override
    public void onMainRequestPermissionsResult(int code, String[] permissions, int[] results) {
        if (code != REQUEST || !pending) return;
        Activity activity = getActivity();
        if (activity == null) { pending = false; return; }
        syncPermission(activity);
    }

    // enabled mirrors the OS for the boot receiver. It is not a second user preference.
    private void syncPermission(Activity activity) {
        try {
            SharedPreferences prefs = ReminderReceiver.prefs(activity);
            boolean allowed = ReminderReceiver.allowed(activity);
            if (allowed == prefs.getBoolean("enabled", false)) return;
            if (allowed) ReminderReceiver.channel(activity);
            SharedPreferences.Editor edit = prefs.edit().putBoolean("enabled", allowed)
                    .putBoolean("requested", true).remove("denied").remove("ignored");
            if (!allowed) {
                // Retain the rolling quota if Android notifications are later re-enabled.
                edit.remove("car").remove("target").remove("gap").remove("best").remove("jobsDay")
                        .remove("played").remove("visit").remove("tap").remove("previous");
                opened.set("");
            }
            ReminderReceiver.cancel(activity);
            // Avoid starting the app on boot or a time change for players who declined.
            activity.getPackageManager().setComponentEnabledSetting(
                    new ComponentName(activity, ReminderReceiver.class),
                    allowed ? PackageManager.COMPONENT_ENABLED_STATE_ENABLED : PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                    PackageManager.DONT_KILL_APP);
            edit.apply();
        } catch (RuntimeException problem) {
            ReminderReceiver.prefs(activity).edit().putBoolean("enabled", false).apply();
            Log.w(getPluginName(), "Reminders remain off", problem);
        } finally {
            pending = false;
        }
    }

    @UsedByGodot
    public void updateReminderGame(String snapshot) {
        runOnUiThread(() -> {
            Activity activity = getActivity();
            if (activity == null) return;
            SharedPreferences prefs = ReminderReceiver.prefs(activity);
            if (!prefs.getBoolean("enabled", false)) return;
            try {
                JSONObject data = new JSONObject(snapshot);
                SharedPreferences.Editor edit = prefs.edit()
                        .putString("car", data.getString("car")).putInt("best", data.getInt("best"))
                        .putInt("jobsDay", data.getInt("jobs_day"))
                        .putString("target", data.getString("target")).putInt("gap", data.getInt("gap"));
                if (data.getBoolean("played")) edit.putBoolean("played", true);
                edit.apply();
            } catch (JSONException invalid) {
                Log.w(getPluginName(), "Skipped invalid reminder data");
            }
        });
    }

    @Override
    public void onMainResume() {
        ReminderReceiver.foreground = true;
        Activity activity = getActivity();
        if (activity == null) return;
        syncPermission(activity);
        SharedPreferences prefs = ReminderReceiver.prefs(activity);
        if (!prefs.getBoolean("enabled", false)) return;
        ReminderReceiver.cancel(activity);
        Intent intent = activity.getIntent();
        long tap = prefs.getLong("tap", 0);
        if (intent != null && tap > 0 && intent.getLongExtra(ReminderReceiver.OPEN, -1) == tap) {
            opened.set(prefs.getString("previous", ""));
            intent.removeExtra(ReminderReceiver.OPEN);
        }
        if (tap > 0) prefs.edit().remove("tap").apply();
    }

    @UsedByGodot
    public String consumeReminder() { return opened.getAndSet(""); }

    @Override
    public void onMainPause() {
        markAway(false);
    }

    @UsedByGodot
    public void prepareReminderExit() {
        // Godot's explicit quit may end the process without an Android pause.
        markAway(true);
    }

    private void markAway(boolean quitting) {
        ReminderReceiver.foreground = false;
        Activity activity = getActivity();
        if (activity == null) return;
        SharedPreferences prefs = ReminderReceiver.prefs(activity);
        if (!prefs.getBoolean("enabled", false)) return;
        SharedPreferences.Editor edit = prefs.edit().putLong("visit", System.currentTimeMillis());
        if (quitting) edit.commit();
        else edit.apply();
        ReminderReceiver.schedule(activity, false);
    }
}
