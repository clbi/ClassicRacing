class_name WheelReport
extends RefCounted
## Turns the findings of the wheel test into text the player can read and send on.

const STEPLESS_READINGS := 8


static func describe(binding: ControlBinding) -> String:
	if binding == null:
		return "hittades inte"
	if binding.kind == ControlBinding.Kind.BUTTON:
		return "knapp %d (av/på)" % binding.index
	return "axel %d, %.2f till %.2f, %s" % [
		binding.index, binding.rest, binding.full, travel_type(binding)
	]


static func travel_type(binding: ControlBinding) -> String:
	if binding.kind == ControlBinding.Kind.BUTTON or binding.intermediate_values == 0:
		return "bara av/på"
	if binding.intermediate_values >= STEPLESS_READINGS:
		return "steglös (%d lägen)" % binding.intermediate_values
	return "osäkert om steglös (%d lägen)" % binding.intermediate_values


## controls: Array of [id, name]. bindings: id -> ControlBinding or null.
static func build(
	device: Dictionary, controls: Array, bindings: Dictionary, vibration: String
) -> String:
	var lines: Array[String] = ["ClassicRacing rattest %s" % device.version]
	lines.append("Ratt: %s" % device.name)
	lines.append("Id: %s, känd av Godot: %s" % [device.guid, "ja" if device.known else "nej"])
	lines.append("Info: %s" % JSON.stringify(device.info))
	for control: Array in controls:
		lines.append("%s: %s" % [control[1], describe(bindings.get(control[0]))])
	for pair: Array in [["stick_up", "paddle_up"], ["stick_down", "paddle_down"]]:
		var stick: ControlBinding = bindings.get(pair[0])
		if stick != null and stick.same_signal_as(bindings.get(pair[1])):
			lines.append("Växelspak och paddel ger samma signal (%s)" % describe(stick))
	lines.append("Vibration: %s" % vibration)
	return "\n".join(lines)
