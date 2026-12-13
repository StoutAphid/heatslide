package com.godot.game;

import android.content.SharedPreferences;
import android.os.Bundle;
import android.util.Log;
import com.google.firebase.analytics.FirebaseAnalytics;
import com.google.firebase.analytics.FirebaseAnalytics.ConsentStatus;
import com.google.firebase.analytics.FirebaseAnalytics.ConsentType;
import java.util.EnumMap;
import java.util.Iterator;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;
import org.json.JSONException;
import org.json.JSONObject;

/** Private playtest only. The SDK also defaults to off in the Android manifest. */
public final class HeatslideAnalytics extends GodotPlugin {
    private static final String TAG = "HeatslideAnalytics";
    private static final String CHOICE = "share_v1";
    private SharedPreferences preferences;
    private FirebaseAnalytics analytics;
    private boolean enabled;

    public HeatslideAnalytics(Godot godot) { super(godot); }

    @Override
    public String getPluginName() { return TAG; }

    @UsedByGodot
    public String privacyState() {
        if (getActivity() == null) return "unavailable";
        preferences = getActivity().getSharedPreferences("heatslide_playtest", 0);
        String choice = preferences.getString(CHOICE, "ask");
        if ("yes".equals(choice) && !configure(true)) return "unavailable";
        return choice;
    }

    @UsedByGodot
    public boolean setSharing(String choice) {
        if (preferences == null || !("yes".equals(choice) || "no".equals(choice))) return false;
        boolean allow = "yes".equals(choice);
        if ((allow || enabled) && !configure(allow)) return false;
        preferences.edit().putString(CHOICE, choice).apply();
        return true;
    }

    private boolean configure(boolean allow) {
        enabled = false;
        try {
            if (analytics == null) analytics = FirebaseAnalytics.getInstance(getActivity());
            if (!allow) analytics.setAnalyticsCollectionEnabled(false);
            EnumMap<ConsentType, ConsentStatus> consent = new EnumMap<>(ConsentType.class);
            consent.put(ConsentType.ANALYTICS_STORAGE, allow ? ConsentStatus.GRANTED : ConsentStatus.DENIED);
            consent.put(ConsentType.AD_STORAGE, ConsentStatus.DENIED);
            consent.put(ConsentType.AD_USER_DATA, ConsentStatus.DENIED);
            consent.put(ConsentType.AD_PERSONALIZATION, ConsentStatus.DENIED);
            analytics.setConsent(consent);
            if (allow) analytics.setAnalyticsCollectionEnabled(true);
            else {
                analytics.resetAnalyticsData();
                preferences.edit().remove("first_chase").remove("second_car_ready").apply();
            }
            enabled = allow;
            return true;
        } catch (RuntimeException error) {
            Log.w(TAG, "Analytics unavailable", error);
            return false;
        }
    }

    @UsedByGodot
    public void recordEvent(String name, String json) {
        if (!enabled || analytics == null) return;
        boolean once = "first_chase".equals(name) || "second_car_ready".equals(name);
        if (once && preferences.getBoolean(name, false)) return;
        try {
            JSONObject params = new JSONObject(json);
            Bundle values = new Bundle();
            for (Iterator<String> keys = params.keys(); keys.hasNext();) {
                String key = keys.next();
                Object value = params.get(key);
                if (value instanceof String) values.putString(key, (String) value);
                else if (value instanceof Number) values.putLong(key, ((Number) value).longValue());
            }
            analytics.logEvent(name, values);
            if (once) preferences.edit().putBoolean(name, true).apply();
        } catch (JSONException | RuntimeException error) {
            Log.w(TAG, "Analytics event skipped", error);
        }
    }
}
