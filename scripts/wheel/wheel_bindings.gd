class_name WheelBindings
extends RefCounted
## Which axis or button each driving control uses, as found by the wheel test.

const PATH := "user://wheel.cfg"

var guid: String
var controls: Dictionary  # id -> ControlBinding, or missing


func _init(p_guid: String, p_controls: Dictionary) -> void:
	guid = p_guid
	controls = p_controls


## The usual layout of an Xbox controller, which the wheel pretends to be.
static func standard() -> WheelBindings:
	return WheelBindings.new("", {
		"steer_left": ControlBinding.axis(JOY_AXIS_LEFT_X, 0.0, -1.0, 0),
		"steer_right": ControlBinding.axis(JOY_AXIS_LEFT_X, 0.0, 1.0, 0),
		"throttle": ControlBinding.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0, 1.0, 0),
		"brake": ControlBinding.axis(JOY_AXIS_TRIGGER_LEFT, 0.0, 1.0, 0),
		"paddle_up": ControlBinding.button(JOY_BUTTON_RIGHT_SHOULDER),
		"paddle_down": ControlBinding.button(JOY_BUTTON_LEFT_SHOULDER),
		"handbrake": ControlBinding.button(JOY_BUTTON_A),
	})


static func load_saved() -> WheelBindings:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return standard()
	var found := {}
	for id in file.get_sections():
		if id == "wheel":
			continue
		if file.get_value(id, "kind") == ControlBinding.Kind.BUTTON:
			found[id] = ControlBinding.button(file.get_value(id, "index"))
		else:
			found[id] = ControlBinding.axis(
				file.get_value(id, "index"), file.get_value(id, "rest"), file.get_value(id, "full"), 0
			)
	return WheelBindings.new(file.get_value("wheel", "guid", ""), found)


func save() -> void:
	var file := ConfigFile.new()
	file.set_value("wheel", "guid", guid)
	for id: String in controls:
		var binding: ControlBinding = controls[id]
		if binding == null:
			continue
		file.set_value(id, "kind", binding.kind)
		file.set_value(id, "index", binding.index)
		file.set_value(id, "rest", binding.rest)
		file.set_value(id, "full", binding.full)
	file.save(PATH)


## The connected device these belong to, otherwise the first one, or -1.
func device() -> int:
	var connected := Input.get_connected_joypads()
	for candidate in connected:
		if Input.get_joy_guid(candidate) == guid:
			return candidate
	return -1 if connected.is_empty() else connected[0]


func read(from_device: int, id: String) -> float:
	var binding: ControlBinding = controls.get(id)
	if binding == null or from_device < 0:
		return 0.0
	if binding.kind == ControlBinding.Kind.BUTTON:
		return 1.0 if Input.is_joy_button_pressed(from_device, binding.index) else 0.0
	return binding.value({binding.index: Input.get_joy_axis(from_device, binding.index)}, {})
