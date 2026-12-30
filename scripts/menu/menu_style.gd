class_name MenuStyle
## The look shared by every menu, and how they are controlled.

const TEXT := Color("f4f0e4")
const MUTED := Color("a9b6af")
const ACCENT := Color("f2b233")
const PANEL := Color(0.05, 0.07, 0.07, 0.86)
const ROW := Color(1, 1, 1, 0.07)

static var _theme: Theme


static func theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


## Menus follow the mouse, the keyboard, and the buttons on a controller. Turning the wheel
## or pressing a pedal must never change anything, so those are taken out of the menu controls.
static func ignore_wheel_and_pedals() -> void:
	for action in InputMap.get_actions():
		if not action.begins_with("ui_"):
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion:
				InputMap.action_erase_event(action, event)


static func panel() -> PanelContainer:
	var container := PanelContainer.new()
	container.theme = theme()
	return container


static func column(parent: Node, separation := 10) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	parent.add_child(box)
	return box


static func label(parent: Node, text: String, size := 18, color := TEXT) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	parent.add_child(made)
	return made


static func button(parent: Node, text: String, action: Callable, is_main := false) -> Button:
	var made := Button.new()
	made.text = text
	made.custom_minimum_size.y = 44
	made.pressed.connect(action)
	if is_main:
		made.add_theme_stylebox_override("normal", _box(ACCENT))
		made.add_theme_stylebox_override("hover", _box(ACCENT.lightened(0.2)))
		made.add_theme_stylebox_override("pressed", _box(ACCENT.darkened(0.15)))
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			made.add_theme_color_override(state, Color("1a1a14"))
	parent.add_child(made)
	return made


static func _build() -> Theme:
	var made := Theme.new()
	made.default_font_size = 18
	var frame := _box(PANEL, 12)
	frame.set_content_margin_all(26)
	made.set_stylebox("panel", "PanelContainer", frame)
	var focus := _box(Color.TRANSPARENT)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = TEXT
	for type: String in ["Button", "OptionButton", "CheckButton"]:
		made.set_stylebox("normal", type, _box(ROW))
		made.set_stylebox("hover", type, _box(Color(ROW, 0.16)))
		made.set_stylebox("pressed", type, _box(Color(ROW, 0.22)))
		made.set_stylebox("hover_pressed", type, _box(Color(ROW, 0.22)))
		made.set_stylebox("focus", type, focus)
		made.set_color("font_color", type, TEXT)
		made.set_color("font_hover_color", type, TEXT)
		made.set_color("font_pressed_color", type, TEXT)
		made.set_color("font_focus_color", type, TEXT)
		made.set_color("font_hover_pressed_color", type, TEXT)
	made.set_stylebox("focus", "HSlider", focus)
	var filled := _box(ACCENT, 3)
	filled.content_margin_top = 3
	filled.content_margin_bottom = 3
	var groove := _box(Color(1, 1, 1, 0.18), 3)
	groove.content_margin_top = 3
	groove.content_margin_bottom = 3
	made.set_stylebox("slider", "HSlider", groove)
	made.set_stylebox("grabber_area", "HSlider", filled)
	made.set_stylebox("grabber_area_highlight", "HSlider", filled)
	return made


static func _box(color: Color, radius := 6) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box
