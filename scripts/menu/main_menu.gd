class_name MainMenu
extends Node3D
## The first screen: choose stage and car, and see the times to beat.

const TURN_SPEED := 0.22
const PANEL_WIDTH := 500.0
## Trees and grass stand between these distances from the car.
const FOREST_FROM := 17.0
const FOREST_TO := 62.0

var _best_times := BestTimes.new()
var _layouts := Stages.all()
var _layer := CanvasLayer.new()
var _panel: PanelContainer
var _settings: SettingsPanel
var _stage_text: Label
var _car_text: Label
var _stage_time: Label
var _rally_time: Label

@onready var _turntable: Node3D = $Turntable


func _ready() -> void:
	GameSettings.load_saved()
	GameSettings.apply_window()
	GameSettings.apply_volumes()
	MenuStyle.ignore_wheel_and_pedals()
	Rally.stop()
	Graphics.apply(GameSettings.graphics, get_viewport(), self)
	add_child(_layer)
	_turntable.rotation.y = deg_to_rad(215.0)
	# The car stands to the right of the panel.
	$Camera.position = Vector3(-1.75, 1.45, 8.4)
	$Camera.look_at(Vector3(-1.75, 0.75, 0))
	_plant_forest()
	_show_car()
	_show_main()


func _process(delta: float) -> void:
	_turntable.rotate_y(TURN_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_F11:
		GameSettings.toggle_fullscreen()


func _show_main() -> void:
	if _settings != null:
		_settings.queue_free()
		_settings = null
	_panel = MenuStyle.panel()
	_panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE, Control.PRESET_MODE_MINSIZE, 32)
	_panel.custom_minimum_size.x = PANEL_WIDTH
	_layer.add_child(_panel)
	var box := MenuStyle.column(_panel, 8)
	MenuStyle.label(box, "Classic Racing", 46)

	MenuStyle.label(box, "Sträcka", 16, MenuStyle.ACCENT)
	var stage_names := _layouts.map(func(layout: StageLayout) -> String: return layout.display_name)
	var stages := Chooser.new(stage_names, _stage_index())
	stages.changed.connect(func(index: int) -> void:
		GameSettings.stage = _layouts[index].id
		_show_texts())
	box.add_child(stages)
	_stage_text = MenuStyle.label(box, "", 16, MenuStyle.MUTED)
	MenuStyle.label(box, "Bil", 16, MenuStyle.ACCENT)
	var car_names := GameSettings.CARS.map(func(id: StringName) -> String: return GameSettings.car_spec(id).display_name)
	var cars := Chooser.new(car_names, GameSettings.CARS.find(GameSettings.car))
	cars.changed.connect(func(index: int) -> void:
		GameSettings.car = GameSettings.CARS[index]
		_show_car()
		_show_texts())
	box.add_child(cars)
	_car_text = MenuStyle.label(box, "", 16, MenuStyle.MUTED)

	var times := GridContainer.new()
	times.columns = 2
	times.add_theme_constant_override("h_separation", 24)
	box.add_child(times)
	MenuStyle.label(times, "Bästa tid på sträckan", 17, MenuStyle.MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_time = MenuStyle.label(times, "", 17)
	MenuStyle.label(times, "Bästa rally, alla %d sträckor" % _layouts.size(), 17, MenuStyle.MUTED)
	_rally_time = MenuStyle.label(times, "", 17)

	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(space)
	var drive := MenuStyle.button(box, "Kör sträckan", _drive_stage, true)
	MenuStyle.button(box, "Kör hela rallyt", _drive_rally)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	MenuStyle.button(row, "Inställningar", _show_settings).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.button(row, "Ställ in ratten", _open_wheel_test).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.button(box, "Avsluta", func() -> void: get_tree().quit())
	_show_texts()
	drive.grab_focus()


## A forest edge behind the car. Nothing grows where the camera stands.
func _plant_forest() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	_plant(NatureMeshes.tree("spruce"), 70, FOREST_FROM, FOREST_TO, Vector2(0.6, 1.1), random)
	_plant(NatureMeshes.tree("pine"), 60, FOREST_FROM + 3.0, FOREST_TO, Vector2(0.7, 1.1), random)
	_plant(NatureMeshes.tree("birch"), 22, FOREST_FROM, FOREST_FROM + 14.0, Vector2(0.6, 1.0), random)
	_plant(NatureMeshes.grass(), 900, 14.6, 34.0, Vector2(0.7, 1.2), random)
	_plant(NatureMeshes.tall_grass(), 160, 15.2, 30.0, Vector2(0.7, 1.1), random)


func _plant(
	mesh: Mesh, count: int, from: float, to: float, sizes: Vector2, random: RandomNumberGenerator
) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = count
	for i in count:
		# The half circle that the camera looks towards.
		var direction := random.randf_range(-PI * 0.55, PI * 0.55)
		var away := lerpf(from, to, pow(random.randf(), 1.4))
		var place := Vector3(sin(direction) * away, -0.05, -cos(direction) * away)
		var size := random.randf_range(sizes.x, sizes.y)
		many.set_instance_transform(i, Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3.ONE * size), place))
		var light := random.randf_range(0.8, 1.1)
		many.set_instance_color(i, Color(light, light, light))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = many
	add_child(instance)


func _stage_index() -> int:
	for i in _layouts.size():
		if _layouts[i].id == GameSettings.stage:
			return i
	return 0


func _show_texts() -> void:
	var layout := _layouts[_stage_index()]
	_stage_text.text = "%s, %.1f km" % [layout.description, _kilometres(layout)]
	_stage_text.text = _stage_text.text.replace(".", ",")
	_car_text.text = GameSettings.car_spec(GameSettings.car).description
	_stage_time.text = _best(layout.id)
	_rally_time.text = _best(Rally.ID)


func _best(stage: StringName) -> String:
	var times := _best_times.get_best(stage, GameSettings.car)
	return "Ingen än" if times.is_empty() else StageClock.format(times[-1])


func _kilometres(layout: StageLayout) -> float:
	var metres := 0.0
	for part: Array in layout.notes:
		metres += part[1] if part[0] == "straight" else deg_to_rad(part[1]) * part[2]
	return (metres - layout.start - layout.road_after_finish) / 1000.0


func _show_car() -> void:
	for child in _turntable.get_children():
		child.queue_free()
	var spec := GameSettings.car_spec(GameSettings.car)
	var model: Node3D = spec.model.instantiate() if spec.model != null else PlaceholderCar.build(spec)
	_turntable.add_child(model)
	spec.place_wheels(model)


func _drive_stage() -> void:
	GameSettings.save()
	LoadingScreen.drive(get_tree())


func _drive_rally() -> void:
	GameSettings.save()
	Rally.start()
	LoadingScreen.drive(get_tree())


func _show_settings() -> void:
	_panel.queue_free()
	_settings = SettingsPanel.new()
	_settings.graphics_changed.connect(func() -> void:
		Graphics.apply(GameSettings.graphics, get_viewport(), self))
	_settings.closed.connect(_show_main)
	_layer.add_child(_settings)
	_settings.set_anchors_and_offsets_preset(Control.PRESET_CENTER)


func _open_wheel_test() -> void:
	GameSettings.save()
	get_tree().change_scene_to_file("res://scenes/wheel_test.tscn")
