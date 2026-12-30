class_name FinishMenu
extends Control
## The result after a stage, or after the whole rally, and what to do next.

signal again
signal next
signal left

var result: StageResult
## Best total before this rally, 0 when there was none. Only used when the rally is over.
var previous_total := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = MenuStyle.theme()
	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	add_child(centre)
	var panel := MenuStyle.panel()
	panel.custom_minimum_size.x = 560
	centre.add_child(panel)
	var box := MenuStyle.column(panel, 10)
	MenuStyle.label(box, "%s · %s" % [result.layout.display_name, result.car.display_name], 18, MenuStyle.MUTED)
	MenuStyle.label(box, StageClock.format(result.times[-1]), 56)
	MenuStyle.label(box, _verdict(), 20, StageHud.FASTER if result.is_best else MenuStyle.TEXT)
	_add_times(box)
	if Rally.active:
		_add_rally(box)

	var first: Button
	if Rally.active and not Rally.is_finished():
		first = MenuStyle.button(box, "Nästa sträcka", func() -> void: next.emit(), true)
		MenuStyle.button(box, "Avbryt rallyt", func() -> void: left.emit())
	else:
		first = MenuStyle.button(box, "Kör rallyt igen" if Rally.active else "Kör igen",
			func() -> void: again.emit(), true)
		MenuStyle.button(box, "Till startmenyn", func() -> void: left.emit())
	first.grab_focus()


func _verdict() -> String:
	if result.previous_best.is_empty():
		return "I mål! Första tiden att slå."
	var difference := StageClock.format_difference(result.times[-1] - result.previous_best[-1]).substr(1)
	if result.is_best:
		return "Ny bästa tid, %s sekunder snabbare!" % difference
	return "%s sekunder från bästa tiden %s" % [difference, StageClock.format(result.previous_best[-1])]


func _add_times(box: Control) -> void:
	var table := _table(box)
	for i in result.times.size():
		var is_last := i == result.times.size() - 1
		var old := 0.0 if result.previous_best.is_empty() else result.previous_best[i]
		_add_line(table, "Mål" if is_last else "Mellantid %d" % (i + 1), result.times[i], old)


func _add_rally(box: Control) -> void:
	MenuStyle.label(box, "Rallyt", 18, MenuStyle.ACCENT)
	var table := _table(box)
	var layouts := Stages.all()
	for i in Rally.totals.size():
		var before := 0.0 if i == 0 else Rally.totals[i - 1]
		_add_line(table, layouts[i].display_name, Rally.totals[i] - before, 0.0)
	_add_line(table, "Totalt", Rally.totals[-1], previous_total if Rally.is_finished() else 0.0)
	if Rally.is_finished() and (previous_total <= 0.0 or Rally.totals[-1] < previous_total):
		MenuStyle.label(box, "Bästa rallyt hittills med den här bilen!", 18, StageHud.FASTER)


func _table(box: Control) -> GridContainer:
	var table := GridContainer.new()
	table.columns = 3
	table.add_theme_constant_override("h_separation", 34)
	box.add_child(table)
	return table


## The difference is left out when there is no old time to compare with.
func _add_line(table: GridContainer, text: String, seconds: float, old: float) -> void:
	MenuStyle.label(table, text, 18, MenuStyle.MUTED).size_flags_horizontal = SIZE_EXPAND_FILL
	MenuStyle.label(table, StageClock.format(seconds)).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var difference := MenuStyle.label(table, "" if old <= 0.0 else StageClock.format_difference(seconds - old))
	difference.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	difference.custom_minimum_size.x = 80
	difference.modulate = StageHud.FASTER if seconds < old else StageHud.SLOWER
