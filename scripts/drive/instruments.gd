class_name Instruments
extends Control
## Speed, gear and revs in the lower right corner.

const LINE := Color("e8e4d8")
const ACCENT := Color("f2b233")
const RED := Color("d9534f")
const START := deg_to_rad(140.0)
const SWEEP := deg_to_rad(260.0)

var car: Car


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var font := get_theme_default_font()
	if GameSettings.show_fps:
		draw_string(font, Vector2(size.x - 110, 26), "%d b/s" % Engine.get_frames_per_second(),
			HORIZONTAL_ALIGNMENT_RIGHT, 90, 16, LINE)
	var centre := size - Vector2(130, 125)
	var radius := 88.0
	var top := ceilf(car.spec.max_rpm / 1000.0) * 1000.0
	draw_circle(centre, radius + 16, Color(0.05, 0.07, 0.07, 0.6))
	draw_arc(centre, radius, START, START + SWEEP, 64, Color(LINE, 0.35), 5.0, true)
	draw_arc(centre, radius, START + SWEEP * car.spec.max_rpm * 0.94 / top, START + SWEEP, 16, RED, 5.0, true)
	for thousand in int(top / 1000.0) + 1:
		var tick := Vector2.from_angle(START + SWEEP * thousand * 1000.0 / top)
		draw_line(centre + tick * (radius - 9), centre + tick * radius, LINE, 2.0, true)
	var needle := Vector2.from_angle(START + SWEEP * clampf(car.engine_rpm / top, 0.0, 1.0))
	draw_line(centre + needle * 50, centre + needle * (radius + 2), ACCENT, 4.0, true)

	var kmh := str(roundi(absf(car.forward_speed()) * 3.6))
	draw_string(font, centre + Vector2(-60, 12), kmh, HORIZONTAL_ALIGNMENT_CENTER, 120, 40, LINE)
	draw_string(font, centre + Vector2(-60, 32), "km/h", HORIZONTAL_ALIGNMENT_CENTER, 120, 14, LINE)
	var gear := "R" if car.gear < 0 else "N" if car.gear == 0 else str(car.gear)
	draw_string(font, centre + Vector2(-60, 78), gear, HORIZONTAL_ALIGNMENT_CENTER, 120, 34, ACCENT)
