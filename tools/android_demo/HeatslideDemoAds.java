package com.godot.game;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.FullScreenContentCallback;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdLoadCallback;
import java.util.Collections;
import java.util.Set;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.SignalInfo;
import org.godotengine.godot.plugin.UsedByGodot;

/** Google's rewarded demo placement for the private build. */
public final class HeatslideDemoAds extends GodotPlugin {
    private static final String DEMO_UNIT = "ca-app-pub-3940256099942544/5224354917";
    private static final long READY_WINDOW_MILLIS = 55 * 60 * 1000L;
    private static final String RESULT = "rewarded_result";

    private final Handler ui = new Handler(Looper.getMainLooper());
    private volatile long readyUntil;
    private RewardedAd loaded;
    private boolean initializing;
    private boolean initialized;
    private boolean loading;
    private boolean showing;
    private boolean earned;
    private long retryAfter;

    public HeatslideDemoAds(Godot godot) { super(godot); }

    @Override
    public String getPluginName() { return "HeatslideDemoAds"; }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        return Collections.singleton(new SignalInfo(RESULT, Boolean.class));
    }

    @UsedByGodot
    public void prepareRewarded() { ui.post(this::prepareOnUi); }

    private void prepareOnUi() {
        Activity activity = getActivity();
        if (activity == null || activity.isFinishing()) return;
        if (initialized) {
            preload();
        } else if (!initializing) {
            initializing = true;
            new Thread(() -> MobileAds.initialize(activity.getApplicationContext(), status -> ui.post(() -> {
                initialized = true;
                preload();
            })), "HEATSLIDE ad initialization").start();
        }
    }

    @UsedByGodot
    public boolean rewardedReady() { return SystemClock.elapsedRealtime() < readyUntil; }

    private void preload() {
        Activity activity = getActivity();
        if (activity == null || activity.isFinishing() || loading || showing || rewardedReady()
                || SystemClock.elapsedRealtime() < retryAfter) return;
        readyUntil = 0;
        loaded = null;
        loading = true;
        RewardedAd.load(activity, DEMO_UNIT, new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
            @Override
            public void onAdLoaded(RewardedAd ad) {
                loading = false;
                loaded = ad;
                readyUntil = SystemClock.elapsedRealtime() + READY_WINDOW_MILLIS;
            }

            @Override
            public void onAdFailedToLoad(LoadAdError error) {
                loading = false;
                retryAfter = SystemClock.elapsedRealtime() + 15000;
            }
        });
    }

    @UsedByGodot
    public void showRewarded() {
        ui.post(() -> {
            Activity activity = getActivity();
            RewardedAd ad = loaded;
            boolean ready = rewardedReady();
            loaded = null;
            readyUntil = 0;
            if (activity == null || activity.isFinishing() || !ready || ad == null) {
                emitSignal(RESULT, false);
                preload();
                return;
            }
            showing = true;
            earned = false;
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() { complete(earned); }

                @Override
                public void onAdFailedToShowFullScreenContent(AdError error) { complete(false); }
            });
            ad.show(activity, reward -> earned = true);
        });
    }

    private void complete(boolean granted) {
        if (!showing) return;
        showing = false;
        emitSignal(RESULT, granted);
        preload();
    }
}
