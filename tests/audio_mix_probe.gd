extends SceneTree
const Sound = preload("res://scripts/sound.gd")
var capture := AudioEffectCapture.new()
var sound: Node

func _initialize() -> void: call_deferred("run_probe")

func record(music_level: float, effects_level: float, slip: float, engine_only := false) -> PackedVector2Array:
	sound.set_preferences(true, 0.5, music_level, effects_level)
	sound.update(2, 1, slip, true)
	if engine_only: sound.skid.volume_db = -80
	await create_timer(0.15).timeout
	capture.clear_buffer()
	await create_timer(1.2).timeout
	return capture.get_buffer(capture.get_frames_available())

func measure(frames: PackedVector2Array) -> Dictionary:
	var energy := 0.0
	var peak := 0.0
	for frame in frames:
		energy += frame.length_squared()
		peak = maxf(peak, maxf(absf(frame.x), absf(frame.y)))
	return {"rms": sqrt(energy / maxf(1, frames.size() * 2)), "peak": peak, "frames": frames.size()}

func run_probe() -> void:
	sound = Sound.new()
	root.add_child(sound)
	sound.build()
	capture.buffer_length = 4
	AudioServer.add_bus_effect(0, capture)
	var engine := measure(await record(0, 0.5, 0, true))
	var music := measure(await record(0.5, 0, 0))
	var drift := measure(await record(0.5, 0.5, 0.6))
	capture.clear_buffer()
	for kind in ["coin", "crash", "shield", "nitro", "damage", "shockwave"]:
		sound.update(0.2, 1, 0.6, true)
		sound.play(kind)
		await create_timer(0.2).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	var action := measure(frames)
	var passed: bool = engine.rms > 0.00001 and music.rms > engine.rms * 1.5 and action.peak < 0.25 and action.frames > 10000
	var report := {"sliders": "Master/Music/Effects 50%", "engine_only": engine, "music_only": music, "drifting_mix": drift, "busy_mix": action, "passed": passed}
	var file := FileAccess.open("res://qa/audio-balance-measured.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(report, "  "))
	file.close()
	var bytes := PackedByteArray()
	bytes.resize(frames.size() * 4)
	for i in frames.size():
		bytes.encode_s16(i * 4, int(clampf(frames[i].x, -1, 1) * 32767))
		bytes.encode_s16(i * 4 + 2, int(clampf(frames[i].y, -1, 1) * 32767))
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.stereo = true
	clip.mix_rate = int(AudioServer.get_mix_rate())
	clip.data = bytes
	clip.save_to_wav("res://qa/audio-balance-preview.wav")
	print("AUDIO MIX: music %.1f dB above engine, busy peak %.1f dBFS, %s" % [linear_to_db(music.rms / maxf(engine.rms, 0.000001)), linear_to_db(maxf(action.peak, 0.000001)), "PASS" if passed else "FAIL"])
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	sound.free()
	await process_frame
	quit(0 if passed else 1)
