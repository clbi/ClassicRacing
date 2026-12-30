class_name SettingsPanel
extends PanelContainer
## All the player's choices, shown from both the start menu and the pause menu.

signal closed
signal changed
## The stage has to be built again for this one.
signal graphics_changed

const LABEL_WIDTH := 230.0

var _first: Control


func _ready() -> void:
	theme = MenuStyle.theme()
	var box := MenuStyle.column(self, 8)
	MenuStyle.label(box, "Inställningar", 28)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 44)
	box.add_child(columns)
	var left := MenuStyle.column(columns, 8)
	var right := MenuStyle.column(columns, 8)
	for column: VBoxContainer in [left, right]:
		column.custom_minimum_size.x = 440

	MenuStyle.label(left, "Körning", 16, MenuStyle.ACCENT)
	_first = _switch(left, "Automatlåda", GameSettings.automatic,
		func(on: bool) -> void: GameSettings.automatic = on)
	_slider(left, "Mjuk ratt runt mitten", GameSettings.steering_softness,
		func(value: float) -> void: GameSettings.steering_softness = value)
	_slider(left, "Vibration i ratten", GameSettings.vibration,
		func(value: float) -> void: GameSettings.vibration = value)
	_slider(left, "Hjälp mot att snurra", GameSettings.assist,
		func(value: float) -> void: GameSettings.assist = value)
	MenuStyle.label(left, "Hjälp längs vägen", 16, MenuStyle.ACCENT)
	_switch(left, "Kartläsaren läser noter", GameSettings.co_driver,
		func(on: bool) -> void: GameSettings.co_driver = on)
	_switch(left, "Pilar för kurvorna", GameSettings.pace_arrows,
		func(on: bool) -> void: GameSettings.pace_arrows = on)
	_switch(left, "Spökbil av bästa körningen", GameSettings.ghost,
		func(on: bool) -> void: GameSettings.ghost = on)

	MenuStyle.label(right, "Bild", 16, MenuStyle.ACCENT)
	_switch(right, "Helskärm", GameSettings.fullscreen, func(on: bool) -> void:
		GameSettings.fullscreen = on
		GameSettings.apply_window())
	var graphics := Chooser.new(Graphics.NAMES, GameSettings.graphics)
	graphics.changed.connect(func(level: int) -> void:
		GameSettings.graphics = level
		graphics_changed.emit())
	_row(right, "Grafik", graphics)
	_switch(right, "Visa bilder per sekund", GameSettings.show_fps,
		func(on: bool) -> void: GameSettings.show_fps = on)
	MenuStyle.label(right, "Ljud", 16, MenuStyle.ACCENT)
	for bus: StringName in GameSettings.volumes:
		_slider(right, GameSettings.VOLUME_NAMES[bus], GameSettings.volumes[bus], func(value: float) -> void:
			GameSettings.volumes[bus] = value
			GameSettings.apply_volumes())
	var space := Control.new()
	space.custom_minimum_size.y = 6
	box.add_child(space)
	MenuStyle.button(box, "Tillbaka", _close, true)
	_first.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	GameSettings.save()
	closed.emit()


func _switch(parent: Node, text: String, on: bool, action: Callable) -> CheckButton:
	var made := CheckButton.new()
	made.text = text
	made.button_pressed = on
	made.toggled.connect(func(now: bool) -> void:
		action.call(now)
		changed.emit())
	parent.add_child(made)
	return made


func _slider(parent: Node, text: String, value: float, action: Callable) -> void:
	var slider := HSlider.new()
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 26
	slider.value_changed.connect(func(now: float) -> void:
		action.call(now)
		changed.emit())
	_row(parent, text, slider)


func _row(parent: Node, text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	row.add_child(margin)
	var name_label := MenuStyle.label(margin, text)
	name_label.custom_minimum_size.x = LABEL_WIDTH - 16
	row.add_child(control)
	parent.add_child(row)
