extends SceneTree
## Run with: godot --headless --path . --fixed-fps 60 --script res://tests/run_menu_tests.gd
##
## Goes through the game the way a player does: start menu, rally, result, next stage, pause.
## Overwrites the settings saved on this computer, but no best times.

var _failures := 0
var _checks := 0


func _initialize() -> void:
	GameSettings.graphics = Graphics.LOW
	GameSettings.fullscreen = false
	GameSettings.stage = &"skogsvagen"
	GameSettings.car = &"volvo_240"
	GameSettings.save()
	await _test_menu()
	await _test_rally()
	print("%d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures else 0)


func check(what: String, ok: bool) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAILED: " + what)


func _test_menu() -> void:
	change_scene_to_file("res://scenes/main_menu.tscn")
	await _wait_for("MainMenu")
	var focused := root.gui_get_focus_owner() as Button
	check("ready to drive at once", focused != null and focused.text == "Kör sträckan")

	var wheel := InputEventJoypadMotion.new()
	wheel.axis = JOY_AXIS_LEFT_X
	wheel.axis_value = 1.0
	(_find("Skogsvägen") as Control).grab_focus()
	_send(wheel)
	check("turning the wheel changes nothing", GameSettings.stage == &"skogsvagen")
	await _press(KEY_RIGHT)
	check("right arrow picks the next stage", GameSettings.stage == &"kvarnbacken")
	await _press(KEY_LEFT)
	await _press(KEY_LEFT)
	check("left arrow goes around", GameSettings.stage == &"langmossen")

	(_find("Inställningar") as Button).pressed.emit()
	await process_frame
	(_find("Automatlåda") as CheckButton).button_pressed = false
	GameSettings.volumes[&"Engine"] = 0.0
	GameSettings.apply_volumes()
	check("engine can be silenced", AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Engine")) < -30.0)
	GameSettings.volumes[&"Engine"] = 1.0
	GameSettings.apply_volumes()
	check("and comes back as it was mixed", is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Engine")), -4.0))
	await _press(KEY_ESCAPE)
	check("Esc closes the settings", _find("Kör sträckan") != null)
	GameSettings.automatic = true
	GameSettings.load_saved()
	check("settings are saved", not GameSettings.automatic)
	GameSettings.automatic = true


func _test_rally() -> void:
	(_find("Kör hela rallyt") as Button).pressed.emit()
	for i in Stages.LAYOUTS.size():
		await _wait_for("Drive")
		var drive: Drive = current_scene
		var stage: RallyStage = drive.stage
		check("rally stage %d is built" % (i + 1), stage.layout.id == Stages.all()[i].id)
		stage.best_times = BestTimes.new("user://test_meny_%d.cfg" % OS.get_process_id())
		stage.ghost_folder = "user://test_meny_%d" % OS.get_process_id()

		await _press(KEY_ESCAPE)
		check("Esc pauses", paused and _find("Fortsätt") != null)
		check("a rally stage can not be restarted", _find("Starta om sträckan") == null)
		await _press(KEY_ESCAPE)
		check("Esc again goes on", not paused)

		# The last rally result would be saved among the real best times.
		if i == Stages.LAYOUTS.size() - 1:
			break
		stage.clock.times.assign([50.0, 100.0, 150.0])
		stage.clock.state = StageClock.State.FINISHED
		stage._on_finished(150.0)
		for frame in 200:
			await process_frame
		check("result is shown", _find("2:30,00") != null)
		check("rally total is added up", is_equal_approx(Rally.totals[-1], 150.0 * (i + 1)))
		(_find("Nästa sträcka") as Button).pressed.emit()
	await _press(KEY_ESCAPE)
	(_find("Avbryt rallyt") as Button).pressed.emit()
	await _wait_for("MainMenu")
	check("back in the menu", not Rally.active and not paused)
	var folder := "user://test_meny_%d" % OS.get_process_id()
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder + "/" + file)
	DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(folder + ".cfg")


func _wait_for(scene: String) -> void:
	for i in 600:
		await process_frame
		if current_scene != null and current_scene.name == scene:
			await process_frame
			return
	check("%s opens" % scene, false)


## The first control on screen with that text.
func _find(text: String) -> Control:
	for kind: String in ["Button", "Label"]:
		for control in root.find_children("*", kind, true, false):
			if control.text == text and not control.is_queued_for_deletion():
				return control
	return null


func _press(key: Key) -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		_send(event)
	await process_frame
	await process_frame


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
