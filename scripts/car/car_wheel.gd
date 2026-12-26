class_name CarWheel
extends RefCounted
## State of one wheel. Effects and sound read it, Car writes it.

var is_front := false
var side := 1.0  # -1 left, 1 right
var mount := Vector3.ZERO  # Hub position at rest, in the car's space.
var static_load := 0.0
var spring := 0.0
var damper := 0.0

var in_contact := false
var contact_point := Vector3.ZERO
var contact_normal := Vector3.UP
var surface: Surface
var load_force := 0.0
var compression := 0.0  # Metres above (+) or below (-) the rest position.
var spin := 0.0  # rad/s, positive forwards
var rotation := 0.0
var steer_angle := 0.0
## Combined slip: 1 is the best grip, above 1 the tyre slides.
var slip := 0.0
## How fast the rubber moves over the ground, in m/s.
var slip_speed := 0.0
var force := Vector2.ZERO  # Along the wheel (x) and to its right (y).

var visual: Node3D


## Tyre force along (x) and to the right (y) for a given spin.
func tyre_force(at_spin: float, radius: float, velocity: Vector2) -> Vector2:
	var reference := maxf(absf(velocity.x), 3.0)
	var normalised := Vector2(
		(at_spin * radius - velocity.x) / reference / surface.peak_slip_ratio,
		-velocity.y / reference / surface.peak_slip_angle
	)
	var amount := normalised.length()
	if amount < 0.00001:
		return Vector2.ZERO
	var overload := load_force / static_load - 1.0
	var limit := surface.grip * load_force * clampf(1.0 - 0.08 * overload, 0.7, 1.1)
	# Peaks at exactly 1 when amount is 1, then falls off.
	var shape := sin(surface.falloff * atan(tan(PI / 2 / surface.falloff) * amount)) if surface.falloff > 1.0 else minf(amount, 1.0)
	slip = amount
	return normalised / amount * limit * shape
