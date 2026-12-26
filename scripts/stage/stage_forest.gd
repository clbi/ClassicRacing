class_name StageForest
extends Node3D
## Plants the forest around a terrain. The same terrain always gets the same forest.

const SPACING := 4.8
## Trees start here and get denser further in, so the player can read the corners.
const NEAREST_TREE := 9.5
## Trees further from the road than this can not be hit.
const SOLID_WITHIN := 32.0
const DETAILED_WITHIN := 75.0
const VISIBLE_WITHIN := 420.0
const GRASS_WITHIN := 65.0

enum { SPRUCE, PINE, BIRCH, BOULDER, GRASS }

const TRUNK_RADIUS := 0.24

var tree_count := 0

var _terrain: StageTerrain
var _clearings: Array[Vector3]  # x, z, radius
var _species := FastNoiseLite.new()
var _detailed := {}
var _simple := {}
var _trunk := CylinderShape3D.new()
var _stone := SphereShape3D.new()


## Nothing grows inside the clearings, given as (x, z, radius).
func _init(terrain: StageTerrain, clearings: Array[Vector3]) -> void:
	_terrain = terrain
	_clearings = clearings
	_species.seed = 900
	_species.frequency = 1.0 / 60.0
	_trunk.radius = TRUNK_RADIUS
	_trunk.height = 5.0
	_stone.radius = 0.5


func _ready() -> void:
	for detailed: bool in [true, false]:
		var meshes := _detailed if detailed else _simple
		meshes[SPRUCE] = NatureMeshes.spruce(detailed)
		meshes[PINE] = NatureMeshes.pine(detailed)
		meshes[BIRCH] = NatureMeshes.birch(detailed)
	_detailed[BOULDER] = NatureMeshes.boulder()
	_detailed[GRASS] = NatureMeshes.grass_tuft()
	for corner in _terrain.chunks:
		_plant(corner)


func _plant(corner: Vector2) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = hash(corner)
	var placed := {SPRUCE: [], PINE: [], BIRCH: [], BOULDER: [], GRASS: []}
	var body := StaticBody3D.new()

	var steps := int(StageTerrain.CHUNK / SPACING)
	for column in steps:
		for row in steps:
			var x := corner.x + (column + random.randf()) * SPACING
			var z := corner.y + (row + random.randf()) * SPACING
			var place := _terrain.route.locate(Vector3(x, 0, z))
			var from_road := absf(place.y)  # INF when far away.
			if from_road < NEAREST_TREE or _is_cleared(x, z):
				continue
			if random.randf() > lerpf(0.5, 0.92, smoothstep(NEAREST_TREE, 24.0, from_road)):
				continue
			var kind := _pick_kind(x, z, from_road, random)
			var size := random.randf_range(0.7, 1.25)
			if kind == BOULDER:
				size = random.randf_range(0.7, 2.2)
			var foot := Vector3(x, _terrain.height_at(x, z, place) - 0.1, z)
			if foot.y < _terrain.lake_centre.y + 0.4 and _terrain.water_depth(x, z) > -0.4:
				continue
			placed[kind].append(_stand(foot, size, random))
			if kind != BOULDER:
				tree_count += 1
			if from_road < SOLID_WITHIN:
				_make_solid(body, foot, size, kind)

	_grow_grass(corner, random, placed[GRASS])

	for kind: int in placed:
		_add_group(kind, placed[kind], random)
	if body.get_shape_owners().is_empty():
		body.free()
	else:
		add_child(body)


func _grow_grass(corner: Vector2, random: RandomNumberGenerator, tufts: Array) -> void:
	var middle := corner + Vector2.ONE * StageTerrain.CHUNK * 0.5
	if _terrain.route.locate(Vector3(middle.x, 0, middle.y)) == Vector2.INF:
		return
	for i in 700:
		var x := corner.x + random.randf() * StageTerrain.CHUNK
		var z := corner.y + random.randf() * StageTerrain.CHUNK
		var place := _terrain.route.locate(Vector3(x, 0, z))
		var from_road := absf(place.y)
		if from_road < 3.5 or from_road > 15.0 or _terrain.water_depth(x, z) > -0.3:
			continue
		var y := _terrain.surface_height(x, z, place)
		tufts.append(_stand(Vector3(x, y - 0.03, z), random.randf_range(0.7, 1.5), random))


func _pick_kind(x: float, z: float, from_road: float, random: RandomNumberGenerator) -> int:
	if random.randf() < 0.035:
		return BOULDER
	var by_water := _terrain.water_depth(x, z) > -2.5
	var birches := 0.3 if from_road < 16.0 else 0.08
	if random.randf() < (0.6 if by_water else birches):
		return BIRCH
	var mostly_pine := _species.get_noise_2d(x, z) > 0.12
	return PINE if random.randf() < (0.8 if mostly_pine else 0.12) else SPRUCE


func _stand(foot: Vector3, size: float, random: RandomNumberGenerator) -> Transform3D:
	var turned := Basis(Vector3.UP, random.randf() * TAU)
	var stretched := Vector3(size, size * random.randf_range(0.9, 1.12), size)
	return Transform3D(turned.scaled(stretched), foot)


func _make_solid(body: StaticBody3D, foot: Vector3, size: float, kind: int) -> void:
	var owner_id := body.create_shape_owner(body)
	if kind == BOULDER:
		body.shape_owner_add_shape(owner_id, _stone_shape(size))
		body.shape_owner_set_transform(owner_id, Transform3D(Basis(), foot))
	else:
		body.shape_owner_add_shape(owner_id, _trunk)
		body.shape_owner_set_transform(owner_id, Transform3D(Basis(), foot + Vector3.UP * 2.0))


func _stone_shape(size: float) -> SphereShape3D:
	var shape: SphereShape3D = _stone.duplicate()
	shape.radius = 0.5 * size
	return shape


func _add_group(kind: int, transforms: Array, random: RandomNumberGenerator) -> void:
	if transforms.is_empty():
		return
	var tints: Array[Color] = []
	for i in transforms.size():
		var light := random.randf_range(0.78, 1.15)
		tints.append(Color(light * random.randf_range(0.94, 1.08), light, light * 0.95))
	var near := _add_instances(_detailed[kind], transforms, tints)
	near.visibility_range_end = GRASS_WITHIN if kind == GRASS else DETAILED_WITHIN
	if kind == GRASS:
		near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == BOULDER:
		near.visibility_range_end = VISIBLE_WITHIN * 0.5
	if not _simple.has(kind):
		return
	var far := _add_instances(_simple[kind], transforms, tints)
	far.visibility_range_begin = DETAILED_WITHIN
	far.visibility_range_end = VISIBLE_WITHIN
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The instance sits in the middle of its trees, because that is where the engine
## measures the viewing distance from.
func _add_instances(mesh: Mesh, transforms: Array, tints: Array[Color]) -> MultiMeshInstance3D:
	var middle := Vector3.ZERO
	for item: Transform3D in transforms:
		middle += item.origin / transforms.size()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = transforms.size()
	for i in transforms.size():
		many.set_instance_transform(i, transforms[i].translated(-middle))
		many.set_instance_color(i, tints[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = many
	instance.position = middle
	add_child(instance)
	return instance


func _is_cleared(x: float, z: float) -> bool:
	for clearing in _clearings:
		if Vector2(x - clearing.x, z - clearing.y).length() < clearing.z:
			return true
	return false
