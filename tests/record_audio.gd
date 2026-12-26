extends SceneTree
## Records the real game mix of a short scripted drive, to listen to or measure:
## godot --headless --path . --script res://tests/record_audio.gd -- volvo_240 out.wav

const IDLE := 850.0
const LIMIT := 6200.0
## Metres per second per engine revolution per minute, in each gear.
const GEARS := [0.0021, 0.0036, 0.0052, 0.0068]

var _audio: CarAudio
var _recorder := AudioEffectRecord.new()
var _path: String
var _time := 0.0
var _gear := 0
var _shifting := 0.0
var _speed := 0.0
var _rpm := IDLE
var _boost := 0.0
var _landed := false
var _turbo := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := StringName(args[0]) if args.size() > 0 else &"volvo_240"
	_path = args[1] if args.size() > 1 else "user://drive.wav"
	seed(1)
	_turbo = String(profile).contains("turbo")
	AudioServer.add_bus_effect(0, _recorder)
	_audio = load("res://scenes/audio/car_audio.tscn").instantiate()
	_audio.engine_profile = profile
	root.add_child(_audio)
	root.add_child(Camera3D.new())
	root.add_child(load("res://scenes/audio/forest_ambience.tscn").instantiate())
	_recorder.set_recording_active(true)


func _physics_process(delta: float) -> bool:
	_time += delta
	var wants_throttle := 0.0
	var slip := PackedFloat32Array([0.2, 0.2, 0.3, 0.3])
	var load_now := PackedFloat32Array([1, 1, 1, 1])
	var surface := &"gravel"
	if _time < 5.0:  # standing still, two blips
		wants_throttle = 1.0 if fmod(_time, 1.5) > 1.2 and _time > 1.5 else 0.0
	elif _time < 17.0:  # accelerating through the gears
		wants_throttle = 1.0
		var spin := clampf(1.0 - _speed / 9.0, 0.0, 1.0) * 8.0
		slip = PackedFloat32Array([0.2, 0.2, 0.4 + spin, 0.4 + spin])
	elif _time < 20.0:  # lifting off, front tyres ploughing into the bend
		slip = PackedFloat32Array([5.0, 7.0, 0.5, 0.5])
		load_now = PackedFloat32Array([0.9, 1.7, 0.4, 1.0])
	elif _time < 24.0:  # long slide with the rear out
		wants_throttle = 0.8
		slip = PackedFloat32Array([1.2, 1.5, 7.0, 9.0])
		load_now = PackedFloat32Array([0.6, 1.4, 0.7, 1.5])
	elif _time < 26.0:  # over a crest, and down again
		wants_throttle = 0.6
		if _time < 24.7:
			load_now = PackedFloat32Array([0, 0, 0, 0])
		elif not _landed:
			_landed = true
			_audio.impact(0.8)
	elif _time < 28.5:  # two wheels on the verge
		wants_throttle = 0.4
		surface = &"grass"
	elif _time > 33.0:
		_recorder.set_recording_active(false)
		_recorder.get_recording().save_to_wav(_path)
		print("Saved " + _path)
		return true

	_shifting = maxf(_shifting - delta, 0.0)
	var driving := _time >= 5.0
	var throttle := 0.0 if _shifting > 0.0 or _rpm > LIMIT else wants_throttle
	if driving:
		_speed = clampf(_speed + (throttle * (7.0 - _gear * 1.3) - 0.6 - (1.0 - throttle) * 1.6) * delta, 0.0, 40.0)
		if _rpm > 5700.0 and _gear < 3 and _shifting == 0.0:
			_gear += 1
			_shifting = 0.22
			_audio.shift()
		elif _rpm < 2300.0 and _gear > 0 and _shifting == 0.0:
			_gear -= 1
			_shifting = 0.22
			_audio.shift()
	var wheels: float = maxf(_speed / GEARS[_gear], IDLE + throttle * 1700.0)
	var target: float = wheels if driving else lerpf(IDLE, 4500.0, throttle)
	_rpm = lerpf(_rpm, target, 1.0 - exp(-delta * 10.0))
	if _turbo:
		var pressure := throttle * clampf((_rpm - 1800.0) / 1500.0, 0.0, 1.0)
		_boost = lerpf(_boost, pressure, 1.0 - exp(-delta * (2.0 if pressure > _boost else 6.0)))
	_audio.rpm = _rpm
	_audio.throttle = throttle
	_audio.boost = _boost
	_audio.speed = _speed
	_audio.wheel_slip = slip
	_audio.wheel_load = load_now
	_audio.surface = surface
	return false
