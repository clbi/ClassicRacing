extends SceneTree
## Run with: godot --headless --path . --fixed-fps 120 --script res://tests/run_tests.gd

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_test_stepless_pedal()
	_test_on_off_pedal()
	_test_pedal_resting_at_minus_one()
	_test_half_press_is_not_enough()
	_test_pedals_sharing_one_axis()
	_test_wheel_drift_is_ignored()
	_test_axis_wins_over_button()
	await _test_whole_walkthrough()
	await _test_car()
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures else 0)


func check(what: String, ok: bool) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAILED: " + what)


func sweep(detector: ControlDetector, axis: int, from: float, to: float) -> void:
	for i in 21:
		detector.feed_axis(axis, lerpf(from, to, i / 20.0))
	for i in 21:
		detector.feed_axis(axis, lerpf(to, from, i / 20.0))


func _test_stepless_pedal() -> void:
	var d := ControlDetector.new({})
	sweep(d, 5, 0.0, 1.0)
	check("pedal found", d.result != null and d.result.index == 5)
	check("pedal stepless", WheelReport.travel_type(d.result).begins_with("steglös"))
	check("half throttle", is_equal_approx(d.result.value({5: 0.5}, {}), 0.5))


func _test_on_off_pedal() -> void:
	var d := ControlDetector.new({})
	d.feed_axis(5, 1.0)
	check("not found until released", d.result == null)
	d.feed_axis(5, 0.0)
	check("on/off pedal", WheelReport.travel_type(d.result) == "bara av/på")


func _test_pedal_resting_at_minus_one() -> void:
	var d := ControlDetector.new({2: -1.0})
	sweep(d, 2, -1.0, 1.0)
	check("rest and full", d.result.rest == -1.0 and is_equal_approx(d.result.full, 1.0))
	check("released is zero", d.result.value({2: -1.0}, {}) == 0.0)
	check("middle is half", is_equal_approx(d.result.value({2: 0.0}, {}), 0.5))


func _test_half_press_is_not_enough() -> void:
	var d := ControlDetector.new({})
	sweep(d, 1, 0.0, 0.3)
	check("small movement ignored", d.result == null)


func _test_pedals_sharing_one_axis() -> void:
	var throttle := ControlDetector.new({})
	sweep(throttle, 1, 0.0, -1.0)
	var known: Array[ControlBinding] = [throttle.result]
	var brake := ControlDetector.new({}, known)
	sweep(brake, 1, 0.0, -1.0)
	check("throttle not taken for brake", brake.result == null)
	sweep(brake, 1, 0.0, 1.0)
	check("brake on the other half", brake.result != null and brake.result.full > 0.9)


func _test_wheel_drift_is_ignored() -> void:
	var known: Array[ControlBinding] = [
		ControlBinding.axis(0, 0.0, -1.0, 9), ControlBinding.axis(0, 0.0, 1.0, 9)
	]
	var d := ControlDetector.new({}, known)
	sweep(d, 0, 0.0, 1.0)
	check("steering not taken for pedal", d.result == null)


func _test_axis_wins_over_button() -> void:
	var d := ControlDetector.new({})
	d.feed_button(7, true)
	d.feed_axis(4, 1.0)
	d.feed_button(7, false)
	check("waits for the axis", d.result == null)
	d.feed_axis(4, 0.0)
	check("axis chosen", d.result.kind == ControlBinding.Kind.AXIS)


func _test_whole_walkthrough() -> void:
	var scene: Control = load("res://scenes/wheel_test.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check("asks for a wheel", scene.phase == scene.Phase.CONNECT)
	axis_event(0, 1.0)
	axis_event(0, 0.0)
	check("wheel noticed", scene.phase == scene.Phase.WAKE and scene.device == 0)
	scene.start_detection()
	for target: Array in [[0, -1.0], [0, 1.0], [5, 1.0], [4, 1.0]]:
		for value: float in [0.2, 0.4, 0.6, 0.8, 1.0, 0.5, 0.0]:
			axis_event(target[0], value * target[1])
	for button: int in [10, 9, 10, 9, 0]:
		button_event(button, true)
		button_event(button, false)
	check("reaches vibration", scene.phase == scene.Phase.VIBRATION)
	scene._finish(true)
	check("report has throttle", scene.report.contains("Gas: axel 5"))
	check("report sees shared signal", scene.report.contains("samma signal"))
	button_event(10, true)
	check("paddle shifts up", scene._view.gear == 1)
	axis_event(0, -0.5)
	check("live steering", is_equal_approx(scene._view.steering, -0.5))
	scene.queue_free()


func axis_event(axis: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	_send(event)


func button_event(button: int, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _test_car() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	ground.add_child(shape)
	root.add_child(ground)
	for path: String in _car_paths():
		var car: Car = load("res://scenes/car.tscn").instantiate()
		car.spec = load(path)
		root.add_child(car)
		await _test_car_handling(car, car.spec.display_name)
		car.queue_free()
		await physics_frame


func _car_paths() -> Array:
	var paths := []
	for folder in DirAccess.get_directories_at("res://cars"):
		paths.append("res://cars/%s/%s.tres" % [folder, folder])
	return paths


func _test_car_handling(car: Car, name: String) -> void:
	await drive(1.0)
	check(name + " rests on its wheels", absf(car.position.y) < 0.02 and car.linear_velocity.length() < 0.05)

	car.controls_locked = true
	car.controls.throttle = 1.0
	await drive(1.0)
	check(name + " stands still when locked", car.linear_velocity.length() < 0.1)
	check(name + " revs when locked", car.engine_rpm > car.spec.max_rpm * 0.7)
	car.controls_locked = false

	var seconds := await drive_until(func() -> bool: return car.forward_speed() > 100 / 3.6, 25.0)
	print("%s: 0-100 km/h on gravel in %.1f s" % [name, seconds])
	check(name + " reaches 100 km/h in reasonable time", seconds > 5.0 and seconds < 16.0)

	var from := car.position
	car.controls.throttle = 0.0
	car.controls.brake = 1.0
	await drive_until(func() -> bool: return car.forward_speed() < 0.3, 10.0)
	print("%s: 100-0 km/h in %.0f m" % [name, car.position.distance_to(from)])
	check(name + " stops from 100 km/h", car.position.distance_to(from) < 75.0)
	check(name + " brakes straight", absf(car.rotation.y) < deg_to_rad(15))
	await drive(1.5)
	check(name + " reverses on the brake", car.gear == -1 and car.forward_speed() < -1.0)

	car.controls = DriverControls.new()
	car.reset_to(Transform3D.IDENTITY)
	car.controls.throttle = 1.0
	await drive_until(func() -> bool: return car.forward_speed() > 60 / 3.6, 10.0)
	car.controls.throttle = 0.0
	car.controls.steer = 0.6
	car.controls.handbrake = 1.0
	await drive(0.9)
	print("%s: %.0f degree slide after 0.9 s of handbrake" % [name, rad_to_deg(absf(car.drift_angle()))])
	check(name + " slides on the handbrake", absf(car.drift_angle()) > deg_to_rad(15))
	car.controls.handbrake = 0.0
	car.controls.throttle = 0.3
	for i in 360:
		car.controls.steer = clampf(car.drift_angle() * 2.0, -1.0, 1.0)
		await physics_frame
	check(name + " is caught by steering into the slide", car.forward_speed() > 5.0 and absf(car.drift_angle()) < deg_to_rad(10))
	check(name + " stays upright", car.global_basis.y.y > 0.95)


func drive(seconds: float) -> void:
	for i in roundi(seconds * Engine.physics_ticks_per_second):
		await physics_frame


func drive_until(done: Callable, limit: float) -> float:
	var ticks := 0
	while not done.call() and ticks < limit * Engine.physics_ticks_per_second:
		await physics_frame
		ticks += 1
	return float(ticks) / Engine.physics_ticks_per_second
