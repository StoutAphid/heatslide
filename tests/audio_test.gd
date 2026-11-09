extends SceneTree
const Sound = preload("res://scripts/sound.gd")
const Progress = preload("res://scripts/progress.gd")
var checks := 0
var failures := 0
func _initialize() -> void: call_deferred("run_checks")
func check(value: bool, label: String) -> void:
	checks += 1
	if value: print("PASS: " + label)
	else:
		failures += 1
		printerr("FAIL: " + label)
func run_checks() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	sound.build()
	sound.set_suspended(true)
	check(sound.engine.stream_paused and sound.skid.stream_paused and sound.music.stream_paused, "Backgrounding pauses every continuous audio stream")
	var background_cursor: int = sound.cursor
	sound.play("coin")
	check(sound.cursor == background_cursor, "Backgrounded gameplay cannot play delayed pickup or UI effects")
	sound.set_suspended(false)
	check(not sound.engine.stream_paused and not sound.skid.stream_paused and not sound.music.stream_paused, "Returning to the app restores audio without changing saved sound preferences")
	check(sound.pool.size() == 10 and sound.effects.size() == 13, "All original effects load into a bounded ten-voice pool")
	check(sound.engine.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and sound.skid.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Engine and skid assets use genuine continuous loops")
	check(sound.engine.stream.loop_end == roundi(sound.engine.stream.get_length() * sound.engine.stream.mix_rate) and sound.skid.stream.loop_end == roundi(sound.skid.stream.get_length() * sound.skid.stream.mix_rate), "Imported compressed driving loops repeat the full decoded recording")
	check(sound.music.stream.loop and sound.music.stream.get_length() > 1.0 and Sound.MUSIC.resource_path.ends_with("chase_loop.ogg"), "Original electronic loop loads and loops from its beginning")
	sound.music.play(sound.music.stream.get_length() - 0.12)
	await create_timer(0.4).timeout
	check(sound.music.playing and sound.music.get_playback_position() < 1.0, "Real music playback wraps from the fade-out tail back into the fade-in without stopping")
	sound.music.play(0)
	check(sound.engine.stream.mix_rate == 22050 and absf(sound.engine.stream.get_length() - 0.4) < 0.001 and sound.effects.coin.mix_rate == 44100, "Original engine recording is restored while event effects remain unchanged")
	sound.set_preferences(true, 1, 0.55)
	sound.update(2, 1, 0, true)
	check(sound.music.volume_db < sound.engine.volume_db + 3 and sound.music.volume_db > -40 and sound.engine.volume_db > -45, "Default music stays in the background alongside the continuous engine")
	sound.select_car(1)
	sound.update(1, 1, 0, true)
	var coupe_pitch: float = sound.engine.pitch_scale
	sound.select_car(3)
	sound.update(1, 1, 0, true)
	check(sound.engine.pitch_scale < coupe_pitch * 0.95 and sound.engine.pitch_scale > coupe_pitch * 0.85, "Cars retain subtle engine voices without extreme pitch shifts")
	sound.update(1, 1, 0.5, true)
	check(sound.skid.volume_db > -45, "A real slide brings tyre audio into the mix")
	check(sound.skid.stream.mix_rate == 22050 and absf(sound.skid.stream.get_length() - 0.35) < 0.001 and sound.skid.volume_db == -29, "Approved drift recording and response remain intact at the raised phone mix")
	sound.set_preferences(true, 0.5, 0.5, 0.5)
	sound.update(2, 1, 0.5, true)
	var mix_bus := AudioServer.get_bus_index(Sound.EFFECTS_BUS)
	check(sound.engine.volume_db <= -27 and sound.music.volume_db < -26 and sound.skid.volume_db == -29, "Equal 50 percent sliders retain balanced background music and the approved driving loops")
	check(sound.music.volume_db > sound.engine.volume_db + AudioServer.get_bus_volume_db(mix_bus) and sound.music.volume_db < sound.engine.volume_db + AudioServer.get_bus_volume_db(mix_bus) + 8, "Equal slider gains keep the music audible without its previous large lead over the engine")
	sound.play("damage")
	var cue: AudioStreamPlayer = sound.pool[(sound.cursor - 1) % sound.pool.size()]
	check(cue.volume_db <= -12, "Impact cues use the raised effects mix")
	var mix := {"engine_db": sound.engine.volume_db, "skid_db": sound.skid.volume_db, "music_db": sound.music.volume_db, "cue_db": cue.volume_db, "effects_db": AudioServer.get_bus_volume_db(mix_bus), "master_db": AudioServer.get_bus_volume_db(0)}
	var report := FileAccess.open("res://qa/audio-mix-gains.json", FileAccess.WRITE)
	report.store_string(JSON.stringify(mix, "  "))
	report.close()
	sound.set_preferences(true, 1, 1, 1)
	sound.update(2, 1, 0.5, true)
	sound.play("coin")
	var full_cue: AudioStreamPlayer = sound.pool[(sound.cursor - 1) % sound.pool.size()]
	check(sound.music.volume_db <= -20 and full_cue.volume_db > sound.music.volume_db + 8, "At all sliders 100 percent, pickup and impact cues have clear headroom over background music")
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 0.5
	AudioServer.add_bus_effect(0, capture)
	capture.clear_buffer()
	sound.cooldowns.clear()
	for kind in sound.effects: sound.play(kind)
	await create_timer(0.16).timeout
	var samples := capture.get_buffer(capture.get_frames_available())
	var peak := 0.0
	for sample in samples: peak = maxf(peak, maxf(absf(sample.x), absf(sample.y)))
	check(not samples.is_empty() and peak <= 0.90, "Real full-volume overlapping music/effects mix stays below clipping")
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	sound.update(2, 0, 0, false)
	check(sound.music.volume_db < -25, "Title and garage music use the same background balance")
	sound.set_preferences(true, 1, 0.55, 0)
	sound.update(2, 1, 0.5, true)
	var effects_bus := AudioServer.get_bus_index(Sound.EFFECTS_BUS)
	check(AudioServer.is_bus_mute(effects_bus) and sound.music.bus != Sound.EFFECTS_BUS and sound.music.volume_db > -40, "Effects zero mutes engine, tyres and one-shots while music stays audible")
	var muted_cursor: int = sound.cursor
	sound.play("coin")
	check(sound.cursor == muted_cursor and sound.engine.bus == Sound.EFFECTS_BUS and sound.skid.bus == Sound.EFFECTS_BUS and sound.pool.all(func(player): return player.bus == Sound.EFFECTS_BUS), "Every effect routes through the effects control and muted cues stay silent")
	sound.set_preferences(true, 1, 0.55, 0.5)
	check(not AudioServer.is_bus_mute(effects_bus) and absf(AudioServer.get_bus_volume_db(effects_bus) - linear_to_db(0.5)) < 0.01, "Restoring Effects volume applies the actual requested gain")
	sound.set_preferences(true, 1, 0)
	sound.update(2, 1, 0, true)
	check(sound.music.volume_db <= -65 and sound.engine.volume_db > -45, "Zero music volume leaves driving effects audible")
	sound.set_preferences(true, 1, 0.55)
	sound.update(2, 1, 0, true)
	var music_level: float = sound.music.volume_db
	sound.update(2, 0, 0, false, false, true)
	check(sound.engine.volume_db <= -60 and sound.music.volume_db < music_level - 5, "Pause quiets the car and ducks background music")
	var played := sound.cursor
	sound.play("crash")
	sound.play("crash")
	sound.play("crash")
	check(sound.cursor == played + 1, "A simultaneous pile-up cannot stack repeated identical crash sounds")
	sound.update(0.2, 0, 0, false)
	sound.play("crash")
	check(sound.cursor == played + 2, "Separated impacts can sound again after the short limiter interval")
	sound.set_preferences(false, 1, 1)
	played = sound.cursor
	sound.play("coin")
	check(AudioServer.is_bus_mute(0) and sound.cursor == played, "Sound off mutes every channel and rejects new effects")
	var p := Progress.new()
	p.save_path = "res://qa/music-setting-test.cfg"
	p.credits = 10000000000
	p.music_volume = 0.25
	p.effects_volume = 0.4
	p.volume = 0.65
	p.save()
	var loaded := Progress.new()
	loaded.save_path = p.save_path
	loaded.load_save()
	check(is_equal_approx(loaded.music_volume, 0.25) and is_equal_approx(loaded.volume, 0.65) and is_equal_approx(loaded.effects_volume, 0.4) and loaded.credits == 10000000000, "Master, music and effects levels persist without changing the test wallet")
	var legacy := ConfigFile.new()
	legacy.set_value("progress", "credits", 321)
	legacy.save(p.save_path)
	loaded.load_save()
	check(loaded.effects_volume == 1 and loaded.credits == 321, "Older saves default Effects to full volume without changing credits")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(p.save_path))
	for player in sound.pool + [sound.engine, sound.skid, sound.music]:
		player.stop()
		player.stream = null
	sound.queue_free()
	await process_frame
	await create_timer(0.06).timeout
	print("AUDIO: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
