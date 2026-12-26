class_name Drive
extends Node3D
## The game itself: puts a car on a stage and connects driver, camera and instruments.

const CAR_SCENE := preload("res://scenes/car.tscn")

@export var stage_scene: PackedScene
## Empty means the car chosen in the menu.
@export var car_spec: CarSpec

var stage: Stage
var car: Car
var camera: CarCamera

var _menu: PauseMenu
var _overlay := CanvasLayer.new()
var _applied_graphics := -1


func _ready() -> void:
	# Keeps listening for Esc while everything else is paused.
	process_mode = PROCESS_MODE_ALWAYS
	GameSettings.load_saved()

	stage = stage_scene.instantiate()
	stage.process_mode = PROCESS_MODE_PAUSABLE
	add_child(stage)

	car = CAR_SCENE.instantiate()
	car.spec = car_spec if car_spec != null else GameSettings.car_spec(GameSettings.car)
	car.stage = stage
	car.process_mode = PROCESS_MODE_PAUSABLE
	add_child(car)

	var input := DriverInput.new()
	input.car = car
	input.process_mode = PROCESS_MODE_PAUSABLE
	add_child(input)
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
	var instruments := Instruments.new()
	instruments.car = car
	instruments.set_anchors_preset(Control.PRESET_FULL_RECT)
	instruments.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(instruments)
	_apply_settings()
	restart()


func restart() -> void:
	car.controls_locked = false
	car.reset_to(stage.start_transform())
	camera.snap()
	stage.begin(car)


func recover() -> void:
	if car.controls_locked:
		return
	car.reset_to(stage.reset_transform_near(car.global_position))
	camera.snap()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_ESCAPE:
			_set_menu(_menu == null)
		KEY_R when _menu == null:
			recover()
		KEY_BACKSPACE when _menu == null:
			restart()
		KEY_C when _menu == null:
			camera.cockpit = not camera.cockpit
			camera.snap()
			GameSettings.cockpit_camera = camera.cockpit
			GameSettings.save()


func _set_menu(open: bool) -> void:
	get_tree().paused = open
	if open:
		_menu = PauseMenu.new()
		_menu.resumed.connect(_set_menu.bind(false))
		_menu.restarted.connect(func() -> void:
			_set_menu(false)
			restart())
		_menu.settings_changed.connect(_apply_settings)
		_overlay.add_child(_menu)
	else:
		_menu.queue_free()
		_menu = null
		GameSettings.save()


func _apply_settings() -> void:
	car.automatic = GameSettings.automatic
	car.assist = GameSettings.assist
	if _applied_graphics != GameSettings.graphics:
		_applied_graphics = GameSettings.graphics
		Graphics.apply(GameSettings.graphics, get_viewport(), stage)
