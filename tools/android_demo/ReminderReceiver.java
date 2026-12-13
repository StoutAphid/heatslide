package com.godot.game;

import android.Manifest;
import android.app.AlarmManager;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.os.Build;
import android.util.Log;
import java.util.TimeZone;

/** One non-waking alarm. Explicit Godot quit can arrive on the render thread. */
public final class ReminderReceiver extends BroadcastReceiver {
    private static final String CHANNEL = "chase_reminders";
    private static final String ALARM = "com.stoutaphid.heatslide.REMIND";
    static final String OPEN = "com.stoutaphid.heatslide.OPEN_REMINDER";
    private static final int ID = 4814;
    private static final int FLAGS = PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE;
    static volatile boolean foreground;

    static SharedPreferences prefs(Context context) {
        return context.getSharedPreferences("heatslide_reminders", Context.MODE_PRIVATE);
    }

    static boolean allowed(Context context) {
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                != PackageManager.PERMISSION_GRANTED) return false;
        NotificationManager manager = context.getSystemService(NotificationManager.class);
        if (!manager.areNotificationsEnabled()) return false;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = manager.getNotificationChannel(CHANNEL);
            if (channel != null && channel.getImportance() == NotificationManager.IMPORTANCE_NONE) return false;
        }
        return true;
    }

    static void channel(Context context) {
        if (Build.VERSION.SDK_INT < 26) return;
        NotificationChannel channel = new NotificationChannel(CHANNEL, "Chase reminders",
                NotificationManager.IMPORTANCE_LOW);
        channel.setDescription("Daily Jobs, nearby car unlocks and personal bests");
        channel.setSound(null, null);
        channel.enableVibration(false);
        channel.setShowBadge(false);
        context.getSystemService(NotificationManager.class).createNotificationChannel(channel);
    }

    private static PendingIntent alarm(Context context, int flags) {
        Intent intent = new Intent(context, ReminderReceiver.class).setAction(ALARM);
        return PendingIntent.getBroadcast(context, ID, intent, flags);
    }

    static void cancel(Context context) {
        PendingIntent pending = alarm(context, PendingIntent.FLAG_NO_CREATE | PendingIntent.FLAG_IMMUTABLE);
        if (pending != null) context.getSystemService(AlarmManager.class).cancel(pending);
        context.getSystemService(NotificationManager.class).cancel(ID);
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        // Boot, updates and clock changes can only reschedule. Delivery requires our own alarm.
        schedule(context, ALARM.equals(intent.getAction()));
    }

    static void schedule(Context context, boolean mayDeliver) {
        if (foreground) return;
        SharedPreferences prefs = prefs(context);
        if (!prefs.getBoolean("enabled", false) || !prefs.getBoolean("played", false)) return;
        try {
            if (!allowed(context)) {
                cancel(context);
                return;
            }
            long now = System.currentTimeMillis();
            long[] history = new long[ReminderPolicy.LIMIT];
            for (int i = 0; i < history.length; i++) history[i] = prefs.getLong("sent" + i, 0);
            int missed = prefs.getInt("ignored", 0);
            TimeZone zone = TimeZone.getDefault();
            long visit = prefs.getLong("visit", 0);
            long due = ReminderPolicy.next(now, visit, history, missed, zone);
            if (mayDeliver && due == now) {
                // Recheck local time on every delivery, including delayed alarms after Doze.
                long localDay = (now + zone.getOffset(now)) / (24L * ReminderPolicy.HOUR);
                ReminderPolicy.Message message = ReminderPolicy.message(prefs.getString("previous", ""),
                        prefs.getString("car", "car"), prefs.getInt("best", 0), prefs.getString("target", ""),
                        prefs.getInt("gap", 0), localDay > prefs.getInt("jobsDay", Integer.MAX_VALUE));
                show(context, message, now);
                System.arraycopy(history, 0, history, 1, history.length - 1);
                history[0] = now;
                SharedPreferences.Editor edit = prefs.edit().putInt("ignored", ++missed)
                        .putString("previous", message.route).putLong("tap", now);
                for (int i = 0; i < history.length; i++) edit.putLong("sent" + i, history[i]);
                edit.apply();
                due = ReminderPolicy.next(now, visit, history, missed, zone);
            }
            if (due == ReminderPolicy.NONE) return;
            context.getSystemService(AlarmManager.class).setWindow(AlarmManager.RTC, due,
                    ReminderPolicy.HOUR / 2, alarm(context, FLAGS));
        } catch (RuntimeException problem) {
            Log.w("HeatslideReminders", "Could not schedule a local reminder", problem);
        }
    }

    @SuppressWarnings("deprecation")
    private static void show(Context context, ReminderPolicy.Message message, long now) {
        channel(context);
        Intent open = new Intent(context, GodotApp.class)
                .setFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra(OPEN, now);
        PendingIntent tap = PendingIntent.getActivity(context, ID, open, FLAGS);
        Notification.Builder builder = Build.VERSION.SDK_INT >= 26
                ? new Notification.Builder(context, CHANNEL).setTimeoutAfter(12 * ReminderPolicy.HOUR)
                : new Notification.Builder(context).setPriority(Notification.PRIORITY_LOW).setDefaults(0);
        Notification notification = builder.setContentTitle(message.title).setContentText(message.body)
                .setStyle(new Notification.BigTextStyle().bigText(message.body))
                .setSmallIcon(R.drawable.ic_heatslide_reminder).setColor(0xffffd02f)
                .setAutoCancel(true).setOnlyAlertOnce(true).setLocalOnly(true)
                .setVisibility(Notification.VISIBILITY_PRIVATE).setContentIntent(tap).build();
        context.getSystemService(NotificationManager.class).notify(ID, notification);
    }
}
