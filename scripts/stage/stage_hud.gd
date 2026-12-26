class_name StageHud
extends CanvasLayer
## Clock at the top, countdown and results in the middle.

const TEXT := Color("f4f0e4")
const MUTED := Color("c3cdc4")
const FASTER := Color("7ddc7a")
const SLOWER := Color("ff8f73")
const SIGN := Color("f6c521")
const SPLIT_SHOWN := 4.0

var _clock := _label(44, TEXT)
var _best := _label(20, MUTED)
var _split := _label(30, TEXT)
var _middle := _label(110, TEXT)
var _result := _label(30, TEXT)
var _hint := _label(24, SIGN)
var _split_left := 0.0




func _ready() -> void:
	var top := _column(Control.PRESET_CENTER_TOP)
	top.position.y = 14
	for label: Label in [_clock, _best, _split]:
		top.add_child(label)
	var centre := _column(Control.PRESET_CENTER)
	for label: Label in [_middle, _result, _hint]:
		centre.add_child(label)


func _process(delta: float) -> void:
	if _split_left > 0.0:
		_split_left -= delta
		_split.visible = _split_left > 0.0


func reset(best: float) -> void:
	_clock.text = StageClock.format(0.0)
	_best.text = "Bästa tid %s" % StageClock.format(best) if best > 0.0 else ""
	_split.text = ""
	_result.text = ""
	_middle.text = ""
	_hint.text = ""


func show_time(seconds: float) -> void:
	_clock.text = StageClock.format(seconds)


func show_countdown(seconds_left: float) -> void:
	_middle.text = str(ceili(seconds_left))


func show_go() -> void:
	_middle.text = "KÖR!"
	await get_tree().create_timer(1.0).timeout
	if _middle.text == "KÖR!":
		_middle.text = ""


## The best time at the same split is 0 when there is none to compare with.
func show_split(index: int, seconds: float, best: float) -> void:
	_split.text = "Mellantid %d   %s" % [index + 1, StageClock.format(seconds)]
	_split.modulate = TEXT
	if best > 0.0:
		_split.text += "   " + StageClock.format_difference(seconds - best)
		_split.modulate = FASTER if seconds < best else SLOWER
	_split.visible = true
	_split_left = SPLIT_SHOWN


func show_result(seconds: float, previous_best: float, is_best: bool) -> void:
	_clock.text = StageClock.format(seconds)
	_middle.text = StageClock.format(seconds)
	if previous_best <= 0.0:
		_result.text = "I mål! Första tiden att slå."
	elif is_best:
		_result.text = "Ny bästa tid, %s sekunder snabbare!" % StageClock.format_difference(
			previous_best - seconds
		).substr(1)
	else:
		_result.text = "%s från bästa tiden %s" % [
			StageClock.format_difference(seconds - previous_best), StageClock.format(previous_best)
		]
	_hint.text = "Backspace kör sträckan igen"


func show_off_road(is_off: bool) -> void:
	_hint.text = "R ställer tillbaka bilen på vägen" if is_off else ""


func _column(preset: Control.LayoutPreset) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(preset)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = (
		Control.GROW_DIRECTION_BOTH if preset == Control.PRESET_CENTER else Control.GROW_DIRECTION_END
	)
	add_child(column)
	return column


static func _label(size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.07, 0.85))
	label.add_theme_constant_override("outline_size", maxi(6, size / 6))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label
