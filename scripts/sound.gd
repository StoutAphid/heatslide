extends Node
const EFFECTS_BUS := "HeatslideEffects"
const MUSIC_CHASE_DB := -21.0
const MUSIC_MENU_DB := -26.0
const MUSIC_PAUSE_DB := -33.0
const ENGINE := preload("res://assets/audio/engine.wav")
const SKID := preload("res://assets/audio/skid.wav")
const MUSIC := preload("res://assets/audio/chase_loop.ogg")
const EFFECTS := {
	"coin": preload("res://assets/audio/coin.wav"), "click": preload("res://assets/audio/click.wav"),
	"crash": preload("res://assets/audio/crash.wav"), "damage": preload("res://assets/audio/damage.wav"),
	"wreck": preload("res://assets/audio/wreck.wav"), "shield": preload("res://assets/audio/shield.wav"),
	"shield_break": preload("res://assets/audio/shield_break.wav"), "nitro": preload("res://assets/audio/nitro.wav"),
	"drift_exit": preload("res://assets/audio/drift_exit.wav"), "shockwave": preload("res://assets/audio/shockwave.wav"),
	"spikes": preload("res://assets/audio/spikes.wav"), "magnet": preload("res://assets/audio/magnet.wav"),
	"reward": preload("res://assets/audio/reward.wav")}
var enabled := true
var suspended := false
var engine: AudioStreamPlayer
var skid: AudioStreamPlayer
var music: AudioStreamPlayer
var pool: Array[AudioStreamPlayer] = []
var effects: Dictionary = EFFECTS
var cooldowns: Dictionary = {}
var cursor := 0
var car_voice := 1.0
var last_volume := -1.0
var last_enabled := false
var music_level := 0.55
var effects_level := 1.0
var last_effects_level := -1.0

func set_preferences(on: bool, volume: float, music_volume := 0.55, effects_volume := 1.0) -> void:
	enabled = on
	music_level = clampf(music_volume, 0, 1)
	effects_level = clampf(effects_volume, 0, 1)
	if not is_equal_approx(last_effects_level, effects_level):
		var bus := _effects_bus()
		AudioServer.set_bus_mute(bus, effects_level <= 0.001)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(0.001, effects_level)))
		last_effects_level = effects_level
	if on == last_enabled and is_equal_approx(volume, last_volume): return
	last_enabled = on
	last_volume = volume
	AudioServer.set_bus_mute(0, not on or volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))

func _effects_bus() -> int:
	var index := AudioServer.get_bus_index(EFFECTS_BUS)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, EFFECTS_BUS)
		AudioServer.set_bus_send(index, "Master")
	return index

func _loop(source: AudioStreamWAV) -> AudioStreamWAV:
	var stream: AudioStreamWAV = source.duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	# Imported WAVs may be compressed; byte count is not decoded sample count.
	stream.loop_end = roundi(source.get_length() * source.mix_rate)
	return stream

func build() -> void:
	if engine != null: return
	var protected := false
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i).resource_name == "HEATSLIDE Peak Limit": protected = true
	if not protected:
		var limiter := AudioEffectHardLimiter.new()
		limiter.resource_name = "HEATSLIDE Peak Limit"
		limiter.pre_gain_db = 0
		limiter.ceiling_db = -1
		AudioServer.add_bus_effect(0, limiter)
	_effects_bus()
	engine = AudioStreamPlayer.new()
	engine.bus = EFFECTS_BUS
	engine.stream = _loop(ENGINE)
	engine.volume_db = -65
	add_child(engine)
	engine.play()
	skid = AudioStreamPlayer.new()
	skid.bus = EFFECTS_BUS
	skid.stream = _loop(SKID)
	skid.volume_db = -65
	add_child(skid)
	skid.play()
	music = AudioStreamPlayer.new()
	var track: AudioStreamOggVorbis = MUSIC.duplicate()
	track.loop = true
	track.loop_offset = 0.0
	music.stream = track
	# Start at the saved menu level and follow game state from here.
	music.volume_db = MUSIC_MENU_DB + linear_to_db(maxf(0.001, music_level))
	add_child(music)
	music.play()
	for i in 10:
		var player := AudioStreamPlayer.new()
		player.bus = EFFECTS_BUS
		add_child(player)
		pool.append(player)

func select_car(index: int) -> void:
	car_voice = [1.0, 1.04, 0.98, 0.94, 1.02, 1.06][clampi(index, 0, 5)]

func set_suspended(value: bool) -> void:
	suspended = value
	for player in [engine, skid, music]:
		if player != null: player.stream_paused = value
	if value:
		for player in pool: player.stop()

func update(delta: float, speed_ratio: float, slip: float, driving: bool, nitro_active := false, paused := false) -> void:
	for key in cooldowns: cooldowns[key] = maxf(0, cooldowns[key] - delta)
	if engine == null: return
	var audible := enabled and driving and not suspended
	var motor_gain := lerpf(-34, -27, clampf(speed_ratio, 0, 1.2))
	engine.volume_db = move_toward(engine.volume_db, motor_gain if audible else -65.0, delta * 90)
	engine.pitch_scale = lerpf(engine.pitch_scale, car_voice * (0.8 + speed_ratio * 0.75 + (0.3 if nitro_active else 0.0)), minf(1, delta * 5))
	# Restore the prior tyre loop and response, keeping the balanced effects level.
	skid.volume_db = move_toward(skid.volume_db, -29.0 if audible and slip > 0.22 else -65.0, delta * 110)
	skid.pitch_scale = 0.8 + speed_ratio * 0.3
	var background := MUSIC_CHASE_DB if driving else (MUSIC_PAUSE_DB if paused else MUSIC_MENU_DB)
	var music_gain := background + linear_to_db(maxf(0.001, music_level)) if music_level > 0.001 and enabled and not suspended else -70.0
	music.volume_db = move_toward(music.volume_db, music_gain, delta * 35)

func play(kind: String, gain := 0.0) -> void:
	if not enabled or suspended or effects_level <= 0.001 or pool.is_empty() or not effects.has(kind) or cooldowns.get(kind, 0.0) > 0: return
	cooldowns[kind] = 0.07 if kind in ["coin", "crash", "click"] else 0.12
	var player := pool[cursor % pool.size()]
	cursor += 1
	player.stream = effects[kind]
	player.pitch_scale = [0.98, 1.0, 1.025][cursor % 3]
	player.volume_db = -12.0 + gain
	player.play()
