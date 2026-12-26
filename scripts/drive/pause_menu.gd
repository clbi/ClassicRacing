class_name PauseMenu
extends Control
## Shown with Esc. Used with the mouse, so that wheel buttons never press anything here.

signal resumed
signal restarted
signal settings_changed


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.06, 0.06, 0.75)
	shade.set_anchors_preset(PRESET_FULL_RECT)
	add_child(shade)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 460
	box.add_theme_constant_override("separation", 12)
	centre.add_child(box)

	_button(box, "Fortsätt", func() -> void: resumed.emit())
	_button(box, "Starta om", func() -> void: restarted.emit())
	_car_picker(box)
	_slider(box, "Mjuk ratt runt mitten", GameSettings.steering_softness,
		func(value: float) -> void: GameSettings.steering_softness = value)
	_slider(box, "Vibration i ratten", GameSettings.vibration,
		func(value: float) -> void: GameSettings.vibration = value)
	_slider(box, "Hjälp mot att snurra", GameSettings.assist,
		func(value: float) -> void: GameSettings.assist = value)
	var automatic := CheckButton.new()
	automatic.text = "Automatlåda"
	automatic.button_pressed = GameSettings.automatic
	automatic.focus_mode = FOCUS_NONE
	automatic.toggled.connect(func(on: bool) -> void:
		GameSettings.automatic = on
		settings_changed.emit())
	box.add_child(automatic)
	var keys := Label.new()
	keys.text = "Piltangenter kör, mellanslag handbroms, Q och E växlar.\nR ställer bilen på vägen, Backspace startar om, C byter kamera."
	keys.add_theme_font_size_override("font_size", 14)
	keys.modulate = Color(1, 1, 1, 0.65)
	box.add_child(keys)
	_button(box, "Ställ in ratten", _open_wheel_test)
	_button(box, "Avsluta spelet", func() -> void: get_tree().quit())


func _car_picker(parent: Node) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = "Bil"
	label.custom_minimum_size.x = 210
	row.add_child(label)
	var picker := OptionButton.new()
	picker.focus_mode = FOCUS_NONE
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	for id in GameSettings.CARS:
		picker.add_item(GameSettings.car_spec(id).display_name)
	picker.selected = GameSettings.CARS.find(GameSettings.car)
	picker.item_selected.connect(_change_car)
	row.add_child(picker)
	parent.add_child(row)


func _change_car(index: int) -> void:
	GameSettings.car = GameSettings.CARS[index]
	GameSettings.save()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _open_wheel_test() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/wheel_test.tscn")


func _button(parent: Node, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = FOCUS_NONE
	button.custom_minimum_size.y = 42
	button.pressed.connect(action)
	parent.add_child(button)


func _slider(parent: Node, text: String, value: float, changed: Callable) -> void:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = 210
	row.add_child(label)
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.focus_mode = FOCUS_NONE
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(new_value: float) -> void:
		changed.call(new_value)
		settings_changed.emit())
	row.add_child(slider)
	parent.add_child(row)
