class_name CarAudio
extends Node3D
## Everything the player hears from their own car. The car sets the fields below
## every physics step and calls shift() and impact() when those things happen.
##
## The wheel has no real force feedback, so the tyres are mixed to be readable:
## front tyres that slide sound dull and grinding, rear tyres bright and rushing,
## and each side of the car is heard on its own side.

const AUDIO := "res://assets/audio/"
const PROFILES: Array[StringName] = [
	&"volvo_240", &"volvo_740_turbo", &"saab_900_turbo", &"toyota_celica"
]
## These two match tools/audio/generate.py. Every engine loop holds the same
## number of samples per engine cycle, so one pitch fits all of them and they
## stay in phase while fading into each other.
const BANDS: Array[int] = [800, 1400, 2200, 3300, 4700, 6500]
const SAMPLES_PER_CYCLE := 2048
const LOOP_RATE := 44100.0

const FRONT := [0, 1]
const REAR := [2, 3]
const SILENT_DB := -80.0
## Tyres scrubbing slower than this (m/s) are just rolling.
const SLIP_START := 0.8
const SLIP_FULL := 9.0

## Engine speed in revolutions per minute.
var rpm := 0.0
## What the engine really gets, 0 to 1. Zero during a shift or at the limiter.
var throttle := 0.0
## Turbo pressure, 0 to 1. Always 0 in a car without a turbo.
var boost := 0.0
## Metres per second, never negative.
var speed := 0.0
## Speed between tyre and ground in m/s. Order: FL, FR, RL, RR.
var wheel_slip := PackedFloat32Array([0, 0, 0, 0])
## 1 is the load when parked, 0 a wheel in the air. Order: FL, FR, RL, RR.
var wheel_load := PackedFloat32Array([1, 1, 1, 1])
## &"grass" for anything soft beside the road. The rest sounds like gravel.
var surface := &"gravel"
var engine_profile := &"volvo_240":
	set(value):
		if not value in PROFILES:
			push_warning("No engine sound for %s" % value)
			value = PROFILES[0]
		var changed := value != engine_profile
		engine_profile = value
		if changed and is_node_ready():
			_load_engine()

var _engine_on: Array[AudioStreamPlayer] = []
var _engine_off: Array[AudioStreamPlayer] = []
var _whistle: AudioStreamPlayer
var _release: AudioStreamPlayer
var _wind: AudioStreamPlayer
var _shift: AudioStreamPlayer
var _impact: AudioStreamPlayer
var _stones: Array[AudioStreamPlayer] = []
## One of each per side of the car: left, right.
var _roll_gravel: Array[AudioStreamPlayer] = []
var _roll_grass: Array[AudioStreamPlayer] = []
var _slide_front: Array[AudioStreamPlayer] = []
var _slide_rear: Array[AudioStreamPlayer] = []

var _load := 0.0
var _boost_peak := 0.0
var _grass := 0.0
var _slip := PackedFloat32Array([0, 0, 0, 0])
var _contact := PackedFloat32Array([1, 1, 1, 1])


func _ready() -> void:
	for i in BANDS.size():
		_engine_on.append(_player(&"Engine"))
		_engine_off.append(_player(&"Engine"))
	_load_engine()
	_whistle = _loop("engine/turbo_whistle", &"Engine")
	_release = _player(&"Engine", "engine/turbo_release")
	_shift = _player(&"Engine", "car/gear_shift")
	_impact = _player(&"Tyres")
	_impact.stream = _variants("car/impact_%d", 3)
	_wind = _loop("car/wind", &"Ambience")
	for bus: StringName in [&"TyresLeft", &"TyresRight"]:
		_roll_gravel.append(_loop("tyres/roll_gravel", bus))
		_roll_grass.append(_loop("tyres/roll_grass", bus))
		_slide_front.append(_loop("tyres/slide_front", bus))
		_slide_rear.append(_loop("tyres/slide_rear", bus))
		var stones := _player(bus)
		stones.stream = _variants("tyres/stone_%d", 5)
		stones.max_polyphony = 4
		_stones.append(stones)


## Call when a gear change starts.
func shift() -> void:
	_shift.volume_db = -9.0
	_shift.play()


## Call for a hard landing, a suspension that bottoms out or a crash. 0 to 1.
func impact(strength: float) -> void:
	if strength <= 0.0:
		return
	_impact.volume_db = lerpf(-20.0, -2.0, sqrt(minf(strength, 1.0)))
	_impact.play()


func _physics_process(delta: float) -> void:
	_update_engine(delta)
	_update_turbo(delta)
	_update_tyres(delta)
	var wind := clampf(speed / 45.0, 0.0, 1.0)
	_set_level(_wind, 0.3 * wind * wind)
	_wind.pitch_scale = 0.7 + 0.6 * wind


func _update_engine(delta: float) -> void:
	_load = lerpf(_load, clampf(throttle, 0.0, 1.0), 1.0 - exp(-delta * 25.0))
	var weights := band_weights(rpm)
	var revs := clampf((rpm - BANDS[0]) / (BANDS[-1] - BANDS[0]), 0.0, 1.0)
	var running := clampf(rpm / 500.0, 0.0, 1.0)
	var on := running * lerpf(0.55, 1.0, revs) * pow(_load, 0.6)
	var off := running * lerpf(0.38, 0.5, revs) * pow(1.0 - _load, 0.6)
	var pitch := maxf(engine_pitch(rpm), 0.05)
	# The audio thread must not mix with only some of the pitches changed,
	# or the loops would slowly drift out of phase.
	AudioServer.lock()
	for i in BANDS.size():
		_engine_on[i].pitch_scale = pitch
		_engine_off[i].pitch_scale = pitch
	AudioServer.unlock()
	for i in BANDS.size():
		_set_level(_engine_on[i], weights[i] * on)
		_set_level(_engine_off[i], weights[i] * off)


func _update_turbo(delta: float) -> void:
	var spin := clampf(boost, 0.0, 1.0)
	_set_level(_whistle, 0.035 * pow(spin, 1.5))
	_whistle.pitch_scale = 0.55 + 0.75 * spin + 0.1 * clampf(rpm / 6500.0, 0.0, 1.0)
	_boost_peak = maxf(spin, _boost_peak - delta * 1.5)
	if throttle < 0.2 and _boost_peak > 0.35:
		_release.volume_db = linear_to_db(0.2 * _boost_peak)
		_release.pitch_scale = randf_range(0.93, 1.07)
		_release.play()
		_boost_peak = 0.0
	elif throttle < 0.2:
		_boost_peak = 0.0


func _update_tyres(delta: float) -> void:
	# Quick to rise so a slide is heard at once, slower to fall.
	for i in 4:
		_slip[i] = _approach(_slip[i], slide_amount(wheel_slip[i]), delta, 30.0, 9.0)
		_contact[i] = _approach(_contact[i], clampf(wheel_load[i], 0.0, 2.0), delta, 40.0, 40.0)
	_grass = _approach(_grass, 1.0 if surface == &"grass" else 0.0, delta, 12.0, 12.0)
	var rolling := clampf(speed / 30.0, 0.0, 1.3)
	for side in 2:
		var front: int = FRONT[side]
		var rear: int = REAR[side]
		var pressed := sqrt((_contact[front] + _contact[rear]) / 2.0)
		var roll := 0.55 * pow(rolling, 0.8) * pressed
		_set_level(_roll_gravel[side], roll * (1.0 - _grass))
		_set_level(_roll_grass[side], 0.9 * roll * _grass)
		_roll_gravel[side].pitch_scale = 0.7 + 0.45 * rolling
		_roll_grass[side].pitch_scale = 0.7 + 0.45 * rolling

		var soft := lerpf(1.0, 0.45, _grass)
		_set_level(_slide_front[side], 0.75 * soft * _slip[front] * sqrt(_contact[front]))
		_set_level(_slide_rear[side], 0.75 * soft * _slip[rear] * sqrt(_contact[rear]))
		_slide_front[side].pitch_scale = 0.8 + 0.35 * _slip[front]
		_slide_rear[side].pitch_scale = 0.8 + 0.35 * _slip[rear]
		_throw_stones(side, delta, rolling)


func _throw_stones(side: int, delta: float, rolling: float) -> void:
	var grip := minf(_contact[FRONT[side]] + _contact[REAR[side]], 1.0)
	var spray := maxf(_slip[FRONT[side]], _slip[REAR[side]])
	var per_second := (2.5 * rolling * rolling + 9.0 * spray) * grip * (1.0 - _grass)
	if randf() < per_second * delta:
		var stones := _stones[side]
		stones.volume_db = randf_range(-26.0, -11.0) + 4.0 * minf(rolling, 1.0)
		stones.play()


## How loud each loop in BANDS plays at this engine speed.
static func band_weights(at_rpm: float) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	weights.resize(BANDS.size())
	for i in BANDS.size() - 1:
		if at_rpm <= BANDS[i + 1] or i == BANDS.size() - 2:
			var t := clampf(inverse_lerp(BANDS[i], BANDS[i + 1], at_rpm), 0.0, 1.0)
			weights[i] = pow(1.0 - t, 0.6)
			weights[i + 1] = pow(t, 0.6)
			break
	return weights


## Two crankshaft turns per engine cycle.
static func engine_pitch(at_rpm: float) -> float:
	return at_rpm / 120.0 * SAMPLES_PER_CYCLE / LOOP_RATE


## 0 while rolling, 1 in a full slide.
static func slide_amount(slip: float) -> float:
	return pow(clampf(inverse_lerp(SLIP_START, SLIP_FULL, slip), 0.0, 1.0), 0.6)


static func _approach(from: float, to: float, delta: float, up: float, down: float) -> float:
	return lerpf(from, to, 1.0 - exp(-delta * (up if to > from else down)))


static func _set_level(player: AudioStreamPlayer, level: float) -> void:
	player.volume_db = maxf(linear_to_db(level), SILENT_DB)


func _load_engine() -> void:
	for i in BANDS.size():
		var path := "%sengine/%s_%d_" % [AUDIO, engine_profile, BANDS[i]]
		_engine_on[i].stream = load(path + "on.wav")
		_engine_off[i].stream = load(path + "off.wav")
	AudioServer.lock()
	for player: AudioStreamPlayer in _engine_on + _engine_off:
		player.volume_db = SILENT_DB
		player.play()
	AudioServer.unlock()


func _player(bus: StringName, sound := "") -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	if sound:
		player.stream = load(AUDIO + sound + ".wav")
	add_child(player)
	return player


## A loop that always runs, silent until something raises its level. Starting at
## a random place keeps the left and right copies from sounding like one.
func _loop(sound: String, bus: StringName) -> AudioStreamPlayer:
	var player := _player(bus, sound)
	player.volume_db = SILENT_DB
	player.play(randf() * player.stream.get_length())
	return player


func _variants(pattern: String, count: int) -> AudioStreamRandomizer:
	var stream := AudioStreamRandomizer.new()
	for i in count:
		stream.add_stream(-1, load(AUDIO + pattern % (i + 1) + ".wav"))
	stream.random_pitch = 1.15
	return stream
