class_name Drive
extends Node3D
## Driving: puts a car on a stage and connects driver, camera, instruments and menus.

const CAR_SCENE := preload("res://scenes/car.tscn")
const MENU_SCENE := "res://scenes/main_menu.tscn"
const RALLY_STAGE := preload("res://scenes/stages/rally_stage.tscn")
## The car gets to roll out before the result covers the view.
const RESULT_AFTER := 2.5

## Empty means the stage chosen in the menu, or the one the rally has come to.
@export var stage_scene: PackedScene
## Empty means the car chosen in the menu.
@export var car_spec: CarSpec

var stage: Stage
var car: Car
var camera: CarCamera

var _input_reader := DriverInput.new()
var _menu: PauseMenu
var _finish_menu: FinishMenu
var _overlay := CanvasLayer.new()
var _instruments := Instruments.new()
## Raised by every restart, so that a result still on its way is dropped.
var _run := 0


func _ready() -> void:
	# Keeps listening for Esc while everything else is paused.
	process_mode = PROCESS_MODE_ALWAYS
	GameSettings.load_saved()
	GameSettings.apply_volumes()
	MenuStyle.ignore_wheel_and_pedals()

	stage = _make_stage()
	stage.process_mode = PROCESS_MODE_PAUSABLE
	add_child(stage)
	stage.finished.connect(_on_finished)

	car = CAR_SCENE.instantiate()
	car.spec = car_spec if car_spec != null else GameSettings.car_spec(GameSettings.car)
	car.stage = stage
	car.process_mode = PROCESS_MODE_PAUSABLE
	add_child(car)

	_input_reader.car = car
	_input_reader.process_mode = PROCESS_MODE_PAUSABLE
	add_child(_input_reader)
	for wheel in car.wheels:
		var spray := WheelSpray.new()
		spray.car = car
		spray.wheel = wheel
		spray.process_mode = PROCESS_MODE_PAUSABLE
		add_child(spray)

	camera = CarCamera.new()
	camera.car = car
	camera.cockpit = GameSettings.cockpit_camera
	add_child(camera)
	camera.make_current()

	add_child(_overlay)
	_instruments.car = car
	_instruments.set_anchors_preset(Control.PRESET_FULL_RECT)
	_instruments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_instruments)
	Graphics.apply(GameSettings.graphics, get_viewport(), stage)
	_apply_settings()
	_show_mouse(false)
	restart()


func _exit_tree() -> void:
	_show_mouse(true)


func restart() -> void:
	_run += 1
	if _finish_menu != null:
		_finish_menu.queue_free()
		_finish_menu = null
		_show_mouse(false)
	_instruments.visible = true
	car.controls_locked = false
	car.reset_to(stage.start_transform())
	camera.snap()
	stage.begin(car)


func recover() -> void:
	if car.controls_locked:
		return
	car.reset_to(stage.reset_transform_near(car.global_position))
	camera.snap()


func _make_stage() -> Stage:
	if stage_scene != null:
		return stage_scene.instantiate()
	var made: RallyStage = RALLY_STAGE.instantiate()
	made.layout = Stages.layout(Rally.current_stage() if Rally.active else GameSettings.stage)
	return made


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		_on_key(key.physical_keycode)
	var button := event as InputEventJoypadButton
	# Only where the buttons are known to sit where they do on an Xbox controller.
	if button != null and button.pressed and Input.is_joy_known(button.device):
		if button.button_index == JOY_BUTTON_START and _input_reader.is_free_button(JOY_BUTTON_START):
			_toggle_menu()
		elif button.button_index == JOY_BUTTON_Y and _input_reader.is_free_button(JOY_BUTTON_Y) and _menu == null:
			recover()


func _on_key(key: Key) -> void:
	if key == KEY_ESCAPE:
		_toggle_menu()
	elif key == KEY_F11:
		GameSettings.toggle_fullscreen()
	elif _menu != null:
		return
	elif key == KEY_R:
		recover()
	elif key == KEY_BACKSPACE and not Rally.active:
		restart()
	elif key == KEY_C:
		camera.cockpit = not camera.cockpit
		camera.snap()
		GameSettings.cockpit_camera = camera.cockpit
		GameSettings.save()


func _toggle_menu() -> void:
	if _finish_menu == null:
		_set_menu(_menu == null)


func _set_menu(open: bool) -> void:
	get_tree().paused = open
	_show_mouse(open)
	if open:
		_menu = PauseMenu.new()
		_menu.resumed.connect(_set_menu.bind(false))
		_menu.restarted.connect(func() -> void:
			_set_menu(false)
			restart())
		_menu.left.connect(_leave)
		_menu.settings_changed.connect(_apply_settings)
		_overlay.add_child(_menu)
	else:
		_menu.queue_free()
		_menu = null
		GameSettings.save()


func _on_finished(result: StageResult) -> void:
	var previous_total := 0.0
	if Rally.active:
		Rally.add_time(result.times[-1])
		if Rally.is_finished():
			previous_total = Rally.submit(result.car.id)
	var run := _run
	await get_tree().create_timer(RESULT_AFTER, false).timeout
	if run != _run or not is_inside_tree():
		return
	if stage is RallyStage:
		stage.hide_hud()
	_instruments.visible = false
	_finish_menu = FinishMenu.new()
	_finish_menu.result = result
	_finish_menu.previous_total = previous_total
	_finish_menu.again.connect(_drive_again)
	_finish_menu.next.connect(func() -> void:
		Rally.next_stage()
		LoadingScreen.drive(get_tree()))
	_finish_menu.left.connect(_leave)
	_overlay.add_child(_finish_menu)
	_show_mouse(true)


func _drive_again() -> void:
	if Rally.active:
		Rally.start()
		LoadingScreen.drive(get_tree())
	else:
		restart()


func _leave() -> void:
	Rally.stop()
	GameSettings.save()
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _show_mouse(on: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN


func _apply_settings() -> void:
	car.automatic = GameSettings.automatic
	car.assist = GameSettings.assist
