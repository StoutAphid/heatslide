package com.godot.game;

import java.util.Calendar;
import java.util.Locale;
import java.util.TimeZone;

/** Local time determines quiet hours. Quotas use elapsed hours across DST and travel. */
final class ReminderPolicy {
    static final long HOUR = 3600000L;
    static final long WEEK = 7 * 24 * HOUR;
    static final int LIMIT = 4;
    static final long INTERVAL = 48 * HOUR;
    static final long NONE = -1;
    static final String JOBS = "jobs";
    static final String GARAGE = "garage";
    static final String RETURN = "return";

    private ReminderPolicy() {}

    static String permission(boolean allowed, boolean canRequest, boolean alreadyAsked) {
        if (allowed) return "on";
        return canRequest && !alreadyAsked ? "ask" : "blocked";
    }

    // Newest delivery first. The interval restarts after a visit or a late delivery.
    static long next(long now, long lastVisit, long[] sent, TimeZone zone) {
        if (lastVisit <= 0) return NONE;
        long due = Math.max(now, Math.max(lastVisit, sent[0]) + INTERVAL);
        if (sent[LIMIT - 1] > 0) due = Math.max(due, sent[LIMIT - 1] + WEEK);
        Calendar local = Calendar.getInstance(zone);
        local.setTimeInMillis(due);
        int hour = local.get(Calendar.HOUR_OF_DAY);
        if (hour >= 10 && hour < 21) return due;
        if (hour >= 21) local.add(Calendar.DAY_OF_MONTH, 1);
        local.set(Calendar.HOUR_OF_DAY, 10);
        local.set(Calendar.MINUTE, 0);
        local.set(Calendar.SECOND, 0);
        local.set(Calendar.MILLISECOND, 0);
        return local.getTimeInMillis();
    }

    static final class Message {
        final String route, title, body;
        Message(String route, String title, String body) {
            this.route = route;
            this.title = title;
            this.body = body;
        }
    }

    static Message message(String previous, String car, int best, String target, int gap,
                           boolean freshJobs) {
        if (!GARAGE.equals(previous) && !target.isEmpty() && gap > 0 && gap <= 200) {
            return new Message(GARAGE, gap + " CR to go for " + target,
                    "Take a look in the garage and plan your next chase.");
        }
        if (freshJobs && !JOBS.equals(previous)) {
            return new Message(JOBS, "Three fresh Daily Jobs", "Take on today's challenges and earn credits.");
        }
        String challenge = best > 0 ? "Can you beat your best of " + String.format(Locale.US, "%,d", best) + "?"
                                    : "Ready to take on the first interceptor?";
        return new Message(RETURN, "Your " + car + " is waiting", challenge);
    }
}
