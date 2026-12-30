extends Control
## Walks the player through every control on the wheel and reports what it found.

enum Phase { CONNECT, WAKE, DETECT, VIBRATION, DONE }

## [id, name in the report, instruction]
const CONTROLS := [
	["steer_left", "Ratt vänster", "Vrid ratten hela vägen åt vänster och släpp den."],
	["steer_right", "Ratt höger", "Vrid ratten hela vägen åt höger och släpp den."],
	["throttle", "Gas", "Trampa långsamt ner gasen i botten och släpp."],
	["brake", "Broms", "Trampa långsamt ner bromsen i botten och släpp."],
	["paddle_up", "Höger paddel", "Dra i höger paddel och släpp."],
	["paddle_down", "Vänster paddel", "Dra i vänster paddel och släpp."],
	["stick_up", "Växelspak framåt", "För växelspaken framåt och släpp."],
	["stick_down", "Växelspak bakåt", "För växelspaken bakåt och släpp."],
	["handbrake", "Handbroms", "Tryck på den knapp på ratten som du vill ha som handbroms."],
]
const ANALOG := ["steer_left", "steer_right", "throttle", "brake"]
const NO_DEVICE := -1
const REPORT_PATH := "user://rattrapport.txt"
const TEXT := Color("e8e4d8")
const MUTED := Color("9fb0ab")

var phase := Phase.CONNECT
var step := 0
var device := NO_DEVICE
var axes := {}
var buttons := {}
var bindings := {}
var vibration := "inte testad"
var report := ""

var _detector: ControlDetector
var _rest_axes := {}  # Axis values with everything released.
var _seen_input := false
var _view: WheelView
var _heading: Label
var _instruction: Label
var _hint: Label
var _found: Label
var _raw: Label
var _actions: HBoxContainer


func _ready() -> void:
	_build_ui()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	var connected := Input.get_connected_joypads()
	if not connected.is_empty():
		_use_device(connected[0])
	_show_phase()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_on_key(event.keycode)
		return
	if not (event is InputEventJoypadMotion or event is InputEventJoypadButton):
		return
	if event.device != device:
		# With several controllers connected, the one the player touches first is the wheel.
		var deliberate: bool = event is InputEventJoypadButton or absf(event.axis_value) > 0.5
		if phase > Phase.WAKE or _seen_input or not deliberate:
			return
		_use_device(event.device)
		_show_phase()

	if event is InputEventJoypadMotion:
		axes[event.axis] = event.axis_value
	else:
		buttons[event.button_index] = event.pressed
	if phase == Phase.WAKE and not _seen_input:
		if event is InputEventJoypadButton or absf(event.axis_value) > 0.5:
			_seen_input = true
			_show_phase()
	elif phase == Phase.DETECT:
		_detect(event)
	elif phase > Phase.DETECT and event is InputEventJoypadButton and event.pressed:
		_shift(event.button_index)
	_refresh_live()


func _on_joy_connection_changed(changed: int, connected: bool) -> void:
	if connected and device == NO_DEVICE:
		_use_device(changed)
	elif not connected and changed == device:
		device = NO_DEVICE
		phase = Phase.CONNECT
		var others := Input.get_connected_joypads()
		if not others.is_empty():
			_use_device(others[0])
	else:
		return
	_show_phase()


func _on_key(key: Key) -> void:
	# The wheel's own buttons must not press on-screen buttons, so those never take focus
	# and the keyboard is handled here instead.
	if key == KEY_ENTER or key == KEY_KP_ENTER or key == KEY_SPACE:
		if phase == Phase.WAKE and _seen_input:
			start_detection()


func _use_device(new_device: int) -> void:
	device = new_device
	phase = Phase.WAKE
	_seen_input = false
	bindings = {}
	buttons = {}
	axes = {}
	for axis in JOY_AXIS_MAX:
		var value := Input.get_joy_axis(device, axis)
		if value != 0.0:
			axes[axis] = value


func start_detection() -> void:
	bindings = {}
	vibration = "inte testad"
	_view.gear = 0
	phase = Phase.DETECT
	step = 0
	_rest_axes = axes.duplicate()
	_start_step()


func _start_step() -> void:
	if step >= CONTROLS.size():
		phase = Phase.VIBRATION
	else:
		_detector = ControlDetector.new(_rest_axes, _ignored_controls())
	_show_phase()


## Paddles are not ignored: on some wheels the gear stick sends the same signal as they do.
func _ignored_controls() -> Array[ControlBinding]:
	var ignored: Array[ControlBinding] = []
	for id: String in ANALOG:
		if bindings.get(id) != null:
			ignored.append(bindings[id])
	return ignored


func _detect(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		_detector.feed_axis(event.axis, event.axis_value)
	else:
		_detector.feed_button(event.button_index, event.pressed)
	if _detector.result != null:
		_finish_step(_detector.result)


func _finish_step(binding: ControlBinding) -> void:
	bindings[CONTROLS[step][0]] = binding
	step += 1
	_start_step()


func _shift(button: int) -> void:
	for control: Array in [["paddle_up", 1], ["paddle_down", -1], ["stick_up", 1], ["stick_down", -1]]:
		var binding: ControlBinding = bindings.get(control[0])
		if binding != null and binding.kind == ControlBinding.Kind.BUTTON and binding.index == button:
			_view.gear = clampi(_view.gear + control[1], -1, 5)
			return


func _leave() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _vibrate(weak: float, strong: float) -> void:
	Input.start_joy_vibration(device, weak, strong, 1.0)


func _finish(felt_vibration: bool) -> void:
	vibration = "känns" if felt_vibration else "känns inte"
	phase = Phase.DONE
	WheelBindings.new(Input.get_joy_guid(device), bindings).save()
	report = WheelReport.build({
		"version": ProjectSettings.get_setting("application/config/version"),
		"name": Input.get_joy_name(device),
		"guid": Input.get_joy_guid(device),
		"known": Input.is_joy_known(device),
		"info": Input.get_joy_info(device),
	}, CONTROLS, bindings, vibration)
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(report)
	_show_phase()


func _show_phase() -> void:
	for child in _actions.get_children():
		child.queue_free()
	_hint.text = ""
	match phase:
		Phase.CONNECT:
			_heading.text = "Ingen ratt hittad"
			_instruction.text = "Koppla in ratten i datorn."
			_hint.text = "Sitter den redan i? Dra ur kabeln, vänta några sekunder och sätt i den igen."
			_add_action("Till startmenyn", _leave)
		Phase.WAKE:
			_heading.text = "Väck ratten"
			_instruction.text = "Vrid ratten åt båda hållen och trampa på båda pedalerna. Släpp sedan allt."
			_hint.text = "Lampan på ratten ska lysa grönt. Lyser den rött håller du in MODE i tre sekunder."
			if _seen_input:
				_add_action("Allt är släppt, börja", start_detection)
			_add_action("Till startmenyn", _leave)
		Phase.DETECT:
			_heading.text = "Steg %d av %d" % [step + 1, CONTROLS.size() + 1]
			_instruction.text = CONTROLS[step][2]
			_hint.text = "Händer inget? Välj Hoppa över, så noteras det i resultatet."
			_add_action("Hoppa över", _finish_step.bind(null))
			_add_action("Börja om", start_detection)
		Phase.VIBRATION:
			_heading.text = "Steg %d av %d" % [CONTROLS.size() + 1, CONTROLS.size() + 1]
			_instruction.text = "Håll i ratten och prova vibrationerna. Känner du dem?"
			_add_action("Svag", _vibrate.bind(0.6, 0.0))
			_add_action("Stark", _vibrate.bind(0.0, 1.0))
			_add_action("Ja, det känns", _finish.bind(true))
			_add_action("Nej, inget", _finish.bind(false))
		Phase.DONE:
			_heading.text = "Klart!"
			_instruction.text = "Ratten är inställd. Prova här att allt följer med, och kör sedan."
			_hint.text = "Fungerar något konstigt? Kopiera resultatet och skicka det till Claude."
			_add_action("Kopiera resultatet", func() -> void: DisplayServer.clipboard_set(report))
			_add_action("Testa igen", start_detection)
			_add_action("Till startmenyn", _leave)
	_refresh_live()


func _refresh_live() -> void:
	_view.steering = _amount("steer_right") - _amount("steer_left")
	_view.throttle = _amount("throttle")
	_view.brake = _amount("brake")
	_view.queue_redraw()

	var lines: Array[String] = []
	for control: Array in CONTROLS:
		if bindings.has(control[0]):
			lines.append("%s: %s" % [control[1], WheelReport.describe(bindings[control[0]])])
	if phase == Phase.DONE:
		lines.append("Vibration: %s" % vibration)
	_found.text = "\n".join(lines)

	if device == NO_DEVICE:
		_raw.text = ""
		return
	var axis_text: Array[String] = []
	for axis: int in axes:
		axis_text.append("%d: %.2f" % [axis, axes[axis]])
	var down: Array = buttons.keys().filter(func(b: int) -> bool: return buttons[b])
	_raw.text = "%s\nAxlar   %s\nKnappar nere   %s\nVäxel   %s" % [
		Input.get_joy_name(device), "   ".join(axis_text), ", ".join(down.map(str)), _gear_name()
	]


func _amount(id: String) -> float:
	var binding: ControlBinding = bindings.get(id)
	return 0.0 if binding == null else binding.value(axes, buttons)


func _gear_name() -> String:
	match _view.gear:
		-1: return "R"
		0: return "N"
	return str(_view.gear)


func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 40)
	add_child(margin)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 40)
	margin.add_child(columns)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(left)
	_view = WheelView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_view)
	_raw = _add_label(left, 16, MUTED)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 16)
	columns.add_child(right)
	_heading = _add_label(right, 22, WheelView.ACCENT)
	_instruction = _add_label(right, 32, TEXT)
	_hint = _add_label(right, 18, MUTED)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 12)
	right.add_child(_actions)
	_found = _add_label(right, 17, TEXT)


func _add_label(parent: Node, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _add_action(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 48
	button.add_theme_font_size_override("font_size", 18)
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = WheelView.DIM.lightened(0.0 if state == "normal" else 0.15)
		style.set_corner_radius_all(6)
		style.content_margin_left = 18
		style.content_margin_right = 18
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(action)
	_actions.add_child(button)
