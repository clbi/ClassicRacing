class_name StageTerrain
extends Node3D
## The gravel road with its verges and ditches, and the ground on both sides of it.
##
## The road is a fine-grained ribbon. The ground is a coarser grid that dips below the
## ribbon, so the two overlap out in the ditch where the seam does not show.

## Half the width of the drivable gravel.
const ROAD_HALF_WIDTH := 3.0
## Grass and ditch reach this far from the middle of the road.
const VERGE_EDGE := 7.6
## Cross-section of one half of the road: [lateral, height].
const PROFILE: Array[Vector2] = [
	Vector2(0.0, 0.08), Vector2(1.6, 0.05), Vector2(3.0, 0.0), Vector2(3.9, -0.08),
	Vector2(5.2, -0.6), Vector2(5.9, -0.6), Vector2(7.6, -0.05), Vector2(10.0, 0.05),
	Vector2(11.6, -1.5),
]
const ROAD_CHUNK := 50  # Route points per mesh.
const CELL := 4.0
const CHUNK_CELLS := 12
const CHUNK := CELL * CHUNK_CELLS
## The ground is built out to about this far from the road.
const WIDTH := 105.0
## And this far past the edge of the lake, so that it has a far shore.
const BEYOND_LAKE := 70.0
const GROUND_BELOW_ROAD := 1.5
const LAKE_DEPTH := 4.0
const GROUND_NOISE := preload("res://scenes/stages/ground_noise.tres")

var route: StageRoute
## Corners (x, z) of the squares of ground that exist, CHUNK metres wide.
var chunks: Array[Vector2] = []
var lake_centre := Vector3.INF  # At the height of the water.
var lake_radius := 0.0

var _hilliness: float
var _hills := FastNoiseLite.new()
var _bumps := FastNoiseLite.new()
var _ground_material: ShaderMaterial


func _init(layout: StageLayout) -> void:
	_hilliness = layout.hilliness
	_hills.seed = layout.landscape_seed
	_hills.frequency = 1.0 / 520.0
	_hills.fractal_octaves = 2
	_bumps.seed = layout.landscape_seed + 500
	_bumps.frequency = 1.0 / 70.0
	_bumps.fractal_octaves = 2

	route = StageRoute.new(layout.notes)
	var lake := layout.lake
	var beside := route.position_at(lake[0]) + route.right_at(lake[0]) * lake[1]
	var shore := _hills_at(beside.x, beside.z)
	lake_centre = Vector3(beside.x, shore - 1.6, beside.z)
	lake_radius = lake[2]
	route.lay_on(_landscape, layout.crests)
	# The road must never end up under water.
	lake_centre.y = minf(lake_centre.y, _lowest_road_near_lake() - 1.6)


func _ready() -> void:
	_build_road()
	_find_chunks()
	for corner in chunks:
		_build_ground(corner)
	_build_lake()


## Height of the ground next to the road. On the road itself, use the route's height.
func height(x: float, z: float) -> float:
	return height_at(x, z, route.locate(Vector3(x, 0, z)))


## Same as height(), for a place already located on the route.
func height_at(x: float, z: float, place: Vector2) -> float:
	var position := Vector3(x, 0, z)
	var natural := _landscape(x, z)
	if place == Vector2.INF:
		return natural
	var distance := absf(place.y)
	var road := route.position_at(place.x).y
	var level := lerpf(road, natural, smoothstep(10.0, 40.0, distance))
	if _is_past_an_end(position, place.x):
		return level - 0.03
	return level - GROUND_BELOW_ROAD * (1.0 - smoothstep(6.5, 10.0, distance))


## Height of what the player sees, road included, for a place already located.
func surface_height(x: float, z: float, place: Vector2) -> float:
	var ground := height_at(x, z, place)
	var lateral := absf(place.y)
	if lateral >= PROFILE[-1].x or _is_past_an_end(Vector3(x, 0, z), place.x):
		return ground
	var i := 1
	while PROFILE[i].x < lateral:
		i += 1
	var share := inverse_lerp(PROFILE[i - 1].x, PROFILE[i].x, lateral)
	var ribbon := lerpf(PROFILE[i - 1].y, PROFILE[i].y, share)
	return maxf(ground, route.position_at(place.x).y + ribbon)


## Water surface minus ground, positive where it is wet.
func water_depth(x: float, z: float) -> float:
	if Vector2(x - lake_centre.x, z - lake_centre.z).length() > lake_radius * 1.5:
		return -INF
	return lake_centre.y - height(x, z)


func _is_past_an_end(position: Vector3, offset: float) -> bool:
	var past_end := 0.0
	if offset <= 0.0:
		past_end = (position - route.points[0]).dot(StageRoute.direction(route.headings[0]) * -1.0)
	elif offset >= route.length:
		past_end = (position - route.points[-1]).dot(StageRoute.direction(route.headings[-1]))
	return past_end > 0.1


func _hills_at(x: float, z: float) -> float:
	return _hills.get_noise_2d(x, z) * _hilliness


func _landscape(x: float, z: float) -> float:
	var land := _hills_at(x, z) + _bumps.get_noise_2d(x, z) * 3.0
	var from_lake := Vector2(x - lake_centre.x, z - lake_centre.z).length() / lake_radius
	if from_lake < 1.5:
		var bed := lake_centre.y - LAKE_DEPTH * (1.0 - from_lake * from_lake)
		land = lerpf(bed, land, smoothstep(0.85, 1.5, from_lake))
	return land


func _lowest_road_near_lake() -> float:
	var lowest := INF
	for point in route.points:
		if Vector2(point.x - lake_centre.x, point.z - lake_centre.z).length() < lake_radius * 2.0:
			lowest = minf(lowest, point.y)
	return lowest


func _build_road() -> void:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/gravel_road.gdshader")
	_add_textures(material, {"packed": "road_packed", "loose": "road_loose", "verge": "moss"})
	var profile: Array[Vector2] = []
	for i in range(PROFILE.size() - 1, 0, -1):
		profile.append(Vector2(-PROFILE[i].x, PROFILE[i].y))
	profile.append_array(PROFILE)

	for first in range(0, route.points.size() - 1, ROAD_CHUNK):
		# One row more than needed: a wheel could otherwise fall through the hairline
		# crack where two pieces only just meet.
		var last := mini(first + ROAD_CHUNK + 1, route.points.size() - 1)
		var grid := SurfaceGrid.new(profile.size(), last - first + 1)
		for i in range(first, last + 1):
			var middle := route.points[i]
			var right := route.right_at(i * StageRoute.STEP)
			var before := route.points[maxi(i - 1, 0)]
			var after := route.points[mini(i + 1, route.points.size() - 1)]
			var along := (after - before).normalized()
			for j in profile.size():
				var side := profile[j]
				var a := profile[maxi(j - 1, 0)]
				var b := profile[mini(j + 1, profile.size() - 1)]
				var across := right * (b.x - a.x) + Vector3.UP * (b.y - a.y)
				grid.add(
					middle + right * side.x + Vector3.UP * side.y,
					across.cross(along).normalized(),
					Vector2(side.x, i * StageRoute.STEP)
				)
		_add_surface(grid, material)


func _find_chunks() -> void:
	var found := {}
	for i in range(0, route.points.size(), 8):
		_find_chunks_around(route.points[i], WIDTH, found)
	_find_chunks_around(lake_centre, lake_radius * 1.5 + BEYOND_LAKE, found)
	for chunk: Vector2i in found:
		chunks.append(Vector2(chunk) * CHUNK)


func _find_chunks_around(point: Vector3, width: float, found: Dictionary) -> void:
	var reach := ceili(width / CHUNK)
	var middle := Vector2i(floori(point.x / CHUNK), floori(point.z / CHUNK))
	for x in range(-reach, reach + 1):
		for z in range(-reach, reach + 1):
			var chunk := middle + Vector2i(x, z)
			var centre := (Vector2(chunk) + Vector2(0.5, 0.5)) * CHUNK
			if centre.distance_to(Vector2(point.x, point.z)) < width + CHUNK * 0.5:
				found[chunk] = true


func _build_ground(corner: Vector2) -> void:
	if _ground_material == null:
		_ground_material = ShaderMaterial.new()
		_ground_material.shader = load("res://shaders/forest_floor.gdshader")
		_ground_material.set_shader_parameter("water_level", lake_centre.y)
		_ground_material.set_shader_parameter(
			"lake", Vector3(lake_centre.x, lake_centre.z, lake_radius * 1.5)
		)
		_add_textures(
			_ground_material, {"moss": "moss", "needles": "needles", "undergrowth": "undergrowth"}
		)
	# One extra cell all around gives normals that match the neighbouring chunk.
	var side := CHUNK_CELLS + 3
	var heights := PackedFloat32Array()
	for row in side:
		for column in side:
			heights.append(height(corner.x + (column - 1) * CELL, corner.y + (row - 1) * CELL))
	var grid := SurfaceGrid.new(CHUNK_CELLS + 1, CHUNK_CELLS + 1)
	# Rows run towards -Z like the road's do, which keeps the triangles facing up.
	for row in range(CHUNK_CELLS + 1, 0, -1):
		for column in range(1, CHUNK_CELLS + 2):
			var i := row * side + column
			var normal := Vector3(
				heights[i - 1] - heights[i + 1], 2.0 * CELL, heights[i - side] - heights[i + side]
			)
			var x := corner.x + (column - 1) * CELL
			var z := corner.y + (row - 1) * CELL
			grid.add(Vector3(x, heights[i], z), normal.normalized(), Vector2(x, z))
	_add_surface(grid, _ground_material)


func _build_lake() -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = lake_radius * 1.45
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	var water := ShaderMaterial.new()
	water.shader = load("res://shaders/lake.gdshader")
	water.set_shader_parameter("noise", GROUND_NOISE)
	disc.material = water
	var instance := MeshInstance3D.new()
	instance.mesh = disc
	instance.position = lake_centre
	add_child(instance)


func _add_surface(grid: SurfaceGrid, material: Material) -> void:
	var mesh := grid.to_mesh()
	mesh.surface_set_material(0, material)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	add_child(instance)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = mesh.create_trimesh_shape()
	body.add_child(shape)
	add_child(body)


## Pictures are shader parameter -> name in assets/ground.
static func _add_textures(material: ShaderMaterial, pictures: Dictionary) -> void:
	material.set_shader_parameter("noise", GROUND_NOISE)
	for parameter: String in pictures:
		for part: String in ["color", "normal"]:
			var picture := load("res://assets/ground/%s_%s.jpg" % [pictures[parameter], part])
			material.set_shader_parameter("%s_%s" % [parameter, part], picture)


## Collects a grid of points, row by row, into a mesh.
class SurfaceGrid:
	var _columns: int
	var _rows: int
	var _vertices := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _uvs := PackedVector2Array()

	func _init(columns: int, rows: int) -> void:
		_columns = columns
		_rows = rows

	func add(vertex: Vector3, normal: Vector3, uv: Vector2) -> void:
		_vertices.append(vertex)
		_normals.append(normal)
		_uvs.append(uv)

	func to_mesh() -> ArrayMesh:
		var indices := PackedInt32Array()
		for row in _rows - 1:
			for column in _columns - 1:
				var a := row * _columns + column
				var b := a + _columns
				indices.append_array([a, b, a + 1, a + 1, b, b + 1])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _vertices
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_TEX_UV] = _uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh
