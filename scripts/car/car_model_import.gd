@tool
extends EditorScenePostImport
## Gives an imported car model its game materials. The model's materials are
## matched by name, so assets/cars/README.md lists the names to use.

const SURFACE := preload("res://assets/cars/shaders/car_surface.gdshader")
const GLASS := preload("res://assets/cars/shaders/car_glass.gdshader")
const TEXTURES := "res://assets/cars/textures/"

## Paint and trim that gathers dust: [clearcoat, flakes, dirt].
const DUSTY := {
	"Paint": [1.0, 0.0, 0.40],
	"BlackTrim": [0.0, 0.0, 0.45],
	"Rubber": [0.0, 0.0, 0.35],
	"Tyre": [0.0, 0.0, 0.62],
	"Rim": [0.35, 0.0, 0.30],
	"Underbody": [0.0, 0.0, 0.9],
	"Chrome": [0.0, 0.0, 0.18],
	"Plate": [0.0, 0.0, 0.25],
}
## Normal map, tiles per metre and strength.
const DETAIL := {
	"HeadlightGlass": ["lamp_lens_normal.png", 14.0, 0.55],
	"BrakeLight": ["tail_lens_normal.png", 10.0, 0.35],
	"ReverseLight": ["tail_lens_normal.png", 10.0, 0.35],
	"RedReflector": ["tail_lens_normal.png", 10.0, 0.35],
	"ClearLens": ["tail_lens_normal.png", 10.0, 0.35],
	"Indicator": ["tail_lens_normal.png", 10.0, 0.35],
	"Interior": ["grain_normal.png", 9.0, 0.35],
	"Seat": ["cloth_normal.png", 9.0, 0.35],
	"DoorCard": ["cloth_normal.png", 9.0, 0.2],
	"Headliner": ["cloth_normal.png", 9.0, 0.15],
}

var _made := {}


func _post_import(scene: Node) -> Object:
	var front := scene.find_child("WheelFL", true, false) as Node3D
	var half_wheelbase := absf(front.position.z) if front != null else 1.3
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var original := node.mesh.surface_get_material(i) as StandardMaterial3D
			if original != null:
				var on_wheel := String(node.name).begins_with("Wheel")
				node.mesh.surface_set_material(i, _material(original, half_wheelbase, on_wheel))
	return scene


func _material(original: StandardMaterial3D, half_wheelbase: float, on_wheel: bool) -> Material:
	var id := original.resource_name
	var key := "%s%s" % [id, "W" if on_wheel else ""]
	if not _made.has(key):
		_made[key] = _build(original, id, half_wheelbase, on_wheel)
	return _made[key]


func _build(original: StandardMaterial3D, id: String, half_wheelbase: float, on_wheel: bool) -> Material:
	if id == "Glass":
		var glass := ShaderMaterial.new()
		glass.shader = GLASS
		glass.resource_name = id
		return glass
	if DUSTY.has(id):
		var values: Array = DUSTY[id]
		var paint := ShaderMaterial.new()
		paint.shader = SURFACE
		paint.resource_name = id
		paint.set_shader_parameter("base_color", original.albedo_color)
		paint.set_shader_parameter("metallic", original.metallic)
		paint.set_shader_parameter("roughness", original.roughness)
		paint.set_shader_parameter("clearcoat", values[0])
		paint.set_shader_parameter("flakes", 1.0 if id == "Paint" and original.metallic > 0.2 else 0.0)
		paint.set_shader_parameter("dirt", values[2])
		# a wheel's own origin is its hub, so dust covers it evenly
		paint.set_shader_parameter("half_wheelbase", 0.0 if on_wheel else half_wheelbase)
		return paint
	var material := original.duplicate() as StandardMaterial3D
	material.resource_name = id
	if DETAIL.has(id):
		var detail: Array = DETAIL[id]
		material.normal_enabled = true
		material.normal_texture = load(TEXTURES + detail[0])
		material.normal_scale = detail[2]
		material.uv1_triplanar = true
		material.uv1_scale = Vector3.ONE * detail[1]
	if id in ["BrakeLight", "ReverseLight", "RedReflector", "ClearLens", "Indicator"]:
		material.albedo_texture = load(TEXTURES + "tail_lens.png")
		material.clearcoat_enabled = true
		material.clearcoat_roughness = 0.05
	return material
