class_name Car
extends RigidBody3D
## A drivable car. Origin on the ground midway between the axles, facing -Z.
## Set spec before adding it to the tree. Drive it through controls and shift().

signal gear_changed(gear: int)
## A crash or hard landing, 0 to 1.
signal impacted(strength: float)

const GROUND_LAYER := 1
const CAR_LAYER := 2
const LOOSE_OBJECT_LAYER := 4
const AUDIO_SCENE := "res://scenes/audio/car_audio.tscn"
const SUBSTEPS := 4
const WHEEL_INERTIA := 1.1
const DRIVETRAIN_EFFICIENCY := 0.9
const RAY_ABOVE_HUB := 0.4
const LAUNCH_RPM := 2600.0
const RPM_PER_RADS := 60.0 / TAU

@export var spec: CarSpec

var controls := DriverControls.new()
var stage: Stage
var automatic := true
## 0 lets the car spin freely, 1 helps the most.
var assist := 0.5
## Holds the car still while the engine can be revved, as during a countdown.
var controls_locked := false

## Front left, front right, rear left, rear right.
var wheels: Array[CarWheel] = []
var gear := 1
var engine_rpm := 0.0
var boost := 0.0
## What the engine and brakes actually get, after the automatic gearbox has had its say.
var throttle := 0.0
var brake := 0.0

var _shift_timer := 0.0
var _limiter_timer := 0.0
var _reverse_timer := 0.0
var _bumps := FastNoiseLite.new()
var _surfaces := {}
var _previous_velocity := Vector3.ZERO
var _model: Node3D
var _steering_wheel: Node3D
var _steering_wheel_rest: Basis
var _brake_lights: Array[StandardMaterial3D] = []
var _reverse_lights: Array[StandardMaterial3D] = []
var _audio: Node


func _ready() -> void:
	add_to_group("car")
	collision_layer = CAR_LAYER
	collision_mask = GROUND_LAYER | LOOSE_OBJECT_LAYER
	mass = spec.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(
		0, spec.centre_of_mass_height, spec.wheelbase * (0.5 - spec.front_weight)
	)
	inertia = Vector3(1.6, 1.7, 0.4) * spec.mass
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.05
	can_sleep = false
	continuous_cd = true
	engine_rpm = spec.idle_rpm
	_bumps.frequency = 0.35
	_add_collision()
	_add_wheels()
	_add_model()
	_add_audio()


## Forward speed in m/s, negative in reverse.
func forward_speed() -> float:
	return -global_basis.z.dot(linear_velocity)


## Angle in radians between where the car points and where it goes. Positive when the nose
## points left of the direction of travel.
func drift_angle() -> float:
	var flat := Vector2(global_basis.x.dot(linear_velocity), forward_speed())
	return atan2(flat.x, flat.y) if flat.length() > 2.0 else 0.0


## Where the driver's eyes are, in the car's space.
func eye_position() -> Vector3:
	var eye := _model.find_child("DriverEye", true, false) as Node3D
	if eye == null:
		return Vector3(-0.36, 1.18, 0.2)
	return global_transform.affine_inverse() * eye.global_position


func shift(direction: int) -> void:
	if controls_locked:
		return
	_set_gear(clampi(gear + direction, -1, spec.gear_ratios.size()))


## Put the car somewhere, standing still in first gear.
func reset_to(at: Transform3D) -> void:
	global_transform = at.orthonormalized()
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_previous_velocity = Vector3.ZERO
	boost = 0.0
	engine_rpm = spec.idle_rpm
	_shift_timer = 0.0
	for wheel in wheels:
		wheel.spin = 0.0
		wheel.compression = 0.0
	if gear != 1:
		gear = 1
		gear_changed.emit(gear)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_detect_impact()
	_read_controls(delta)
	_update_suspension(delta)
	_update_drivetrain_and_tyres(delta)
	_apply_air_drag()
	_apply_assist()
	_update_model(delta)
	_update_audio()


func _detect_impact() -> void:
	var change := (linear_velocity - _previous_velocity).length()
	_previous_velocity = linear_velocity
	# Tyres and springs cannot change the speed this much in one tick.
	if change > 0.8:
		var strength := clampf(change / 8.0, 0.0, 1.0)
		impacted.emit(strength)
		if _audio != null:
			_audio.impact(strength)


func _read_controls(delta: float) -> void:
	throttle = clampf(controls.throttle, 0.0, 1.0)
	brake = clampf(controls.brake, 0.0, 1.0)
	_shift_timer = maxf(_shift_timer - delta, 0.0)
	if controls_locked:
		brake = 1.0
	elif automatic:
		_drive_automatic(delta)

	# Less lock at speed makes the car calm, but catching a slide needs all of it.
	var speed := absf(forward_speed())
	var countersteer := smoothstep(0.1, 0.5, drift_angle() * signf(controls.steer))
	var calm := lerpf(1.0, 0.65, clampf(speed / 40.0, 0.0, 1.0))
	var limit := deg_to_rad(spec.max_steer_degrees) * lerpf(calm, 1.0, countersteer)
	var angle := -clampf(controls.steer, -1.0, 1.0) * limit
	for wheel in wheels:
		wheel.steer_angle = angle if wheel.is_front else 0.0


func _drive_automatic(delta: float) -> void:
	var speed := forward_speed()
	# Holding the brake at a standstill selects reverse, and then the pedals swap.
	if gear > 0:
		var wants_reverse := brake > 0.3 and throttle < 0.1 and speed < 0.5
		_reverse_timer = _reverse_timer + delta if wants_reverse else 0.0
		if _reverse_timer > 0.4:
			_set_gear(-1)
	elif gear == 0 or (throttle > 0.1 and speed > -0.5):
		_set_gear(1)
	if gear < 0:
		var pedal := throttle
		throttle = brake
		brake = pedal
		return
	if _shift_timer > 0.0:
		return

	# Judged by road speed, so that wheelspin does not make the gearbox hunt.
	var up_rpm := spec.max_rpm * lerpf(0.5, 0.92, throttle)
	var road_rpm := absf(speed) / spec.wheel_radius * RPM_PER_RADS
	var on_limiter := engine_rpm > spec.max_rpm * 0.97 and throttle > 0.5
	_limiter_timer = _limiter_timer + delta if on_limiter else 0.0
	if gear < spec.gear_ratios.size():
		if road_rpm * spec.ratio(gear) > up_rpm or _limiter_timer > 0.6:
			_limiter_timer = 0.0
			_set_gear(gear + 1)
			return
	if gear > 1 and road_rpm * spec.ratio(gear - 1) < up_rpm * 0.68:
		_set_gear(gear - 1)


func _set_gear(new_gear: int) -> void:
	if new_gear == gear:
		return
	gear = new_gear
	_shift_timer = spec.shift_time
	_reverse_timer = 0.0
	gear_changed.emit(gear)


func _update_suspension(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var up := global_basis.y
	var reach := RAY_ABOVE_HUB + spec.wheel_radius + spec.travel_down
	for wheel in wheels:
		var origin := to_global(wheel.mount + Vector3.UP * RAY_ABOVE_HUB)
		var query := PhysicsRayQueryParameters3D.create(origin, origin - up * reach, GROUND_LAYER, [get_rid()])
		var hit := space.intersect_ray(query)
		wheel.in_contact = not hit.is_empty()
		var previous := wheel.compression
		if not wheel.in_contact:
			wheel.compression = move_toward(previous, -spec.travel_down, 2.0 * delta)
			wheel.load_force = 0.0
			continue
		wheel.contact_point = hit.position
		wheel.contact_normal = hit.normal
		wheel.surface = _surface_at(hit.position)
		var bump := _bumps.get_noise_2d(hit.position.x * 3.0, hit.position.z * 3.0) * wheel.surface.roughness
		var distance := origin.distance_to(hit.position) - bump
		wheel.compression = maxf(RAY_ABOVE_HUB + spec.wheel_radius - distance, -spec.travel_down)
		var rate := clampf((wheel.compression - previous) / delta, -3.0, 3.0)
		wheel.load_force = wheel.static_load + wheel.spring * wheel.compression + wheel.damper * rate
		# Bump stop
		wheel.load_force += wheel.spring * 6.0 * maxf(wheel.compression - spec.travel_up, 0.0)

	for i: int in [0, 2]:
		var stiffness := spec.anti_roll_front if i == 0 else spec.anti_roll_rear
		var transfer := stiffness * (wheels[i].compression - wheels[i + 1].compression)
		wheels[i].load_force += transfer
		wheels[i + 1].load_force -= transfer
	for wheel in wheels:
		wheel.load_force = maxf(wheel.load_force, 0.0) if wheel.in_contact else 0.0
		if wheel.load_force > 0.0:
			apply_force(wheel.contact_normal * wheel.load_force, wheel.contact_point - global_position)


func _surface_at(point: Vector3) -> Surface:
	var id := stage.surface_at(point) if stage != null else &"gravel"
	if not _surfaces.has(id):
		_surfaces[id] = Surface.named(id)
	return _surfaces[id]


func _update_drivetrain_and_tyres(delta: float) -> void:
	var step := delta / SUBSTEPS
	var velocities: Array[Vector2] = []
	var directions: Array[Vector3] = []
	var com := to_global(center_of_mass)
	for wheel in wheels:
		wheel.force = Vector2.ZERO
		wheel.slip = 0.0
		var forward := (-global_basis.z).rotated(global_basis.y, wheel.steer_angle)
		if wheel.in_contact:
			forward = forward.slide(wheel.contact_normal).normalized()
		var at := wheel.contact_point - com
		var velocity := linear_velocity + angular_velocity.cross(at)
		directions.append(forward)
		velocities.append(Vector2(velocity.dot(forward), velocity.dot(forward.cross(wheel.contact_normal))))

	# The handbrake also presses the clutch, since the wheel has no clutch pedal.
	var clutch_in := _shift_timer > 0.0 or controls_locked or controls.handbrake > 0.5
	var ratio := 0.0 if clutch_in else spec.ratio(gear)
	_update_boost(delta)
	for n in SUBSTEPS:
		var axle_torque := _engine_step(ratio, step) * ratio * DRIVETRAIN_EFFICIENCY
		for i in wheels.size():
			_step_wheel(wheels[i], wheels[i ^ 1], velocities[i], axle_torque, ratio, step)

	for i in wheels.size():
		var wheel := wheels[i]
		if not wheel.in_contact:
			wheel.slip_speed = 0.0
			continue
		wheel.slip_speed = Vector2(wheel.spin * spec.wheel_radius - velocities[i].x, velocities[i].y).length()
		var force := wheel.force / SUBSTEPS
		wheel.force = force
		var right := directions[i].cross(wheel.contact_normal)
		apply_force(directions[i] * force.x + right * force.y, wheel.contact_point - global_position)


func _update_boost(delta: float) -> void:
	if spec.turbo_gain <= 0.0:
		return
	var target := throttle * smoothstep(spec.turbo_start_rpm, spec.turbo_full_rpm, engine_rpm)
	# Boost builds slowly and vanishes quickly.
	var time := spec.turbo_lag if target > boost else 0.15
	boost = lerpf(boost, target, 1.0 - exp(-delta * 2.0 / time))


## Updates engine speed and returns engine torque in Nm.
func _engine_step(ratio: float, step: float) -> float:
	if ratio == 0.0:
		var free := throttle * spec.max_rpm if _shift_timer <= 0.0 else spec.idle_rpm
		engine_rpm = lerpf(engine_rpm, maxf(free, spec.idle_rpm), 1.0 - exp(-step * 6.0))
		return 0.0
	var driven := 0.0
	for wheel in wheels:
		driven += wheel.spin * 0.5 * (spec.front_drive if wheel.is_front else 1.0 - spec.front_drive)
	var coupled := driven * ratio * RPM_PER_RADS
	# The clutch slips on its own when pulling away.
	var clutch_rpm := lerpf(spec.idle_rpm, LAUNCH_RPM, throttle)
	engine_rpm = lerpf(engine_rpm, clampf(coupled, clutch_rpm, spec.max_rpm * 1.05), 1.0 - exp(-step * 40.0))
	if coupled > spec.max_rpm:
		return -60.0
	var pull := spec.torque_at(maxf(coupled, clutch_rpm)) * (1.0 + spec.turbo_gain * boost)
	var drag := (12.0 + 0.009 * coupled) * smoothstep(spec.idle_rpm, spec.idle_rpm * 2.0, coupled)
	return pull * throttle - drag * (1.0 - throttle)


func _step_wheel(
	wheel: CarWheel, partner: CarWheel, velocity: Vector2, axle_torque: float, ratio: float, step: float
) -> void:
	var radius := spec.wheel_radius
	var share := spec.front_drive if wheel.is_front else 1.0 - spec.front_drive
	var torque := axle_torque * share * 0.5
	var inertia_now := WHEEL_INERTIA
	if share > 0.0:
		torque -= spec.differential_lock * (wheel.spin - partner.spin) * 0.5
		inertia_now += spec.engine_inertia * ratio * ratio * share * 0.5

	var brake_share := spec.brake_front if wheel.is_front else 1.0 - spec.brake_front
	var braking := spec.brake_torque * brake * brake_share * 0.5
	if not wheel.is_front:
		braking += spec.handbrake_torque * controls.handbrake * 0.5

	if wheel.load_force > 0.0:
		var force := wheel.tyre_force(wheel.spin, radius, velocity)
		# Treating the tyre force implicitly keeps the wheel stable at low speed.
		var stiffness := maxf((wheel.tyre_force(wheel.spin + 0.05, radius, velocity).x - force.x) / 0.05, 0.0)
		inertia_now += step * radius * stiffness
		torque -= force.x * radius
		braking += wheel.surface.rolling_resistance * wheel.load_force * radius
	wheel.spin += torque / inertia_now * step
	wheel.spin = move_toward(wheel.spin, 0.0, braking / inertia_now * step)
	if wheel.load_force > 0.0:
		wheel.force += wheel.tyre_force(wheel.spin, radius, velocity)


func _apply_air_drag() -> void:
	apply_central_force(-linear_velocity * linear_velocity.length() * 0.6 * spec.drag_area)


## Slows a spin that is getting away from the driver, without steering for them.
func _apply_assist() -> void:
	var angle := drift_angle()
	var yaw := angular_velocity.dot(global_basis.y)
	if angle * yaw <= 0.0 or forward_speed() < 3.0:
		return
	var strength := smoothstep(deg_to_rad(18), deg_to_rad(50), absf(angle)) * assist * 6.0
	apply_torque(-global_basis.y * yaw * inertia.y * strength)


func _add_collision() -> void:
	var shape := BoxShape3D.new()
	var clearance := 0.28
	shape.size = Vector3(spec.size.x, spec.size.y - clearance, spec.size.z)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = clearance + shape.size.y / 2
	add_child(collision)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = 0.3


func _add_wheels() -> void:
	for i in 4:
		var wheel := CarWheel.new()
		wheel.is_front = i < 2
		wheel.side = -1.0 if i % 2 == 0 else 1.0
		wheel.mount = Vector3(
			wheel.side * (spec.track_front if wheel.is_front else spec.track_rear) / 2,
			spec.wheel_radius,
			spec.wheelbase / 2 * (-1.0 if wheel.is_front else 1.0)
		)
		var share := spec.front_weight if wheel.is_front else 1.0 - spec.front_weight
		var corner_mass := spec.mass * share / 2
		wheel.static_load = corner_mass * 9.8
		wheel.spring = corner_mass * pow(TAU * spec.ride_frequency, 2)
		wheel.damper = 2.0 * spec.damping_ratio * sqrt(wheel.spring * corner_mass)
		wheel.surface = _surface_at(Vector3.ZERO)
		wheels.append(wheel)


func _add_model() -> void:
	_model = spec.model.instantiate() if spec.model != null else PlaceholderCar.build(spec)
	add_child(_model)
	for i in 4:
		wheels[i].visual = _model.find_child(["WheelFL", "WheelFR", "WheelRL", "WheelRR"][i], true, false)
	_steering_wheel = _model.find_child("SteeringWheel", true, false)
	if _steering_wheel != null:
		_steering_wheel_rest = _steering_wheel.basis
	_brake_lights = _own_lights("BrakeLight", Color("ff2a1a"))
	_reverse_lights = _own_lights("ReverseLight", Color("fff4dc"))


## Gives this car its own copy of a lamp material, so that lighting it leaves other cars alone.
func _own_lights(material_name: String, color: Color) -> Array[StandardMaterial3D]:
	var lights: Array[StandardMaterial3D] = []
	for node: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for i in node.mesh.get_surface_count():
			var original := node.mesh.surface_get_material(i) as StandardMaterial3D
			if original == null or original.resource_name != material_name:
				continue
			var light: StandardMaterial3D = original.duplicate()
			# Lit through the lens pattern, so that the lamp does not turn into a flat patch.
			light.emission = color
			light.emission_texture = light.albedo_texture
			light.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
			node.set_surface_override_material(i, light)
			lights.append(light)
	return lights


func _update_model(delta: float) -> void:
	for wheel in wheels:
		wheel.rotation = wrapf(wheel.rotation - wheel.spin * delta, -PI, PI)
		wheel.visual.position = wheel.mount + Vector3.UP * wheel.compression
		wheel.visual.basis = Basis(Vector3.UP, wheel.steer_angle) * Basis(Vector3.RIGHT, wheel.rotation)
	if _steering_wheel != null:
		# Turns as far as the player's own wheel does.
		_steering_wheel.basis = _steering_wheel_rest * Basis(Vector3.BACK, -controls.steer * PI / 2)
	for light in _brake_lights:
		light.emission_enabled = brake > 0.05
		light.emission_energy_multiplier = 1.5
	for light in _reverse_lights:
		light.emission_enabled = gear < 0


func _add_audio() -> void:
	if not ResourceLoader.exists(AUDIO_SCENE):
		return
	_audio = load(AUDIO_SCENE).instantiate()
	_audio.engine_profile = spec.id
	add_child(_audio)
	gear_changed.connect(func(_gear: int) -> void: _audio.shift())


func _update_audio() -> void:
	if _audio == null:
		return
	var slips := PackedFloat32Array()
	var loads := PackedFloat32Array()
	for wheel in wheels:
		slips.append(wheel.slip_speed)
		loads.append(wheel.load_force / wheel.static_load)
	_audio.rpm = engine_rpm
	_audio.throttle = 0.0 if _shift_timer > 0.0 or engine_rpm > spec.max_rpm else throttle
	_audio.boost = boost
	_audio.speed = linear_velocity.length()
	_audio.wheel_slip = slips
	_audio.wheel_load = loads
	_audio.surface = wheels[2].surface.sound
