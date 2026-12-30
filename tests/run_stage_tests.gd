extends SceneTree
## Run with: godot --headless --path . --fixed-fps 120 --script res://tests/run_stage_tests.gd
##
## Ends with a simple robot that drives every stage in the real game.
## Add "-- saab_900_turbo" to let it drive another car than the Volvo 240.

var _times_path := "user://test_tider_%d.cfg" % OS.get_process_id()
var _ghost_folder := "user://test_spok_%d" % OS.get_process_id()
const GIVE_UP_AFTER := 400.0

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_test_route()
	_test_clock()
	_test_best_times()
	_test_layouts()
	_test_ghost_run()
	_test_rally()
	for layout in Stages.all():
		await _test_stage(layout)
	for file in DirAccess.get_files_at(_ghost_folder):
		DirAccess.remove_absolute(_ghost_folder + "/" + file)
	DirAccess.remove_absolute(_ghost_folder)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_times_path))
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures else 0)


func check(what: String, ok: bool) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAILED: " + what)


func _test_route() -> void:
	var route := StageRoute.new([["straight", 100], ["right", 90, 50], ["straight", 100]])
	check("corner keeps its angle", absf(route.heading_at(route.length) - PI / 2.0) < 0.01)
	check("right turn goes towards +X", route.points[-1].x > 100.0)
	check("radius in the corner", absf(route.radius_at(139.0) - 50.0) < 2.0)
	check("no corner on the straight", route.radius_at(40.0) == INF)

	var beside := route.transform_at(60.0, 4.0).origin
	check("found from the right side", route.locate(beside).distance_to(Vector2(60, 4)) < 0.05)
	check("found near a known offset", route.locate_near(beside, 50.0).distance_to(Vector2(60, 4)) < 0.05)
	check("nothing found far away", route.locate(Vector3(-500, 0, 0)) == Vector2.INF)


func _test_layouts() -> void:
	var ids := {}
	for layout in Stages.all():
		var name := layout.display_name
		ids[layout.id] = true
		var route := StageRoute.new(layout.notes)
		var closest := INF
		for i in range(0, route.points.size(), 4):
			for j in range(i + 60, route.points.size(), 4):
				closest = minf(closest, route.points[i].distance_to(route.points[j]))
		check("%s: the road keeps away from itself, %.0f m" % [name, closest], closest > 60.0)
		var lake := route.position_at(layout.lake[0]) + route.right_at(layout.lake[0]) * layout.lake[1]
		var to_lake := INF
		for point in route.points:
			to_lake = minf(to_lake, point.distance_to(lake))
		check("%s: the road goes around the lake" % name, to_lake > layout.lake[2] + 15.0)
		_test_pace_notes(layout, route)
	check("stages have their own ids", ids.size() == Stages.LAYOUTS.size())
	check("unknown stage gives the first", Stages.layout(&"finns_inte").id == Stages.all()[0].id)


func _test_pace_notes(layout: StageLayout, route: StageRoute) -> void:
	var notes := PaceNotes.build(layout, route)
	var corners := layout.notes.filter(func(part: Array) -> bool: return part[0] != "straight").size()
	check(layout.display_name + ": a note for every corner, crest and the finish",
		notes.size() == corners + layout.crests.size() + 1)
	var silent: Array[String] = []
	var misplaced := 0
	for note in notes:
		for voice: String in [note.voice(), PaceNotes.distance_voice(note.gap)]:
			if voice != "" and not ResourceLoader.exists(CoDriver.VOICE % voice):
				silent.append(voice)
		if note.kind == PaceNotes.Kind.CORNER:
			var radius := route.radius_at((note.from + note.to) / 2.0)
			if (radius > 0.0) != note.is_right:
				misplaced += 1
	check(layout.display_name + ": every note is recorded %s" % [silent], silent.is_empty())
	check(layout.display_name + ": notes point the way the road turns", misplaced == 0)

	var driver := CoDriver.new(notes)
	driver.reset(0.0)
	driver.follow(notes[0].from - 100.0, 10.0)
	check("quiet far from the first corner", driver._queue.is_empty())
	driver.follow(notes[0].from - 100.0, 40.0)
	check("reads earlier at speed", driver._queue[0]["voice"] == notes[0].voice())
	check("shows the next two", driver.upcoming(2, 1000.0) == notes.slice(0, 2))
	driver.free()


func _test_ghost_run() -> void:
	var run := GhostRun.new()
	check("a new run is empty", run.is_empty())
	for tick in 241:
		var time := tick / 120.0
		run.record(time, Transform3D(Basis(Vector3.UP, time * 0.5), Vector3(time * 10.0, 0, 0)))
	check("recorded all of it", absf(run.duration() - 2.0) < 0.06)
	run.save(&"a", "volvo", _ghost_folder)
	var loaded := GhostRun.load_saved(&"a", "volvo", _ghost_folder)
	var at := loaded.at_time(1.23)
	check("ghost is where the car was", absf(at.origin.x - 12.3) < 0.1)
	check("ghost points where the car did", absf(at.basis.get_euler().y - 0.615) < 0.01)
	check("no ghost for another car", GhostRun.load_saved(&"a", "saab", _ghost_folder).is_empty())


func _test_rally() -> void:
	var best := BestTimes.new(_times_path)
	Rally.start()
	check("rally begins with the first stage", Rally.current_stage() == Stages.all()[0].id)
	for i in Stages.LAYOUTS.size():
		check("rally goes on", not Rally.is_finished())
		Rally.next_stage()
		check("rally stage %d" % i, Rally.stage_index == i)
		Rally.add_time(100.0)
	check("rally ends after the last stage", Rally.is_finished())
	check("times are added up", Rally.totals[-1] == 100.0 * Stages.LAYOUTS.size())
	check("no rally before", Rally.submit("volvo", best) == 0.0)
	check("the best rally is remembered", Rally.submit("volvo", best) == Rally.totals[-1])
	Rally.stop()


func _test_clock() -> void:
	var clock := StageClock.new([100.0], 200.0)
	clock.start_countdown(0.0)
	clock.advance(StageClock.COUNTDOWN * 0.5, 0.0)
	check("counts down", clock.state == StageClock.State.COUNTDOWN)
	clock.advance(StageClock.COUNTDOWN * 0.5, 0.0)
	check("runs after the countdown", clock.state == StageClock.State.RUNNING and clock.time == 0.0)
	clock.advance(1.0, 80.0)
	clock.advance(1.0, 120.0)
	check("split measured between steps", is_equal_approx(clock.times[0], 1.5))
	clock.advance(1.0, 90.0)
	clock.advance(1.0, 130.0)
	check("a split counts once", clock.times.size() == 1)
	clock.advance(1.0, 270.0)
	check("finish measured between steps", is_equal_approx(clock.times[1], 4.5))
	check("stops at the finish", clock.state == StageClock.State.FINISHED)
	clock.advance(1.0, 300.0)
	check("time stands still after the finish", is_equal_approx(clock.time, 4.5))
	clock.start_countdown(0.0)
	check("restart clears the times", clock.times.is_empty() and clock.time == 0.0)

	check("time format", StageClock.format(125.678) == "2:05,68")
	check("rounds up to a minute", StageClock.format(59.999) == "1:00,00")
	check("faster", StageClock.format_difference(-1.234) == "−1,23")
	check("slower", StageClock.format_difference(0.5) == "+0,50")


func _test_best_times() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_times_path))
	var best := BestTimes.new(_times_path)
	check("no time at first", best.get_best("a", "volvo").is_empty())
	check("first time is best", best.submit("a", "volvo", [10.0, 20.0]))
	check("slower is not best", not best.submit("a", "volvo", [9.0, 21.0]))
	check("each car has its own time", best.get_best("a", "saab").is_empty())
	check("faster is best", best.submit("a", "volvo", [11.0, 19.0]))
	check("remembered next session", BestTimes.new(_times_path).get_best("a", "volvo") == [11.0, 19.0])


func _test_stage(layout: StageLayout) -> void:
	print(layout.display_name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_times_path))
	GameSettings.stage = layout.id
	var drive: Drive = load("res://scenes/drive.tscn").instantiate()
	var arguments := OS.get_cmdline_user_args()
	drive.car_spec = GameSettings.car_spec(&"volvo_240" if arguments.is_empty() else StringName(arguments[0]))
	root.add_child(drive)
	await process_frame
	var stage: RallyStage = drive.stage
	check("the chosen stage is built", stage.layout.id == layout.id)
	stage.best_times = BestTimes.new(_times_path)
	stage.ghost_folder = _ghost_folder
	drive.restart()
	check("no ghost before the first finish", stage._ghost == null)
	await physics_frame
	_test_ground(stage)
	await _drive_to_the_finish(drive, stage)

	drive.restart()
	check("restart counts down again", stage.clock.state == StageClock.State.COUNTDOWN)
	check("car waits at the start", drive.car.controls_locked)
	check("the best run comes back as a ghost", stage._ghost != null)
	drive.queue_free()
	await process_frame


## The road must be the highest thing a wheel can land on, without holes or trees.
func _test_ground(stage: RallyStage) -> void:
	var route := stage.route
	var space := stage.get_world_3d().direct_space_state
	var bad := 0
	for offset in range(10, int(route.length) - 10, 3):
		for lateral: float in [-2.8, -1.0, 0.5, 2.8]:
			var at := route.transform_at(offset, lateral).origin
			var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 3.0, at + Vector3.DOWN * 3.0, 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y - at.y) > 0.15:
				bad += 1
				print("bad place at %d m, %.1f m to the side: %s" % [offset, lateral, "hole" if hit.is_empty() else "%.2f m off" % (hit.position.y - at.y)])
	check("smooth road all the way, %d bad places" % bad, bad == 0)

	var beside := route.transform_at(500.0, 5.5).origin
	check("gravel on the road", stage.surface_at(route.position_at(500.0)) == &"gravel")
	check("verge beside it", stage.surface_at(beside) == &"verge")
	check("forest further out", stage.surface_at(route.transform_at(500.0, 20.0).origin) == &"forest")
	check("dry road by the lake", stage.terrain.lake_centre.y < route.position_at(stage.layout.lake[0]).y - 1.0)


func _drive_to_the_finish(drive: Drive, stage: RallyStage) -> void:
	var car := drive.car
	# The keyboard would otherwise overwrite what the robot does.
	for child in drive.get_children():
		if child is DriverInput:
			child.process_mode = Node.PROCESS_MODE_DISABLED
	var resets := 0
	var stuck := 0.0
	var top_speed := 0.0
	var waited := 0.0
	while stage.clock.state != StageClock.State.FINISHED and waited < GIVE_UP_AFTER:
		await physics_frame
		var step := 1.0 / Engine.physics_ticks_per_second
		waited += step
		_steer_robot(car, stage)
		top_speed = maxf(top_speed, car.forward_speed())
		stuck = stuck + step if absf(car.forward_speed()) < 1.0 and not car.controls_locked else 0.0
		if stuck > 3.0:
			resets += 1
			stuck = 0.0
			print("robot stuck at %d m" % stage.route.locate(car.global_position).x)
			drive.recover()
	var clock := stage.clock
	check("robot reaches the finish", clock.state == StageClock.State.FINISHED)
	print("robot in %s: %s, splits %s, top speed %d km/h, %d resets" % [
		car.spec.display_name, StageClock.format(clock.time), clock.times, top_speed * 3.6, resets
	])
	check("robot stays on the road", resets == 0)
	check("both splits and the finish", clock.times.size() == 3)
	check("time matches the clock on the wall", absf(waited - StageClock.COUNTDOWN - clock.time) < 0.2)
	check("best time saved", stage.best_times.get_best(stage.layout.id, car.spec.id) == clock.times)


func _steer_robot(car: Car, stage: RallyStage) -> void:
	var route := stage.route
	var offset := route.locate_near(car.global_position, stage.progress()).x
	var speed := car.forward_speed()
	var aim := car.to_local(route.position_at(offset + 6.0 + speed * 0.55))
	car.controls.steer = clampf(atan2(aim.x, -aim.z) * 2.2, -1.0, 1.0)
	# Slow enough now to manage every corner within braking distance.
	var target := 32.0
	for ahead in range(0, 130, 4):
		var in_corner := sqrt(0.42 * 9.8 * absf(route.radius_at(offset + ahead)))
		target = minf(target, sqrt(in_corner * in_corner + 2.0 * 3.5 * ahead))
	car.controls.throttle = clampf((target - speed) * 0.5, 0.0, 1.0)
	car.controls.brake = clampf((speed - target) * 0.3, 0.0, 1.0)
