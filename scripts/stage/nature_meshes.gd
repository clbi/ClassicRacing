class_name NatureMeshes
extends RefCounted
## Builds trees, plants and stones from textured cards and tubes. Sizes are in metres.
##
## Every tree has a detailed mesh for close up and a flat picture of the same mesh for far
## away. The pictures are made by tools/nature/bake_trees.gd: run it after changing a tree.

const TREES := ["spruce", "spruce_slim", "pine", "birch"]
## Detailed trees turn into pictures between these distances from the camera.
const FADE_FROM := 60.0
const FADE_TO := 78.0
const PICTURE_SIZE := Vector2(9.0, 20.0)
## How far below the ground the picture starts.
const PICTURE_BELOW := 0.5

var _mesh := ArrayMesh.new()
var _tool := SurfaceTool.new()
var _random := RandomNumberGenerator.new()


static func tree(kind: String) -> ArrayMesh:
	var build := NatureMeshes.new(hash(kind))
	match kind:
		"spruce":
			build._spruce(17.5, 3.1)
		"spruce_slim":
			build._spruce(15.0, 2.1)
		"pine":
			build._pine()
		"birch":
			build._birch()
	return build._mesh


## Two crossed pictures of the tree.
static func distant_tree(kind: String) -> ArrayMesh:
	var build := NatureMeshes.new(1)
	build._tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in 2:
		var across := Vector3.RIGHT if side == 0 else Vector3.BACK
		var facing := Vector3.BACK if side == 0 else Vector3.RIGHT
		for corner: Vector2 in [
			Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)
		]:
			var out := across * (corner.x - 0.5)
			# Rounded normals make the flat picture catch the light like a full tree.
			build._tool.set_normal((out * 1.6 + facing * 0.25 + Vector3.UP * 0.55).normalized())
			build._tool.set_uv(Vector2((corner.x + side) / 2.0, 1.0 - corner.y))
			build._tool.set_uv2(Vector2.ZERO)
			build._tool.set_color(Color.WHITE)
			build._tool.add_vertex(
				out * PICTURE_SIZE.x + Vector3.UP * (corner.y * PICTURE_SIZE.y - PICTURE_BELOW)
			)
	build._commit(_foliage("far_" + kind, FADE_FROM, FADE_TO, true, 0.0))
	return build._mesh


static func blueberry() -> ArrayMesh:
	return _patch("blueberry", 0.55, 0.42, 5, Vector2(0.9, 1.3), 50.0, 0.04)


static func grass() -> ArrayMesh:
	return _patch("grass", 0.95, 0.42, 5, Vector2(0.35, 1.8), 55.0, 0.12)


static func tall_grass() -> ArrayMesh:
	return _patch("grass_tall", 0.75, 0.95, 3, Vector2(0.35, 1.5), 65.0, 0.2)


## A rock about one metre across.
static func boulder() -> ArrayMesh:
	return NatureMeshes.new(4)._rock(20, 12)


## The same shape with fewer triangles, for loose stones along the road.
static func pebble() -> ArrayMesh:
	return NatureMeshes.new(9)._rock(6, 4)


func _init(seed_value: int) -> void:
	_random.seed = seed_value


func _spruce(height: float, reach: float) -> void:
	_begin()
	_tube(Vector3.DOWN * 0.4, Vector3.UP * height, 0.21, 0.02, 8, 7.0)
	_commit(_bark("bark", Color(0.75, 0.68, 0.62)))
	_begin()
	var y := 0.9
	var turn := 0.0
	while y < height - 0.6:
		var up := y / height
		var length := reach * pow(1.0 - up, 0.75) + 0.35
		var boughs := 6 if up < 0.75 else 4
		for i in boughs:
			turn += TAU / boughs + _random.randf_range(-0.25, 0.25)
			# Old branches hang, young ones near the top reach upwards.
			var rise := lerpf(-0.42, 0.55, up) + _random.randf_range(-0.12, 0.12)
			var long := length * _random.randf_range(0.8, 1.12)
			_card(Vector3.UP * (y + _random.randf_range(-0.2, 0.2)), turn, rise, long, long * 0.95, 0.18, up, 0.55 if i % 2 else 0.9)
		turn += 0.6
		y += lerpf(0.5, 0.34, up)
	for i in 3:
		_card(Vector3.UP * (height - 1.1), i * TAU / 3.0, 1.35, 1.3, 0.55, 0.0, 1.0)
	_commit(_foliage("spruce_branch", FADE_FROM, FADE_TO, false, 0.05))


func _pine() -> void:
	_begin()
	var top := Vector3(0.35, 15.6, 0.2)
	_tube(Vector3.DOWN * 0.4, Vector3(0.1, 7.0, 0), 0.23, 0.17, 9, 4.0, Color(0.62, 0.55, 0.52), Color(1.0, 0.72, 0.52))
	_tube(Vector3(0.1, 7.0, 0), top, 0.17, 0.05, 7, 4.0, Color(1.0, 0.72, 0.52), Color(1.25, 0.8, 0.5))
	var clumps: Array[Vector3] = []
	for i in 17:
		var up := i / 16.0
		var from := Vector3(0.1, 7.0, 0).lerp(top, lerpf(0.22, 0.98, up))
		var angle := i * 2.4 + _random.randf_range(-0.3, 0.3)
		var out := lerpf(2.7, 0.5, up) * _random.randf_range(0.7, 1.1)
		var tip := from + Vector3(cos(angle) * out, out * 0.35 + 0.2, sin(angle) * out)
		_tube(from, tip, 0.055, 0.02, 4, 4.0, Color(1.1, 0.75, 0.5), Color(0.8, 0.6, 0.5))
		clumps.append(tip)
	_commit(_bark("pine_bark", Color.WHITE))
	_begin()
	for tip in clumps:
		var outwards := atan2(tip.z, tip.x)
		for i in 12:
			var turn := outwards + (i - 5.5) * 0.45 + _random.randf_range(-0.2, 0.2)
			var from := tip - Vector3(cos(outwards), 0.15, sin(outwards)) * 0.5
			_card(from, turn, _random.randf_range(-0.15, 0.95), _random.randf_range(1.1, 1.8), 1.5, 0.1, 0.75, 0.3, _random.randf_range(-1.4, 1.4))
	_commit(_foliage("pine_branch", FADE_FROM, FADE_TO, false, 0.06))


func _birch() -> void:
	_begin()
	var bend := Vector3(0.25, 6.0, 0.1)
	var top := Vector3(-0.1, 12.6, 0.3)
	_tube(Vector3.DOWN * 0.4, bend, 0.15, 0.1, 8, 1.6)
	_tube(bend, top, 0.1, 0.02, 6, 1.6)
	var limbs: Array[Array] = []
	for i in 20:
		var up := i / 19.0
		var from := bend.lerp(top, up * 1.15 - 0.2) if up > 0.18 else Vector3.UP * lerpf(3.4, 5.2, up / 0.18)
		var angle := i * 2.4 + _random.randf_range(-0.3, 0.3)
		var out := (0.5 + 1.7 * sin(PI * clampf(up * 0.85 + 0.15, 0.0, 1.0))) * _random.randf_range(0.8, 1.15)
		var tip := from + Vector3(cos(angle) * out, out * 0.75, sin(angle) * out)
		_tube(from, tip, 0.03, 0.01, 4, 1.6, Color(0.6, 0.5, 0.45), Color(0.35, 0.28, 0.25))
		limbs.append([from, tip, angle])
	_commit(_bark("birch_bark", Color.WHITE))
	_begin()
	for limb: Array in limbs:
		for i in 9:
			var from: Vector3 = limb[0].lerp(limb[1], 0.3 + 0.7 * i / 8.0)
			var turn: float = limb[2] + _random.randf_range(-1.5, 1.5)
			# Birch twigs hang.
			_card(from, turn, _random.randf_range(-0.9, 0.35), _random.randf_range(1.0, 1.7), 1.25, 0.25, 0.8, 0.3, _random.randf_range(-1.4, 1.4))
	_commit(_foliage("birch_branch", FADE_FROM, FADE_TO, false, 0.12))


## A branch growing from a point: bent downwards, and folded along the middle so that it
## shows some width from every direction.
func _card(
	from: Vector3, turn: float, rise: float, length: float, width: float, droop: float, light: float,
	fold := 0.45, roll := 0.0
) -> void:
	var out := Vector3(cos(turn), 0, sin(turn))
	var along := (out + Vector3.UP * rise).normalized()
	var side := out.cross(Vector3.UP).normalized().rotated(along, roll)
	var rows: Array[Vector3] = [
		from, from + along * length * 0.5, from + along * length + Vector3.DOWN * droop * length
	]
	for row in 2:
		for half: float in [-1.0, 1.0]:
			var corners := [[row, 0.0], [row + 1, 0.0], [row + 1, half], [row, 0.0], [row + 1, half], [row, half]]
			for corner: Array in corners:
				var down: float = corner[0] / 2.0
				var at: Vector3 = rows[corner[0]] + side * corner[1] * width * 0.5
				at.y -= absf(corner[1]) * width * 0.5 * fold
				var normal := (Vector3(at.x, 0, at.z) * 0.35 + out * 0.4 + Vector3.UP * 0.7).normalized()
				# Little light reaches in to the trunk.
				var shade := lerpf(0.42, 1.0, down) * lerpf(0.8, 1.05, light)
				_tool.set_normal(normal)
				_tool.set_uv(Vector2(0.5 + corner[1] * 0.5, 1.0 - down))
				_tool.set_uv2(Vector2(down, 0))
				_tool.set_color(Color(shade, shade, shade))
				_tool.add_vertex(at)


func _tube(
	from: Vector3, to: Vector3, radius: float, end_radius: float, sides: int, texture_height: float,
	low := Color.WHITE, high := Color.WHITE
) -> void:
	var axis := (to - from).normalized()
	var x := axis.cross(Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(axis)
	var length := from.distance_to(to)
	for i in sides:
		for corner: Vector2 in [
			Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)
		]:
			var angle := TAU * (i + corner.x) / sides
			var out := x * cos(angle) + z * sin(angle)
			_tool.set_normal(out)
			_tool.set_tangent(Plane(z * cos(angle) - x * sin(angle), 1.0))
			_tool.set_uv(Vector2((i + corner.x) / sides, -corner.y * length / texture_height))
			_tool.set_color(low.lerp(high, corner.y))
			_tool.add_vertex(from.lerp(to, corner.y) + out * lerpf(radius, end_radius, corner.y))


func _rock(sides: int, rings: int) -> ArrayMesh:
	var bumps := FastNoiseLite.new()
	bumps.seed = _random.randi()
	bumps.frequency = 0.9
	bumps.fractal_octaves = 3
	_begin()
	_tool.set_smooth_group(0)
	var place := func(ring: int, i: int) -> Vector3:
		var polar := PI * ring / rings
		var angle := TAU * (i % sides) / sides
		var out := Vector3(sin(polar) * cos(angle), -cos(polar), sin(polar) * sin(angle))
		var size := 0.55 * (1.0 + 0.55 * bumps.get_noise_3dv(out * 1.4))
		# Flattened and sunk into the ground.
		return out * Vector3(size * 1.1, size * 0.75, size) + Vector3.UP * 0.12
	for ring in rings:
		for i in sides:
			var corners: Array[Vector3] = [
				place.call(ring, i), place.call(ring + 1, i), place.call(ring, i + 1), place.call(ring + 1, i + 1)
			]
			for corner: int in [0, 1, 2, 2, 1, 3]:
				_tool.set_color(Color.WHITE)
				_tool.add_vertex(corners[corner])
	_tool.index()
	_tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.albedo_texture = load("res://assets/ground/rock_color.jpg")
	material.normal_enabled = true
	material.normal_texture = load("res://assets/ground/rock_normal.jpg")
	material.roughness = 0.95
	material.vertex_color_use_as_albedo = true
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.6
	_commit(material)
	return _mesh


## A few plants, each of three crossed cards, spread over an area lying along Z.
static func _patch(
	picture: String, width: float, height: float, plants: int, area: Vector2, visible_to: float, sway: float
) -> ArrayMesh:
	var build := NatureMeshes.new(hash(picture))
	var random := build._random
	build._begin()
	for plant in plants:
		var along := (plant + random.randf_range(0.2, 0.8)) / plants - 0.5
		var foot := Vector3(random.randf_range(-0.5, 0.5) * area.x, 0, along * area.y)
		var size := random.randf_range(0.7, 1.15)
		var turn := random.randf() * PI
		for i in 3:
			var angle := turn + PI * i / 3.0
			var across := Vector3(cos(angle), 0, sin(angle)) * width * size
			for corner: Vector2 in [
				Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)
			]:
				var light := lerpf(0.4, 1.0, corner.y)
				build._tool.set_normal((Vector3.UP + across * (corner.x - 0.5)).normalized())
				build._tool.set_uv(Vector2(corner.x, 1.0 - corner.y))
				build._tool.set_uv2(Vector2(corner.y, 0))
				build._tool.set_color(Color(light, light, light))
				build._tool.add_vertex(
					foot + across * (corner.x - 0.5) + Vector3.UP * corner.y * height * size
				)
	build._commit(_foliage(picture, visible_to * 0.7, visible_to, false, sway))
	return build._mesh


static func _foliage(
	picture: String, fade_from: float, fade_to: float, fade_in: bool, sway: float
) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/foliage.gdshader")
	material.set_shader_parameter("picture", load("res://assets/nature/%s.png" % picture))
	material.set_shader_parameter("fade_from", fade_from)
	material.set_shader_parameter("fade_to", fade_to)
	material.set_shader_parameter("fade_in", fade_in)
	material.set_shader_parameter("sway", sway)
	return material


static func _bark(kind: String, tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	if kind == "birch_bark":
		material.albedo_texture = load("res://assets/nature/birch_bark.jpg")
	else:
		material.albedo_texture = load("res://assets/ground/%s_color.jpg" % kind)
		material.normal_enabled = true
		material.normal_texture = load("res://assets/ground/%s_normal.jpg" % kind)
	material.albedo_color = tint
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.95
	return material


func _begin() -> void:
	_tool = SurfaceTool.new()
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _commit(material: Material) -> void:
	_tool.set_material(material)
	_tool.commit(_mesh)
