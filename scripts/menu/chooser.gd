class_name Chooser
extends Button
## Picks one of a few names, by clicking its left or right half or with left and right.

signal changed(index: int)

var names: Array = []
var index := 0


func _init(p_names: Array, selected: int) -> void:
	names = p_names
	index = maxi(selected, 0)
	custom_minimum_size.y = 48
	size_flags_horizontal = SIZE_EXPAND_FILL
	add_theme_font_size_override("font_size", 21)
	_refresh()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if click.pressed:
			grab_focus()
			_step(-1 if click.position.x < size.x / 2.0 else 1)
	elif event.is_action_pressed("ui_left", true):
		accept_event()
		_step(-1)
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_accept"):
		accept_event()
		_step(1)


func _step(direction: int) -> void:
	index = wrapi(index + direction, 0, names.size())
	_refresh()
	changed.emit(index)


func _refresh() -> void:
	text = names[index]


func _draw() -> void:
	var middle := size.y / 2.0
	for side: float in [-1.0, 1.0]:
		var x := 22.0 if side < 0.0 else size.x - 22.0
		draw_polyline(PackedVector2Array([
			Vector2(x - side * 4, middle - 8), Vector2(x + side * 4, middle), Vector2(x - side * 4, middle + 8)
		]), MenuStyle.ACCENT, 3.0, true)
