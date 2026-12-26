class_name ControlBinding
extends RefCounted
## Which physical axis or button a driving control (throttle, paddle...) sits on.

enum Kind { AXIS, BUTTON }

var kind: Kind
var index: int
## Axis value when untouched and when fully applied. Unused for buttons.
var rest := 0.0
var full := 1.0
## Distinct readings seen between 10 and 90 % of the travel.
var intermediate_values := 0


static func axis(p_index: int, p_rest: float, p_full: float, p_intermediate: int) -> ControlBinding:
	var binding := ControlBinding.new()
	binding.kind = Kind.AXIS
	binding.index = p_index
	binding.rest = p_rest
	binding.full = p_full
	binding.intermediate_values = p_intermediate
	return binding


static func button(p_index: int) -> ControlBinding:
	var binding := ControlBinding.new()
	binding.kind = Kind.BUTTON
	binding.index = p_index
	return binding


## How far the control is applied, 0 to 1.
func value(axes: Dictionary, buttons: Dictionary) -> float:
	if kind == Kind.BUTTON:
		return 1.0 if buttons.get(index, false) else 0.0
	return clampf(inverse_lerp(rest, full, axes.get(index, rest)), 0.0, 1.0)


func same_signal_as(other: ControlBinding) -> bool:
	return (
		other != null
		and kind == other.kind
		and index == other.index
		and (kind == Kind.BUTTON or signf(full - rest) == signf(other.full - other.rest))
	)
