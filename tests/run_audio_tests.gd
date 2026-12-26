extends SceneTree
## Run with: godot --headless --path . --script res://tests/run_audio_tests.gd

const STEP := 1.0 / 60.0

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_test_engine_loops()
	_test_band_weights()
	_test_engine_pitch()
	await _test_car()
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures else 0)


func check(what: String, ok: bool) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAILED: " + what)


func _test_engine_loops() -> void:
	for profile in CarAudio.PROFILES:
		for rpm in CarAudio.BANDS:
			for load_name: String in ["on", "off"]:
				var path := "res://assets/audio/engine/%s_%d_%s.wav" % [profile, rpm, load_name]
				var loop: AudioStreamWAV = load(path)
				check(path + " loops", loop != null and loop.loop_mode == AudioStreamWAV.LOOP_FORWARD)
				# Anything but whole engine cycles would break the phase lock.
				check(path + " has whole cycles", (loop.loop_end + 1) % CarAudio.SAMPLES_PER_CYCLE == 0)


func _test_band_weights() -> void:
	for i in CarAudio.BANDS.size():
		var weights := CarAudio.band_weights(CarAudio.BANDS[i])
		check("only band %d at its own speed" % i, weights[i] == 1.0 and weights.count(0.0) == 5)
	check("below the first band", CarAudio.band_weights(300)[0] == 1.0)
	check("above the last band", CarAudio.band_weights(7600)[-1] == 1.0)
	var between := CarAudio.band_weights(1800)
	check("two bands in between", between[1] > 0.5 and between[2] > 0.5 and between.count(0.0) == 4)


func _test_engine_pitch() -> void:
	# At 3000 rpm there are 25 engine cycles per second.
	var samples_per_second := CarAudio.engine_pitch(3000) * CarAudio.LOOP_RATE
	check("pitch", is_equal_approx(samples_per_second / CarAudio.SAMPLES_PER_CYCLE, 25.0))


func _test_car() -> void:
	var car: CarAudio = load("res://scenes/audio/car_audio.tscn").instantiate()
	car.engine_profile = &"saab_900_turbo"
	root.add_child(car)
	await process_frame
	car.set_physics_process(false)
	check("profile loaded", car._engine_on[0].stream.resource_path.contains("saab_900_turbo"))

	settle(car)
	check("silent when off", loudest(car._engine_on + car._engine_off) <= CarAudio.SILENT_DB)

	car.rpm = 3300
	car.throttle = 1.0
	car.speed = 20.0
	car.wheel_slip = PackedFloat32Array([0.2, 0.2, 0.2, 8.0])
	settle(car)
	check("throttle opens the loaded loops", loudest(car._engine_on) > -20 and loudest(car._engine_off) < -50)
	check("slide heard on its own side", car._slide_rear[1].volume_db > -10 and car._slide_rear[0].volume_db < -50)
	check("front does not slide", loudest(car._slide_front) < -50)
	check("rolls on gravel", loudest(car._roll_gravel) > -15 and loudest(car._roll_grass) < -50)

	car.surface = &"grass"
	settle(car)
	check("rolls on grass", loudest(car._roll_grass) > -15 and loudest(car._roll_gravel) < -50)

	car.wheel_load = PackedFloat32Array([0, 0, 0, 0])
	settle(car)
	var tyres := car._roll_gravel + car._roll_grass + car._slide_front + car._slide_rear
	check("no tyre noise in the air", loudest(tyres) < -50)

	car.boost = 0.9
	settle(car)
	check("turbo whistles", car._whistle.volume_db > -25)
	car.throttle = 0.0
	car._physics_process(STEP)
	check("turbo sighs on lift-off", car._release.playing)
	car.impact(0.5)
	car.shift()
	check("one-shots play", car._impact.playing and car._shift.playing)
	car.queue_free()
	await process_frame


func settle(car: CarAudio) -> void:
	for i in 180:
		car._physics_process(STEP)


func loudest(players: Array[AudioStreamPlayer]) -> float:
	return players.map(func(p: AudioStreamPlayer) -> float: return p.volume_db).max()
