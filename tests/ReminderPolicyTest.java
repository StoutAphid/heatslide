package com.godot.game;

import java.time.LocalDateTime;
import java.util.Calendar;
import java.util.Random;
import java.util.TimeZone;

/** Runs on the existing desktop JDK. No Android device, network or live alerts. */
public final class ReminderPolicyTest {
    private static final long H = ReminderPolicy.HOUR;
    private static final TimeZone UAE = TimeZone.getTimeZone("Asia/Dubai");
    private static int checks;

    private static void check(boolean valid, String what) {
        if (!valid) throw new AssertionError(what);
        checks++;
    }

    private static long at(String local) {
        return LocalDateTime.parse(local).atZone(UAE.toZoneId()).toInstant().toEpochMilli();
    }

    private static int hour(long time, TimeZone zone) {
        Calendar clock = Calendar.getInstance(zone);
        clock.setTimeInMillis(time);
        return clock.get(Calendar.HOUR_OF_DAY);
    }

    public static void main(String[] args) {
        long start = at("2026-12-13T15:30");
        long[] history = new long[ReminderPolicy.LIMIT];
        check(ReminderPolicy.next(start, 0, history, 0, UAE) == -1, "no previous visit");
        check(ReminderPolicy.next(start, start, history, 0, UAE) == start + 48 * H, "48 hours away");
        check(ReminderPolicy.next(start, start - 90 * H, history, 2, UAE) == -1, "two ignored");
        check(ReminderPolicy.next(start, start - 90 * H, history, 1, UAE) == start, "one ignored");
        check(ReminderPolicy.next(start + 50 * H, start + 49 * H, history, 0, UAE) == start + 97 * H,
                "coming back moves the alarm");
        for (String last : new String[]{"2026-12-13T21:00", "2026-12-13T23:59", "2026-12-14T09:59"}) {
            check(ReminderPolicy.next(at(last), at(last), history, 0, UAE) == at("2026-12-16T10:00"), last);
        }
        for (String allowed : new String[]{"2026-12-13T10:00", "2026-12-13T20:59"}) {
            check(ReminderPolicy.next(at(allowed), at(allowed), history, 0, UAE) == at(allowed) + 48 * H, allowed);
        }
        check(ReminderPolicy.next(at("2026-12-15T22:40"), start, history, 0, UAE)
                == at("2026-12-16T10:00"), "late OS delivery respects quiet hours");
        long[] four = {start - 40 * H, start - 80 * H, start - 120 * H, start - 166 * H};
        check(ReminderPolicy.next(start, start - 200 * H, four, 0, UAE) == start + 2 * H,
                "rolling seven-day limit across a new week");
        four[3] = start - 168 * H;
        check(ReminderPolicy.next(start, start - 200 * H, four, 0, UAE) == start, "first entry expires");
        check(ReminderPolicy.message("", "Volt", 0, "Vanta", 180, true).title.equals("180 CR to go for Vanta"),
                "near a car");
        check(ReminderPolicy.message("garage", "Volt", 0, "Vanta", 180, true).route.equals("jobs"),
                "do not repeat the same garage offer");
        check(ReminderPolicy.message("jobs", "Volt", 4250, "", 0, true).body.contains("4,250"),
                "personal best");
        check(ReminderPolicy.message("", "Volt", 0, "Vanta", 201, false).route.equals("return"),
                "no stale jobs or far-off cars");
        // Simulate travel, daylight savings and late OS delivery. Even when users
        // play between alerts the cap applies to every rolling 168-hour period.
        Random random = new Random(4814);
        for (String name : new String[]{"Asia/Dubai", "America/New_York", "Europe/Paris", "Asia/Kathmandu", "Pacific/Auckland"}) {
            TimeZone zone = TimeZone.getTimeZone(name);
            long now = start;
            history = new long[4];
            for (int i = 0; i < 1500; i++) {
                long lastVisit = now - (25 + random.nextInt(80)) * H;
                long due = ReminderPolicy.next(now, lastVisit, history, random.nextInt(2), zone);
                check(due >= now && due >= lastVisit + 48 * H && due >= history[0] + 36 * H, "cooldowns");
                check(due - history[3] >= 168 * H, "at most four");
                check(hour(due, zone) >= 10 && hour(due, zone) < 21, "daytime");
                long delayed = due + random.nextInt(13) * H;
                TimeZone destination = random.nextBoolean() ? UAE : zone;
                long actual = ReminderPolicy.next(delayed, lastVisit, history, 1, destination);
                check(actual >= delayed && hour(actual, destination) >= 10 && hour(actual, destination) < 21,
                        "late delivery or new time zone");
                System.arraycopy(history, 0, history, 1, 3);
                history[0] = actual;
                now = actual + random.nextInt(37) * H;
            }
        }
        System.out.println("REMINDER POLICY: " + checks + " checks passed.");
    }
}
