"""Create HEATSLIDE's original synthesis-based audio; no sampled recordings.

Requires numpy, scipy and soundfile to rebuild. The shipped game only loads the
rendered assets. Notes, rhythms, envelopes and sounds are composed in this file.
"""
from pathlib import Path
import json
import sys
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "audio"
RATE = 44100
RNG = np.random.default_rng(41602)
REPORT = {}
MUSIC_ONLY = "--music-only" in sys.argv


def time(seconds):
    return np.arange(round(seconds * RATE)) / RATE


def noise(seconds, low=100, high=7000):
    x = RNG.normal(0, .35, round(seconds * RATE))
    return sosfilt(butter(2, [low, high], btype="bandpass", fs=RATE, output="sos"), x)


def env(t, attack=.008, decay=.12):
    return (1 - np.exp(-t / attack)) * np.exp(-t / decay) * np.minimum(1, (t[-1] - t) / .012)


def tone(note, seconds, decay=.18):
    t = time(seconds)
    f = 440 * 2 ** ((note - 69) / 12)
    return (np.sin(2*np.pi*f*t + .5*np.sin(2*np.pi*f*2*t)*np.exp(-t*10))
            + .18*np.sin(2*np.pi*f*2*t)) * env(t, .004, decay)


def save(name, x, peak=.68, loop=False):
    x = np.asarray(x)
    x = x / max(1e-9, abs(x).max()) * peak
    path = OUT / (name + (".ogg" if name == "chase_loop" else ".wav"))
    # Preserve the approved driving sounds. Engine/clean-exit come from the
    # original Godot recipes are in tools/build_legacy_drift.gd.
    if name in ("engine", "skid", "drift_exit") or (MUSIC_ONLY and name != "chase_loop"):
        actual, sample_rate = sf.read(path)
        REPORT[name] = {"seconds": round(len(actual)/sample_rate, 3), "peak": round(float(abs(actual).max()), 4),
                        "rms": round(float(np.sqrt(np.mean(actual*actual))), 4), "loop": loop}
        return x
    if name == "chase_loop":
        with sf.SoundFile(path, mode="w", samplerate=RATE, channels=2, format="OGG", subtype="VORBIS") as stream:
            for start in range(0, len(x), 4096): stream.write(x[start:start+4096])
    else:
        sf.write(path, x, RATE, subtype="PCM_16")
    REPORT[name] = {"seconds": round(len(x)/RATE, 3), "peak": round(float(abs(x).max()), 4),
                    "rms": round(float(np.sqrt(np.mean(x*x))), 4), "loop": loop}
    return x


def add(dest, sound, when, gain=1, pan=0):
    start = round(when * RATE)
    indices = (np.arange(len(sound)) + start) % len(dest)
    if dest.ndim == 2:
        dest[indices, 0] += sound * gain * np.sqrt((1-pan)/2)
        dest[indices, 1] += sound * gain * np.sqrt((1+pan)/2)
    else:
        dest[indices] += sound * gain


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    t = time(2)
    spectrum = np.fft.rfft(RNG.normal(0, 1, len(t)))
    f = np.fft.rfftfreq(len(t), 1/RATE)
    spectrum *= np.exp(-((f - 850)/650)**2)
    breath = np.fft.irfft(spectrum, n=len(t))
    engine = np.tanh(.65*(np.sin(2*np.pi*80*t) + .33*np.sin(2*np.pi*160*t)
                          + .18*np.sin(2*np.pi*240*t)))
    engine *= .86 + .10*np.sin(2*np.pi*5*t)
    save("engine", engine + breath*.3, .58, True)
    skid = np.fft.irfft(np.fft.rfft(RNG.normal(0, .3, len(t))) * ((f>650)&(f<5400)), n=len(t))
    skid = skid * (.85+.12*np.sin(2*np.pi*11*t)) + .035*np.sin(2*np.pi*1160*t)
    save("skid", skid, .48, True)
    effects = {}
    for kind, seconds, bass in [("crash",.48,67),("damage",.26,96),("wreck",.85,48)]:
        u = time(seconds)
        thump = np.sin(2*np.pi*(bass*u + 3.0*(1-np.exp(-u*22)))) * np.exp(-u*12)
        metal = noise(seconds, 350, 6500) * np.exp(-u*17)
        tail = noise(seconds, 70, 1200) * np.exp(-u*5)
        effects[kind] = save(kind, (thump*.8+metal*.8+tail*.35)*np.minimum(1,u*700))
    effects["shield_break"] = save("shield_break", tone(86,.32,.04)*.5 + noise(.32,1800,7500)*env(time(.32),.001,.045)*.5)
    effects["coin"] = save("coin", tone(88,.25,.065)*.65 + tone(95,.25,.10)*.35)
    u = time(.07)
    effects["click"] = save("click", np.sin(2*np.pi*480*u)*env(u,.001,.013)+noise(.07,800,6000)*env(u,.001,.008), .48)
    u = time(.52)
    effects["shield"] = save("shield", (np.sin(2*np.pi*620*u)+.4*np.sin(2*np.pi*930*u))*env(u,.02,.16) + noise(.52,1600,5800)*env(u,.01,.08)*.4)
    for kind, seconds, decay in [("nitro",.65,.24),("drift_exit",.33,.11)]:
        u=time(seconds)
        air=noise(seconds,400,6500)*(.6+.4*np.sin(np.pi*u/seconds))
        rise=np.sin(2*np.pi*(105*u+180*u*u))*.15
        effects[kind]=save(kind,(air+rise)*env(u,.035,decay))
    u=time(.8)
    effects["shockwave"]=save("shockwave", (np.sin(2*np.pi*(46*u+6*(1-np.exp(-u*18))))*.8+noise(.8,80,3500)*.5)*env(u,.006,.16))
    u=time(.3)
    effects["spikes"]=save("spikes", noise(.3,1200,8000)*env(u,.002,.07)+np.sin(2*np.pi*1400*u)*env(u,.001,.04)*.15)
    effects["magnet"]=save("magnet", tone(76,.55,.16)*.7+tone(83,.55,.24)*.35)
    reward=np.zeros(round(.7*RATE))
    for i,note in enumerate([74,77,81]): add(reward,tone(note,.36,.16),i*.085,.6)
    effects["reward"]=save("reward",reward)

    # Original 16-bar / 30-second electronic loop, 128 BPM in D minor.
    beat=60/128
    music=np.zeros((round(64*beat*RATE),2))
    kick_t=time(.32)
    kick=np.sin(2*np.pi*(48*kick_t+2.4*(1-np.exp(-kick_t*35))))*env(kick_t,.001,.065)
    kick+=noise(.32,1800,7000)*env(kick_t,.001,.006)*.14
    sn_t=time(.22)
    snare=(noise(.22,800,7500)*.6 + np.sin(2*np.pi*185*sn_t)*.22)*env(sn_t,.002,.055)
    hat_t=time(.075)
    hat=noise(.075,5500,15000)*env(hat_t,.001,.015)
    roots=[38,34,41,36] # D2, Bb1, F2, C2
    for bar in range(16):
        root=roots[(bar//2)%4]
        for tick in range(8):
            pos=(bar*4+tick*.5)*beat
            add(music,hat,pos,.16 if tick%2 else .11, .25 if tick%2 else -.25)
            if tick%2==0: add(music,kick,pos,.8)
            if tick in (2,6): add(music,snare,pos,.40)
        # Warm sustained sub-bass, without the old bell-like plucked notes.
        bass_t=time(4*beat)
        hz=440*2**((root-69)/12)
        bass=(np.sin(2*np.pi*hz*bass_t)+.18*np.sin(2*np.pi*hz*2*bass_t))
        bass*=np.sin(np.pi*bass_t/(4*beat))**.5
        bass*=.35+.65*(1-np.exp(-(bass_t%beat)*18))
        add(music,bass,bar*4*beat,.14)
        # Airy two-note pad, with sidechain-shaped breathing on each kick.
        pad_t=time(4*beat)
        pad=np.zeros(len(pad_t))
        for n in (root+24,root+31):
            hz=440*2**((n-69)/12)
            pad+=np.sin(2*np.pi*hz*pad_t)+.3*np.sin(2*np.pi*hz*1.001*pad_t)
        pad*=np.sin(np.pi*pad_t/(4*beat))**2 * (.3+.7*(1-np.exp(-(pad_t%beat)*14)))
        add(music,pad,bar*4*beat,.035)
    save("chase_loop",np.tanh(music*1.1),.72,True)
    (ROOT/"qa"/"audio-analysis.json").write_text(json.dumps(REPORT,indent=2), encoding="utf-8")
    (OUT/"README.md").write_text("# Original HEATSLIDE audio\n\nGenerated locally by tools/build_audio.py. No sampled recordings, external music,\npaid services or third-party sound packs are included. The original 30-second\nelectronic loop is 128 BPM. Most WAV effects are 44.1 kHz, 16-bit; music is Ogg Vorbis.\nRebuilding requires numpy, scipy and soundfile; playing the game requires none.\nEngine, skid and clean-exit sounds use the original 22.05 kHz recipes in\ntools/build_legacy_drift.gd. The music uses sustained sub-bass and electronic\nbacking without the rejected bell-like lead/plucked bass.\nThe runtime mix keeps driving loops and event cues below the music at equal\nslider settings. Human listening and phone-speaker feedback should guide the final mix.\n", encoding="utf-8")
    print("Rebuilt electronic backing without bell lead or plucked bass; other audio preserved." if MUSIC_ONLY else f"Rendered {len(REPORT)} original audio assets; classic driving sounds preserved.")


if __name__=="__main__": build()
