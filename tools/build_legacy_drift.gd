extends SceneTree
# Re-render the original engine, tyre loop and clean-exit cue.
const RATE := 22050

func _initialize() -> void:
	var entries := [["engine", "engine", true], ["skid", "skid", true], ["drift_exit", "nitro", false]]
	for entry in entries:
		var kind: String = entry[1]
		var duration := 0.4 if kind == "engine" else 0.35
		var count := int(duration * RATE)
		var bytes := PackedByteArray()
		bytes.resize(count * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 187
		for i in count:
			var t := float(i) / RATE
			var phase := t / duration
			var envelope := 1.0 if entry[2] else pow(1.0 - phase, 2.0) * minf(1.0, t * 180)
			var value: float
			if kind == "engine":
				value = sin(TAU * 82.5 * t) * 0.55 + sin(TAU * 165 * t) * 0.25 + sin(TAU * 330 * t) * 0.1
			elif kind == "skid":
				value = rng.randf_range(-0.4, 0.4) + sin(TAU * 1200 * t) * 0.15
			else:
				value = rng.randf_range(-0.45, 0.45) + sin(TAU * 180 * t * (1 + phase)) * 0.3
			bytes.encode_s16(i * 2, int(clampf(value * envelope, -1, 1) * 24000))
		var stream := AudioStreamWAV.new()
		stream.format = AudioStreamWAV.FORMAT_16_BITS
		stream.mix_rate = RATE
		stream.data = bytes
		var path: String = "res://assets/audio/" + entry[0] + ".wav"
		if stream.save_to_wav(path) != OK:
			quit(1)
			return
	print("Restored original engine, tyre loop and clean-exit sound.")
	quit()
