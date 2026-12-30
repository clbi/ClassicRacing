class_name DriverInput
extends Node
## Turns the wheel, a game controller or the keyboard into DriverControls, and shakes the wheel.

const KEYBOARD_STEER_SPEED := 2.5
const VIBRATION_INTERVAL := 0.05

var car: Car

var _bindings := WheelBindings.load_saved()
var _key_steer := 0.0
var _shift_held := {}
var _vibration_timer := 0.0
var _jolt := 0.0


func _ready() -> void:
	car.impacted.connect(func(strength: float) -> void: _jolt = maxf(_jolt, strength))


func _physics_process(delta: float) -> void:
	var device := _bindings.device()
	var wheel_steer := _bindings.read(device, "steer_right") - _bindings.read(device, "steer_left")
	var key_target := _keys(KEY_RIGHT, KEY_D) - _keys(KEY_LEFT, KEY_A)
	_key_steer = move_toward(_key_steer, key_target, KEYBOARD_STEER_SPEED * delta)

	var controls := car.controls
	controls.steer = clampf(GameSettings.shape_steering(wheel_steer) + _key_steer, -1.0, 1.0)
	controls.throttle = maxf(_bindings.read(device, "throttle"), _keys(KEY_UP, KEY_W))
	controls.brake = maxf(_bindings.read(device, "brake"), _keys(KEY_DOWN, KEY_S))
	controls.handbrake = maxf(_bindings.read(device, "handbrake"), _keys(KEY_SPACE, KEY_SPACE))

	if _just_pressed("up", _gear_lever(device, "up", KEY_E)):
		car.shift(1)
	if _just_pressed("down", _gear_lever(device, "down", KEY_Q)):
		car.shift(-1)
	_vibrate(device, delta)


## False for the buttons the player has given a job while driving.
func is_free_button(index: int) -> bool:
	for binding: ControlBinding in _bindings.controls.values():
		if binding != null and binding.kind == ControlBinding.Kind.BUTTON and binding.index == index:
			return false
	return true


func _exit_tree() -> void:
	for device in Input.get_connected_joypads():
		Input.stop_joy_vibration(device)


func _keys(a: Key, b: Key) -> float:
	return 1.0 if Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b) else 0.0


func _gear_lever(device: int, direction: String, key: Key) -> bool:
	return (
		_bindings.read(device, "paddle_" + direction) > 0.5
		or _bindings.read(device, "stick_" + direction) > 0.5
		or Input.is_physical_key_pressed(key)
	)


func _just_pressed(id: String, pressed: bool) -> bool:
	var before: bool = _shift_held.get(id, false)
	_shift_held[id] = pressed
	return pressed and not before


## The wheel has no real resistance, so the road is felt through its two motors:
## the weak one for the gravel, the strong one for sliding front wheels and knocks.
func _vibrate(device: int, delta: float) -> void:
	_vibration_timer -= delta
	if device < 0 or _vibration_timer > 0.0:
		return
	_vibration_timer = VIBRATION_INTERVAL
	var texture := 0.0
	var sliding := 0.0
	for wheel in car.wheels:
		if wheel.in_contact:
			texture += wheel.surface.roughness * 8.0 * clampf(absf(car.forward_speed()) / 25.0, 0.0, 1.0)
			if wheel.is_front:
				sliding += smoothstep(1.0, 2.5, wheel.slip) * clampf(wheel.slip_speed / 6.0, 0.0, 1.0) * 0.25
	var weak := clampf(texture, 0.0, 1.0) * GameSettings.vibration
	var strong := clampf(sliding + _jolt, 0.0, 1.0) * GameSettings.vibration
	_jolt = move_toward(_jolt, 0.0, 0.25)
	Input.start_joy_vibration(device, weak, strong, VIBRATION_INTERVAL * 3.0)
