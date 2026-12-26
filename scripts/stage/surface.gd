class_name Surface
extends Resource
## What the tyres are rolling on.

## What it sounds like: gravel, grass or asphalt.
@export var sound := &"gravel"
## Friction coefficient at the best slip.
@export var grip := 0.75
## Slip angle (as tan) and slip ratio where grip peaks. Loose surfaces peak late.
@export var peak_slip_angle := 0.22
@export var peak_slip_ratio := 0.16
## 1 keeps full grip in a slide, 1.6 loses a lot of it.
@export_range(1.0, 1.9) var falloff := 1.2
@export var rolling_resistance := 0.025
## Height of the bumps in metres.
@export var roughness := 0.012
## 0 for asphalt, 1 for dry gravel. Used by effects.
@export_range(0.0, 1.0) var dust := 1.0
@export var dust_color := Color(0.62, 0.55, 0.45)


## Surfaces are named by Stage.surface_at() and live in res://surfaces/<name>.tres.
static func named(id: StringName) -> Surface:
	return load("res://surfaces/%s.tres" % id)
