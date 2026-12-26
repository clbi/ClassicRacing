class_name StageProps
extends Node3D
## Things people have put along the road: gates, corner signs, cottages and timber.

const FALU_RED := Color("8a2b1e")
const WHITE := Color("f1eee4")
const ROOF := Color("4a4543")
const SIGN_BLUE := Color("1f4e9c")
const SIGN_YELLOW := Color("f6c521")
const WOOD := Color("a27a4c")
const COTTAGE_CLEARING := 13.0
const TIMBER_CLEARING := 8.0
## Corners tighter than this get signs.
const SHARP := 60.0

var _terrain: StageTerrain
var _route: StageRoute
var _materials := {}


func _init(terrain: StageTerrain) -> void:
	_terrain = terrain
	_route = terrain.route


## A banner over the road that is driven under, with a post on each side.
func add_gate(offset: float, text: String, color: Color) -> void:
	var gate := _group(_route.transform_at(offset))
	# Stand straight up even on a hill.
	gate.basis = Basis(Vector3.UP, -_route.heading_at(offset))
	for side: float in [-6.8, 6.8]:
		_box(gate, Vector3(side, 2.1, 0), Vector3(0.22, 6.2, 0.22), WHITE, true)
	_box(gate, Vector3(0, 4.7, 0), Vector3(13.8, 1.0, 0.12), color)
	for facing: float in [0.0, PI]:
		var label := Label3D.new()
		label.text = text
		label.font_size = 160
		label.pixel_size = 0.005
		label.outline_size = 0
		label.modulate = WHITE
		label.position = Vector3(0, 4.7, 0.08 if facing == 0.0 else -0.08)
		label.rotation.y = facing
		gate.add_child(label)


## Blue and yellow arrow signs on the outside of every sharp corner.
func add_corner_signs() -> void:
	var offset := 0.0
	while offset < _route.length:
		var radius := _route.radius_at(offset)
		if absf(radius) > SHARP:
			offset += StageRoute.STEP
			continue
		var outside := -signf(radius) * 8.6
		var post := _group(_on_ground(offset, outside))
		# Turned towards the driver on the way in.
		post.basis = Basis(Vector3.UP, -_route.heading_at(offset - 12.0))
		_box(post, Vector3(0, 0.6, 0), Vector3(0.08, 1.6, 0.08), ROOF)
		_box(post, Vector3(0, 1.3, 0), Vector3(0.9, 0.7, 0.05), SIGN_BLUE)
		for half: float in [-1.0, 1.0]:
			var bar := _box(post, Vector3(0, 1.3 + half * 0.13, 0.03), Vector3(0.42, 0.13, 0.03), SIGN_YELLOW)
			bar.rotation.z = -half * signf(radius) * PI / 4.0
		offset += 11.0


func add_cottage(offset: float, lateral: float) -> void:
	var house := _group(_on_ground(offset, lateral))
	house.basis = Basis(Vector3.UP, -_route.heading_at(offset) - signf(lateral) * PI / 2.0)
	_box(house, Vector3(0, -0.6, 0), Vector3(8.2, 2.0, 5.7), Color("7d7a74"))
	_box(house, Vector3(0, 1.75, 0), Vector3(8.0, 2.9, 5.5), FALU_RED, true).material_override = _planks()
	for x: float in [-4.0, 4.0]:
		for z: float in [-2.75, 2.75]:
			_box(house, Vector3(x, 1.75, z), Vector3(0.22, 2.9, 0.22), WHITE)
	for x: float in [-2.4, 2.4]:
		_box(house, Vector3(x, 1.95, 2.76), Vector3(1.3, 1.3, 0.08), WHITE)
		_box(house, Vector3(x, 1.95, 2.79), Vector3(1.05, 1.05, 0.08), Color("33414a"))
		_box(house, Vector3(x, 1.95, 2.82), Vector3(0.07, 1.05, 0.08), WHITE)
	_box(house, Vector3(0, 1.35, 2.77), Vector3(1.0, 2.1, 0.08), WHITE)
	_box(house, Vector3(0, 1.3, 2.8), Vector3(0.8, 1.9, 0.08), Color("3d5a45"))
	_box(house, Vector3(2.2, 5.2, 0), Vector3(0.7, 1.6, 0.7), Color("8c5a46"))
	var gable := PrismMesh.new()
	gable.size = Vector3(5.5, 1.9, 7.9)
	var gable_walls := _mesh(house, gable, Vector3(0, 4.15, 0), FALU_RED)
	gable_walls.material_override = _planks()
	gable_walls.rotation.y = PI / 2.0
	for side: float in [-1.0, 1.0]:
		var roof := _box(house, Vector3(0, 4.22, side * 1.55), Vector3(8.8, 0.14, 3.75), ROOF)
		roof.rotation.x = side * atan2(1.9, 2.75)
		roof.material_override = _textured("roof", Color(0.85, 0.75, 0.7), Vector3.ONE * 0.45)


func add_timber(offset: float, lateral: float) -> void:
	var pile := _group(_on_ground(offset, lateral))
	pile.basis = Basis(Vector3.UP, -_route.heading_at(offset))
	for layer in 4:
		for i in 6 - layer:
			var log_mesh := CylinderMesh.new()
			log_mesh.top_radius = 0.24
			log_mesh.bottom_radius = 0.27
			log_mesh.height = 5.0
			log_mesh.radial_segments = 10
			var place := Vector3((i - (5 - layer) / 2.0) * 0.54, 0.25 + layer * 0.46, 0.13 * (i % 3))
			var log_model := _mesh(pile, log_mesh, place, WOOD)
			log_model.material_override = _textured("pine_bark", Color(0.95, 0.85, 0.8), Vector3.ONE * 0.8)
			log_model.rotation.x = PI / 2.0
	_collision(pile, Vector3(0, 0.9, 0), Vector3(3.2, 1.9, 5.0))


## Logs across the road where it ends.
func add_barrier(offset: float) -> void:
	var barrier := _group(_route.transform_at(offset))
	for y: float in [0.35, 0.95]:
		_box(barrier, Vector3(0, y, 0), Vector3(9.0, 0.35, 0.3), FALU_RED if y < 0.5 else SIGN_YELLOW)
	_collision(barrier, Vector3(0, 1.0, 0), Vector3(16.0, 2.6, 0.6))


## Ground to keep free of trees, as (x, z, radius).
static func clearing(route: StageRoute, place: Array, radius: float) -> Vector3:
	var middle: Vector3 = route.position_at(place[0]) + route.right_at(place[0]) * place[1]
	return Vector3(middle.x, middle.z, radius)


func _on_ground(offset: float, lateral: float) -> Transform3D:
	var place := _route.position_at(offset) + _route.right_at(offset) * lateral
	place.y = _terrain.surface_height(place.x, place.z, Vector2(offset, lateral))
	return Transform3D(Basis(), place)


func _group(at: Transform3D) -> Node3D:
	var group := Node3D.new()
	group.transform = at
	add_child(group)
	return group


func _box(
	parent: Node3D, at: Vector3, size: Vector3, color: Color, solid := false
) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	if solid:
		_collision(parent, at, size)
	return _mesh(parent, box, at, color)


func _mesh(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.85
		_materials[color] = material
	mesh.material = _materials[color]
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.visibility_range_end = 400.0
	parent.add_child(instance)
	return instance


## Upright boards painted in Falun red.
func _planks() -> StandardMaterial3D:
	var material := _textured("planks", Color("b0402e"), Vector3.ONE * 0.5)
	material.uv1_triplanar_sharpness = 8.0
	return material


func _textured(picture: String, tint: Color, scale_of_picture: Vector3) -> StandardMaterial3D:
	if not _materials.has(picture):
		var material := StandardMaterial3D.new()
		material.albedo_texture = load("res://assets/ground/%s_color.jpg" % picture)
		material.normal_enabled = true
		material.normal_texture = load("res://assets/ground/%s_normal.jpg" % picture)
		material.albedo_color = tint
		material.roughness = 0.9
		material.uv1_triplanar = true
		material.uv1_scale = scale_of_picture
		_materials[picture] = material
	return _materials[picture]


func _collision(parent: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	parent.add_child(body)
