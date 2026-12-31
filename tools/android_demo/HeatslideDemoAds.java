package com.godot.game;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.util.Log;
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
    private static final String TAG = "HeatslideDemoAds";
    private static final String DEMO_UNIT = "ca-app-pub-3940256099942544/5224354917";
    private static final long READY_WINDOW_MILLIS = 55 * 60 * 1000L;
    private static final long LOAD_TIMEOUT_MILLIS = 45000L;
    private static final String RESULT = "rewarded_result";

    private final Handler ui = new Handler(Looper.getMainLooper());
    private final Runnable retryLoad = this::prepareOnUi;
    private volatile long readyUntil;
    private volatile String state = "loading";
    private volatile String diagnostic = "Waiting for the ad SDK";
    private RewardedAd loaded;
    private boolean initializing;
    private boolean initialized;
    private boolean loading;
    private boolean showing;
    private boolean earned;
    private boolean foreground = true;
    private boolean destroyed;
    private int initializationGeneration;
    private int loadGeneration;
    private int failedLoads;
    private long retryAfter;
    private long lastManualRetry;

    public HeatslideDemoAds(Godot godot) {
        super(godot);
        Log.i(TAG, "Google demo rewarded plugin created");
    }

    @Override
    public String getPluginName() { return "HeatslideDemoAds"; }

    @Override
    public Set<SignalInfo> getPluginSignals() {
        // String satisfies both Godot's Java isInstance validation and JNI type map.
        return Collections.singleton(new SignalInfo(RESULT, String.class));
    }

    @Override
    public void onMainResume() {
        foreground = true;
        prepareOnUi();
    }

    @Override
    public void onMainPause() {
        foreground = false;
        ui.removeCallbacks(retryLoad);
    }

    @Override
    public void onMainDestroy() {
        destroyed = true;
        loadGeneration++;
        initializationGeneration++;
        ui.removeCallbacksAndMessages(null);
        loaded = null;
        readyUntil = 0;
    }

    @UsedByGodot
    public void prepareRewarded() { ui.post(this::prepareOnUi); }

    @UsedByGodot
    public void retryRewarded() {
        ui.post(() -> {
            long now = SystemClock.elapsedRealtime();
            if (now - lastManualRetry < 2000L || loading || initializing || showing) return;
            lastManualRetry = now;
            retryAfter = 0;
            ui.removeCallbacks(retryLoad);
            prepareOnUi();
        });
    }

    @UsedByGodot
    public boolean rewardedReady() { return SystemClock.elapsedRealtime() < readyUntil; }

    @UsedByGodot
    public String rewardedStatus() {
        if (rewardedReady()) return "ready";
        return "ready".equals(state) ? "unavailable" : state;
    }

    @UsedByGodot
    public String rewardedDiagnostic() { return diagnostic; }

    private void prepareOnUi() {
        Activity activity = getActivity();
        if (destroyed || !foreground || showing || activity == null || activity.isFinishing()) return;
        if (rewardedReady()) return;
        if (SystemClock.elapsedRealtime() < retryAfter) {
            scheduleRetry();
            return;
        }
        if (initialized) {
            preload();
            return;
        }
        if (initializing) return;
        initializing = true;
        state = "loading";
        diagnostic = "Initializing the Google demo SDK";
        final int generation = ++initializationGeneration;
        Log.i(TAG, diagnostic);
        ui.postDelayed(() -> {
            if (!initializing || initializationGeneration != generation || destroyed) return;
            initializing = false;
            initializationGeneration++;
            fail("Google demo SDK initialization timed out");
        }, 35000L);
        new Thread(() -> {
            try {
                MobileAds.initialize(activity.getApplicationContext(), status -> ui.post(() -> {
                    if (destroyed || initializationGeneration != generation) return;
                    initializing = false;
                    initialized = true;
                    retryAfter = 0;
                    Log.i(TAG, "Google demo SDK initialized");
                    preload();
                }));
            } catch (RuntimeException error) {
                ui.post(() -> {
                    if (destroyed || initializationGeneration != generation) return;
                    initializing = false;
                    fail("Google demo SDK initialization failed: " + error);
                });
            }
        }, "HEATSLIDE ad initialization").start();
    }

    private void preload() {
        Activity activity = getActivity();
        if (destroyed || !foreground || activity == null || activity.isFinishing()
                || loading || showing || rewardedReady()) return;
        if (SystemClock.elapsedRealtime() < retryAfter) {
            scheduleRetry();
            return;
        }
        readyUntil = 0;
        loaded = null;
        loading = true;
        state = "loading";
        diagnostic = "Loading the Google rewarded demo";
        final int generation = ++loadGeneration;
        Log.i(TAG, diagnostic);
        ui.postDelayed(() -> {
            if (!loading || loadGeneration != generation || destroyed) return;
            loading = false;
            loadGeneration++;
            fail("Google rewarded demo request timed out");
        }, LOAD_TIMEOUT_MILLIS);
        try {
            RewardedAd.load(activity, DEMO_UNIT, new AdRequest.Builder().build(), new RewardedAdLoadCallback() {
                @Override
                public void onAdLoaded(RewardedAd ad) {
                    if (destroyed || loadGeneration != generation) return;
                    loading = false;
                    failedLoads = 0;
                    retryAfter = 0;
                    loaded = ad;
                    readyUntil = SystemClock.elapsedRealtime() + READY_WINDOW_MILLIS;
                    state = "ready";
                    diagnostic = "Google rewarded demo ready";
                    Log.i(TAG, diagnostic);
                }

                @Override
                public void onAdFailedToLoad(LoadAdError error) {
                    if (destroyed || loadGeneration != generation) return;
                    loading = false;
                    fail("Load failed [" + error.getDomain() + "/" + error.getCode() + "] "
                            + error.getMessage() + "; response=" + error.getResponseInfo());
                }
            });
        } catch (RuntimeException error) {
            loading = false;
            loadGeneration++;
            fail("Google rewarded demo request failed: " + error);
        }
    }

    private void fail(String message) {
        readyUntil = 0;
        loaded = null;
        state = "unavailable";
        diagnostic = message;
        failedLoads = Math.min(failedLoads + 1, 5);
        long delay = Math.min(60000L, 5000L << (failedLoads - 1));
        retryAfter = SystemClock.elapsedRealtime() + delay;
        Log.w(TAG, message + "; retry in " + (delay / 1000L) + "s while foregrounded");
        scheduleRetry();
    }

    private void scheduleRetry() {
        ui.removeCallbacks(retryLoad);
        if (!destroyed && foreground && !showing) {
            ui.postDelayed(retryLoad, Math.max(500L, retryAfter - SystemClock.elapsedRealtime()));
        }
    }

    @UsedByGodot
    public void showRewarded() {
        ui.post(() -> {
            Activity activity = getActivity();
            RewardedAd ad = loaded;
            boolean ready = rewardedReady();
            loaded = null;
            readyUntil = 0;
            if (destroyed || activity == null || activity.isFinishing() || !ready || ad == null) {
                state = "unavailable";
                diagnostic = "Google rewarded demo became unavailable before showing";
                Log.w(TAG, diagnostic);
                emitSignal(RESULT, "cancelled");
                prepareOnUi();
                return;
            }
            showing = true;
            earned = false;
            state = "loading";
            diagnostic = "Showing the Google rewarded demo";
            ui.removeCallbacks(retryLoad);
            ad.setFullScreenContentCallback(new FullScreenContentCallback() {
                @Override
                public void onAdDismissedFullScreenContent() { complete(earned); }

                @Override
                public void onAdFailedToShowFullScreenContent(AdError error) {
                    Log.w(TAG, "Show failed [" + error.getDomain() + "/" + error.getCode() + "] " + error.getMessage());
                    complete(false);
                }
            });
            try {
                ad.show(activity, reward -> earned = true);
            } catch (RuntimeException error) {
                Log.w(TAG, "Google demo show failed", error);
                complete(false);
            }
        });
    }

    private void complete(boolean granted) {
        if (!showing) return;
        showing = false;
        state = "loading";
        diagnostic = "Google rewarded demo closed; earned=" + granted;
        Log.i(TAG, diagnostic);
        emitSignal(RESULT, granted ? "earned" : "cancelled");
        prepareOnUi();
    }
}
