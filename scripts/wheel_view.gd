class_name WheelView
extends Control
## Live picture of the wheel, pedals and gear.

const LINE := Color("e8e4d8")
const DIM := Color("33413f")
const ACCENT := Color("f2b233")
const BRAKE := Color("d9534f")
const HALF_TURN_DEGREES := 90.0  # The wheel turns 180 degrees lock to lock.

var steering := 0.0  # -1 left, 1 right
var throttle := 0.0
var brake := 0.0
var gear := 0


func _draw() -> void:
	var font := get_theme_default_font()
	var centre := Vector2(size.x * 0.36, size.y * 0.5)
	var radius := minf(size.x * 0.3, size.y * 0.42)

	draw_set_transform(centre, deg_to_rad(steering * HALF_TURN_DEGREES))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 96, LINE, 20.0, true)
	for angle: float in [0.0, 90.0, 180.0]:
		draw_line(Vector2.ZERO, Vector2.from_angle(deg_to_rad(angle)) * (radius - 8), LINE, 16.0, true)
	draw_arc(Vector2.ZERO, radius, -PI / 2 - 0.09, -PI / 2 + 0.09, 8, ACCENT, 22.0, true)
	draw_circle(Vector2.ZERO, radius * 0.24, LINE)
	draw_set_transform(Vector2.ZERO)

	var degrees := "%d°" % roundi(steering * HALF_TURN_DEGREES)
	draw_string(font, centre + Vector2(-60, 9), degrees, HORIZONTAL_ALIGNMENT_CENTER, 120, 26, Color("172020"))

	_draw_bar(font, size.x * 0.75, "Broms", brake, BRAKE)
	_draw_bar(font, size.x * 0.87, "Gas", throttle, ACCENT)


func _draw_bar(font: Font, x: float, label: String, amount: float, color: Color) -> void:
	var box := Rect2(x, size.y * 0.1, 44, size.y * 0.72)
	draw_rect(box, DIM)
	var height := box.size.y * amount
	draw_rect(Rect2(box.position.x, box.end.y - height, box.size.x, height), color)
	draw_string(font, Vector2(x - 28, box.end.y + 28), label, HORIZONTAL_ALIGNMENT_CENTER, 100, 18, LINE)
	draw_string(font, Vector2(x - 28, box.position.y - 10), "%d %%" % roundi(amount * 100), HORIZONTAL_ALIGNMENT_CENTER, 100, 18, LINE)
