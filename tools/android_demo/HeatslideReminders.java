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
        SharedPreferences prefs = ReminderReceiver.prefs(activity);
        if (prefs.getBoolean("enabled", false)) return ReminderReceiver.allowed(activity) ? "on" : "blocked";
        return prefs.getBoolean("denied", false) && !ReminderReceiver.allowed(activity) ? "blocked" : "off";
    }

    @UsedByGodot
    public void setReminders(String choice) {
        if (pending || !("yes".equals(choice) || "no".equals(choice))) return;
        pending = true;
        runOnUiThread(() -> {
            Activity activity = getActivity();
            if (activity == null || activity.isFinishing()) {
                pending = false;
                return;
            }
            try {
                if ("no".equals(choice)) {
                    applyChoice(activity, false, false);
                } else if (Build.VERSION.SDK_INT >= 33 && activity.checkSelfPermission(
                        Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                    activity.requestPermissions(new String[]{Manifest.permission.POST_NOTIFICATIONS}, REQUEST);
                } else {
                    applyChoice(activity, true, false);
                }
            } catch (RuntimeException problem) {
                pending = false;
                Log.w(getPluginName(), "Could not change reminder preference", problem);
            }
        });
    }

    @Override
    public void onMainRequestPermissionsResult(int code, String[] permissions, int[] results) {
        if (code != REQUEST || !pending) return;
        Activity activity = getActivity();
        if (activity == null) { pending = false; return; }
        boolean granted = permissions.length == 1 && results.length == 1
                && Manifest.permission.POST_NOTIFICATIONS.equals(permissions[0])
                && results[0] == PackageManager.PERMISSION_GRANTED;
        applyChoice(activity, granted, !granted);
    }

    private void applyChoice(Activity activity, boolean enable, boolean denied) {
        try {
            if (enable) ReminderReceiver.channel(activity);
            boolean allowed = enable && ReminderReceiver.allowed(activity);
            SharedPreferences.Editor edit = ReminderReceiver.prefs(activity).edit()
                    .putBoolean("enabled", allowed).putBoolean("denied", denied || (enable && !allowed));
            if (!allowed) {
                // Keep only quota and ignored-count state across a change of mind.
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
                if (data.getBoolean("started")) edit.putInt("ignored", 0);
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
        SharedPreferences prefs = ReminderReceiver.prefs(activity);
        if (!prefs.getBoolean("enabled", false)) return;
        if (!pending && !ReminderReceiver.allowed(activity)) {
            applyChoice(activity, false, true);
            return;
        }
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
