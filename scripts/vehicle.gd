extends RefCounted
const RADIUS := 20.0
const SHIELD_DURATION := 8.0
const IMPACT_PROTECTION_DURATION := 1.25
const DRIFT_BOOST_DURATION := 1.25
const DRIFT_BOOST_POWER := 1.30
var position := Vector2.ZERO
var previous_position := Vector2.ZERO
var previous_heading := -PI / 2.0
var motion_ready := false
var body_half_length := 40.0
var body_half_width := 25.0
var velocity := Vector2.ZERO
var heading := -PI / 2.0
var speed := 430.0
var turn_rate := 3.6
var steering_gain := 3.6
var grip := 3.8
var acceleration := 800.0
var power_bonus := 0.0
var steering := 0.0
var slip := 0.0
var health := 2
var invulnerable := 0.0
var shield := 0.0
var nitro := 0.0
var scrape_cooldown := 0.0
var distance_driven := 0.0
var control_sensitivity := 1.0
var drift_boost := 0.0
var stability_assist := false
var drift_boost_duration := DRIFT_BOOST_DURATION
var coin_radius := 36.0
var magnet_scale := 1.0
var nitro_duration := 2.0
var magnet_duration := 6.0

func configure(spec: Resource, upgrades: Array = [0, 0, 0]) -> void:
	body_half_length = spec.body_half_length
	body_half_width = spec.body_half_width
	var packages: Array[int] = [0, 0, 0]
	for i in mini(upgrades.size(), packages.size()): packages[i] = int(upgrades[i] > 0)
	speed = spec.speed * (1.0 + 0.08 * packages[0])
	turn_rate = spec.turn_rate
	steering_gain = spec.steering_gain
	grip = spec.grip
	acceleration = spec.acceleration * (1.0 + 0.25 * packages[0])
	power_bonus = 0.0
	drift_boost_duration = 1.8 if packages[1] else DRIFT_BOOST_DURATION
	nitro_duration = 3.0 if packages[2] else 2.0
	magnet_duration = 8.0 if packages[2] else 6.0
	coin_radius = 36.0
	magnet_scale = 1.0

func forward() -> Vector2:
	return Vector2.from_angle(heading)

func step(delta: float, desired: Vector2, active: bool, throttle := true) -> void:
	previous_position = position
	previous_heading = heading
	motion_ready = true
	invulnerable = maxf(0.0, invulnerable - delta)
	shield = maxf(0.0, shield - delta)
	nitro = maxf(0.0, nitro - delta)
	drift_boost = maxf(0.0, drift_boost - delta)
	scrape_cooldown = maxf(0.0, scrape_cooldown - delta)
	var angular := 0.0
	if active and desired.length_squared() > 0.0001:
		var response := pow(clampf(control_sensitivity, 0.6, 1.6), 1.25)
		var limit := turn_rate * response
		angular = clampf(angle_difference(heading, desired.angle()) * steering_gain * response, -limit, limit) * minf(1.0, desired.length())
	heading = wrapf(heading + angular * delta, -PI, PI)
	steering = move_toward(steering, angular / turn_rate, delta * 8.0)
	var f := forward()
	var power := 1.38 if nitro > 0.0 else (DRIFT_BOOST_POWER if drift_boost > 0 else 1.0)
	var target_speed := speed * power if throttle else 0.0
	var longitudinal := move_toward(velocity.dot(f), target_speed, acceleration * delta)
	var lateral := velocity - f * velocity.dot(f)
	var lateral_grip := grip if absf(angular) > 0.4 else grip * 2.2
	# Gentle corrections settle the player without removing intentional hard slides.
	if stability_assist and absf(angular) < 1.4: lateral_grip *= 1.25
	lateral *= exp(-lateral_grip * delta)
	velocity = (f * longitudinal + lateral).limit_length(maxf(speed * 1.5, target_speed))
	position += velocity * delta
	distance_driven += velocity.length() * delta
	slip = absf(angle_difference(heading, velocity.angle())) if velocity.length() > 60.0 else 0.0

func take_hit() -> String:
	if invulnerable > 0.0:
		return "protected"
	if nitro > 0.0:
		invulnerable = 0.25
		return "nitro"
	if shield > 0.0:
		shield = 0.0
		invulnerable = 0.5
		return "shield"
	health -= 1
	invulnerable = IMPACT_PROTECTION_DURATION
	velocity *= 0.55
	return "wreck" if health <= 0 else "damage"

func collect(kind: String) -> void:
	match kind:
		"shield": shield = SHIELD_DURATION + power_bonus
		"nitro": nitro = nitro_duration
