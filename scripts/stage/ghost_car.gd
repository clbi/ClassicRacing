class_name GhostCar
extends Node3D
## A see-through car that drives an earlier run again. Nothing can touch it.

## Closer to the player's car than this it fades away, so that it never blocks the view.
const HIDDEN_WITHIN := 4.0
const FULL_FROM := 11.0
const OPACITY := 0.34

var _run: GhostRun
var _spec: CarSpec
var _material := StandardMaterial3D.new()
var _wheels: Array[Node3D] = []


func _init(run: GhostRun, spec: CarSpec) -> void:
	_run = run
	_spec = spec


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	_material.albedo_color = Color(0.62, 0.86, 1.0, OPACITY)
	_material.emission_enabled = true
	_material.emission = Color(0.1, 0.2, 0.28)
	_material.roughness = 0.4
	var model: Node3D = _spec.model.instantiate() if _spec.model != null else PlaceholderCar.build(_spec)
	add_child(model)
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheels = _spec.place_wheels(model)


func show_at(time: float, player: Vector3) -> void:
	var before := global_position
	global_transform = _run.at_time(time)
	var rolled := (global_position - before).length() / _spec.wheel_radius
	for wheel in _wheels:
		wheel.rotate_object_local(Vector3.RIGHT, -minf(rolled, 1.0))
	var away := global_position.distance_to(player)
	var strength := smoothstep(HIDDEN_WITHIN, FULL_FROM, away)
	visible = strength > 0.02 and time < _run.duration() + 1.0
	_material.albedo_color.a = OPACITY * strength
