class_name ControlDetector
extends RefCounted
## Works out which axis or button the player used, from "apply it fully, then let go".

const MIN_TRAVEL := 0.5
const RELEASED_FRACTION := 0.25

## Null until a control has been applied and released.
var result: ControlBinding

var _baseline: Dictionary
var _ignored: Array[ControlBinding]
var _peaks := {}  # Vector2i(axis, direction) -> furthest travel from the baseline
var _readings := {}  # Vector2i(axis, direction) -> {rounded travel: true}
var _pressed := {}


## baseline: axis values with everything released.
## ignored: controls already found, which the player may touch by accident.
func _init(baseline: Dictionary, ignored: Array[ControlBinding] = []) -> void:
	_baseline = baseline.duplicate()
	_ignored = ignored


func feed_axis(index: int, value: float) -> void:
	if result != null:
		return
	var offset: float = value - _baseline.get(index, 0.0)
	for direction: int in [-1, 1]:
		var key := Vector2i(index, direction)
		if _is_ignored_axis(key):
			continue
		var travel := maxf(offset * direction, 0.0)
		if travel > 0.0:
			_peaks[key] = maxf(_peaks.get(key, 0.0), travel)
			_readings.get_or_add(key, {})[snappedf(travel, 0.01)] = true
		var peak: float = _peaks.get(key, 0.0)
		if peak >= MIN_TRAVEL and travel <= peak * RELEASED_FRACTION:
			_finish_axis(key, peak)
			return


func feed_button(index: int, pressed: bool) -> void:
	if result != null or _is_ignored_button(index):
		return
	if pressed:
		_pressed[index] = true
	elif _pressed.has(index) and not _axis_in_use():
		# Some wheels report a pedal as both a button and an axis. The axis says more, so it wins.
		result = ControlBinding.button(index)


func _finish_axis(key: Vector2i, peak: float) -> void:
	var intermediate := 0
	for travel: float in _readings[key]:
		if travel > peak * 0.1 and travel < peak * 0.9:
			intermediate += 1
	var rest: float = _baseline.get(key.x, 0.0)
	result = ControlBinding.axis(key.x, rest, rest + peak * key.y, intermediate)


func _axis_in_use() -> bool:
	return _peaks.values().any(func(peak: float) -> bool: return peak >= MIN_TRAVEL)


func _is_ignored_axis(key: Vector2i) -> bool:
	return _ignored.any(func(b: ControlBinding) -> bool:
		return (
			b.kind == ControlBinding.Kind.AXIS
			and b.index == key.x
			and signf(b.full - b.rest) == key.y
		))


func _is_ignored_button(index: int) -> bool:
	return _ignored.any(func(b: ControlBinding) -> bool:
		return b.kind == ControlBinding.Kind.BUTTON and b.index == index)
