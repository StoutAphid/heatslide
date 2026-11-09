# HEATSLIDE audio

The public edition plays the original chase_loop.ogg with looping enabled
in scripts/sound.gd. All audio needed for playback is included.

The synthesis recipes in tools/build_audio.py use NumPy, SciPy and SoundFile.
The engine, skid and drift exit recipes are in tools/build_legacy_drift.gd.
The game has separate master, effects and music levels.
