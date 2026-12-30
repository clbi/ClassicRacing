class_name PaceNoteView
extends Control
## Shows the next two pace notes as arrows with their number and distance.

const PANEL := Color(0.05, 0.07, 0.07, 0.62)
const LINE := Color("f4f0e4")
const EASY := Color("9ed68b")
const MIDDLE := Color("f6c521")
const HARD := Color("ff7a5c")
const SHOWN_WITHIN := 260.0

var co_driver: CoDriver
var offset := 0.0


func _init() -> void:
	custom_minimum_size = Vector2(250, 104)
	size_flags_horizontal = SIZE_SHRINK_CENTER
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	visible = GameSettings.pace_arrows
	queue_redraw()


func _draw() -> void:
	if co_driver == null:
		return
	var notes := co_driver.upcoming(2, SHOWN_WITHIN)
	if notes.is_empty():
		return
	var big := 104.0
	var small := 74.0
	var left := (size.x - big - (small + 8.0 if notes.size() > 1 else 0.0)) / 2.0
	_draw_note(notes[0], Rect2(left, 0, big, big), 1.0)
	if notes.size() > 1:
		_draw_note(notes[1], Rect2(left + big + 8.0, big - small, small, small), 0.75)


func _draw_note(note: PaceNotes.Note, box: Rect2, strength: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(10)
	draw_style_box(style, box)
	var unit := box.size.x / 100.0
	var origin := box.position
	var font := get_theme_default_font()
	var color := Color(LINE, strength)
	match note.kind:
		PaceNotes.Kind.CREST:
			var hill := PackedVector2Array()
			for i in 17:
				var t := i / 16.0
				hill.append(origin + Vector2(16 + 68 * t, 62 - 30 * sin(t * PI)) * unit)
			draw_polyline(hill, color, 7.0 * unit, true)
		PaceNotes.Kind.FINISH:
			for x in 6:
				for y in 4:
					var square := Color(LINE if (x + y) % 2 == 0 else Color("1a1f1e"), strength)
					draw_rect(Rect2(origin + Vector2(20 + x * 10, 20 + y * 10) * unit, Vector2.ONE * 10 * unit), square)
		PaceNotes.Kind.CORNER:
			color = Color(HARD if note.grade <= 2 else MIDDLE if note.grade <= 4 else EASY, strength)
			_draw_arrow(note, origin, unit, color)
			var text := "" if note.grade == PaceNotes.HAIRPIN else str(note.grade)
			var at := origin + Vector2(10 if note.is_right else 56, 72) * unit
			draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, 34 * unit, int(40 * unit), color)
	var metres := maxi(0, roundi((note.from - offset) / 10.0) * 10)
	if metres > 0:
		draw_string(font, origin + Vector2(0, 95) * unit, "%d m" % metres, HORIZONTAL_ALIGNMENT_CENTER,
			box.size.x, int(15 * unit), Color(LINE, strength * 0.85))


## Bends more the slower the corner is.
func _draw_arrow(note: PaceNotes.Note, origin: Vector2, unit: float, color: Color) -> void:
	var turn := deg_to_rad(180.0 if note.grade == PaceNotes.HAIRPIN else [105.0, 88.0, 70.0, 52.0, 36.0, 22.0][note.grade - 1])
	var steps := 14
	var points := PackedVector2Array([Vector2(0, 0), Vector2(0, -16)])
	var heading := 0.0
	var length := 52.0 if note.grade == PaceNotes.HAIRPIN else 38.0
	for i in steps:
		heading += turn / steps
		points.append(points[-1] + Vector2(sin(heading), -cos(heading)) * length / steps)
	var ahead := Vector2(sin(heading), -cos(heading))
	var tip := points[-1] + ahead * 13.0
	var across := ahead.orthogonal() * 11.0
	var side := 1.0 if note.is_right else -1.0
	# Placed so that the drawing sits in the middle of its half of the box.
	var foot := origin + Vector2(50.0 - side * (18.0 if note.grade == PaceNotes.HAIRPIN else -8.0), 72.0) * unit
	var place := func(point: Vector2) -> Vector2: return foot + Vector2(point.x * side, point.y) * unit
	var shaft := PackedVector2Array()
	for point in points:
		shaft.append(place.call(point))
	draw_polyline(shaft, color, 8.0 * unit, true)
	draw_colored_polygon(PackedVector2Array([
		place.call(tip), place.call(points[-1] + across), place.call(points[-1] - across)
	]), color)
