class_name StageForest
extends Node3D
## Plants the forest around a terrain. The same terrain always gets the same forest.

const SPACING := 4.4
## Trees start here and get denser further in, so the player can read the corners.
const NEAREST_TREE := 9.5
## Trees further from the road than this can not be hit.
const SOLID_WITHIN := 32.0
const TREES_VISIBLE_WITHIN := 420.0
const STONES_VISIBLE_WITHIN := 160.0
const PEBBLES_VISIBLE_WITHIN := 45.0
const TRUNK_RADIUS := 0.24
## Half the diagonal of a chunk: the engine measures distance to the middle of it.
const CHUNK_REACH := StageTerrain.CHUNK * 0.75

const TREE_KINDS := NatureMeshes.TREES
## Low plants grow in strips along the road this long, each with so many patches.
const STRIP := 40.0
const GRASS_PATCHES := 1500
const BLUEBERRY_PATCHES := 700
const PEBBLES := 150

var tree_count := 0

var _terrain: StageTerrain
var _clearings: Array[Vector3]  # x, z, radius
var _species := FastNoiseLite.new()
var _patches := FastNoiseLite.new()
var _meshes := {}  # Kind -> Mesh
var _distant := {}  # Kind of tree -> Mesh
var _trunk := CylinderShape3D.new()
## Share of the small plants to keep.
var _lushness := 1.0
var _planted: Array[Dictionary] = []


## Nothing grows inside the clearings, given as (x, z, radius).
func _init(terrain: StageTerrain, clearings: Array[Vector3]) -> void:
	_terrain = terrain
	_clearings = clearings
	_species.seed = 900
	_species.frequency = 1.0 / 60.0
	_patches.seed = 901
	_patches.frequency = 1.0 / 14.0
	_trunk.radius = TRUNK_RADIUS
	_trunk.height = 5.0


func _ready() -> void:
	_lushness = [0.35, 0.7, 1.0][GameSettings.graphics]
	for kind: String in TREE_KINDS:
		_meshes[kind] = NatureMeshes.tree(kind)
		_distant[kind] = NatureMeshes.distant_tree(kind)
	_meshes["boulder"] = NatureMeshes.boulder()
	_meshes["pebble"] = NatureMeshes.pebble()
	_meshes["blueberry"] = NatureMeshes.blueberry()
	_meshes["grass"] = NatureMeshes.grass()
	_meshes["tall_grass"] = NatureMeshes.tall_grass()

	# Choosing where things grow is slow, so all processor cores share the work.
	var strips := ceili(_terrain.route.length / STRIP)
	_planted.resize(_terrain.chunks.size() + strips)
	var work := WorkerThreadPool.add_group_task(_plan, _planted.size())
	WorkerThreadPool.wait_for_group_task_completion(work)
	for plan in _planted:
		_plant(plan)
	_planted.clear()


## Decides what grows in one chunk, or along one strip of road for the numbers after the
## last chunk. Runs on several threads, so it only reads shared things.
func _plan(index: int) -> void:
	var strip := index - _terrain.chunks.size()
	var random := RandomNumberGenerator.new()
	var middle: Vector3
	if strip < 0:
		var corner := _terrain.chunks[index]
		random.seed = hash(corner)
		middle = Vector3(corner.x, 0, corner.y) + Vector3(0.5, 0, 0.5) * StageTerrain.CHUNK
		middle.y = _terrain.height(middle.x, middle.z)
	else:
		random.seed = hash(strip)
		middle = _terrain.route.position_at((strip + 0.5) * STRIP)
	var groups := {}
	for kind: String in _meshes:
		groups[kind] = PackedFloat32Array()
	var plan := {
		"middle": middle,
		"groups": groups,
		"trunks": PackedVector3Array(),
		"stones": PackedVector3Array(),
		"stone_sizes": PackedFloat32Array(),
	}
	if strip < 0:
		_plan_trees(_terrain.chunks[index], random, plan)
	else:
		_plan_undergrowth(strip * STRIP, random, plan)
	_planted[index] = plan


func _plan_trees(corner: Vector2, random: RandomNumberGenerator, plan: Dictionary) -> void:
	var steps := int(StageTerrain.CHUNK / SPACING)
	for column in steps:
		for row in steps:
			var x := corner.x + (column + random.randf()) * SPACING
			var z := corner.y + (row + random.randf()) * SPACING
			var place := _terrain.route.locate(Vector3(x, 0, z))
			var from_road := absf(place.y)  # INF when far away.
			if from_road < NEAREST_TREE or _is_cleared(x, z):
				continue
			if random.randf() > lerpf(0.55, 0.92, smoothstep(NEAREST_TREE, 24.0, from_road)):
				continue
			var foot := Vector3(x, _terrain.height_at(x, z, place) - 0.1, z)
			if foot.y < _terrain.lake_centre.y + 0.4 and _terrain.water_depth(x, z) > -0.4:
				continue
			var is_solid := from_road < SOLID_WITHIN
			if random.randf() < 0.04:
				var size := random.randf_range(0.7, 2.4)
				_add(plan, "boulder", foot, size, random)
				if is_solid:
					plan["stones"].append(foot)
					plan["stone_sizes"].append(size * 0.5)
				continue
			var kind := _pick_tree(x, z, from_road, random)
			var size := random.randf_range(0.65, 1.15)
			# Young spruces along the edge and in the gaps.
			var is_sapling := kind.begins_with("spruce") and random.randf() < 0.3
			if is_sapling:
				size = random.randf_range(0.12, 0.35)
			_add(plan, kind, foot, size, random)
			if is_solid and not is_sapling:
				plan["trunks"].append(foot)


func _plan_undergrowth(from: float, random: RandomNumberGenerator, plan: Dictionary) -> void:
	for i in int(GRASS_PATCHES * _lushness):
		# Thick along the road and thinner in among the trees.
		var out := 3.45 + 14.0 * pow(random.randf(), 1.8)
		var size := random.randf_range(0.6, 1.15) * smoothstep(2.6, 4.6, out)
		var is_tall := out > 4.2 and random.randf() < 0.16
		_add_low(plan, "tall_grass" if is_tall else "grass", from, out, size, random)
	for i in int(BLUEBERRY_PATCHES * _lushness):
		var out := random.randf_range(8.0, 34.0)
		_add_low(plan, "blueberry", from, out, random.randf_range(0.6, 1.3), random)
	for i in int(PEBBLES * _lushness):
		var out := random.randf_range(2.4, 4.6) if random.randf() < 0.9 else random.randf_range(0.0, 2.4)
		_add_low(plan, "pebble", from, out, random.randf_range(0.03, 0.11), random)


## Puts something at a random place in the strip, this far out to the left or right.
func _add_low(
	plan: Dictionary, kind: String, from: float, out: float, size: float, random: RandomNumberGenerator
) -> void:
	var route := _terrain.route
	var offset := from + random.randf() * STRIP
	var lateral := out if random.randf() < 0.5 else -out
	if offset > route.length or (kind == "blueberry" and _patches.get_noise_2d(offset, lateral) < -0.12):
		return
	# On the inside of a bend, places further in than its centre belong to another offset.
	var radius := route.radius_at(offset)
	if out > 5.0 and lateral * radius > 0.0 and out > absf(radius) * 0.8:
		return
	var spot := route.position_at(offset) + route.right_at(offset) * lateral
	if _terrain.water_depth(spot.x, spot.z) > -0.3 or _is_cleared(spot.x, spot.z, 0.55):
		return
	spot.y = _terrain.surface_height(spot.x, spot.z, Vector2(offset, lateral)) - 0.03
	# Patches are long and narrow. Lying along the road they follow its ditches.
	var turn := -route.heading_at(offset) + (PI if random.randf() < 0.5 else 0.0)
	if kind == "pebble":
		turn = random.randf() * TAU
	_add(plan, kind, spot, size, random, turn)


func _pick_tree(x: float, z: float, from_road: float, random: RandomNumberGenerator) -> String:
	var by_water := _terrain.water_depth(x, z) > -2.5
	var birches := 0.28 if from_road < 16.0 else 0.08
	if random.randf() < (0.6 if by_water else birches):
		return "birch"
	var mostly_pine := _species.get_noise_2d(x, z) > 0.12
	if random.randf() < (0.8 if mostly_pine else 0.12):
		return "pine"
	return "spruce" if random.randf() < 0.55 else "spruce_slim"


## Appends one plant in the layout MultiMesh.buffer wants: the rows of its transform
## followed by its tint.
func _add(
	plan: Dictionary, kind: String, foot: Vector3, size: float, random: RandomNumberGenerator,
	turn := random.randf() * TAU
) -> void:
	var turned := Basis(Vector3.UP, turn)
	var stretched := Vector3(size, size * random.randf_range(0.9, 1.12), size)
	var basis := turned.scaled(stretched)
	var origin: Vector3 = foot - plan["middle"]
	var light := random.randf_range(0.75, 1.15)
	var warmth := random.randf_range(0.93, 1.1)
	plan["groups"][kind].append_array([
		basis.x.x, basis.y.x, basis.z.x, origin.x,
		basis.x.y, basis.y.y, basis.z.y, origin.y,
		basis.x.z, basis.y.z, basis.z.z, origin.z,
		light * warmth, light, light * 0.95, 1.0,
	])


func _plant(plan: Dictionary) -> void:
	var middle: Vector3 = plan["middle"]
	for kind: String in plan["groups"]:
		var buffer: PackedFloat32Array = plan["groups"][kind]
		if buffer.is_empty():
			continue
		var near := _add_instances(_meshes[kind], buffer, middle)
		if kind in TREE_KINDS:
			tree_count += near.multimesh.instance_count
			near.visibility_range_end = NatureMeshes.FADE_TO + CHUNK_REACH
			var far := _add_instances(_distant[kind], buffer, middle)
			far.visibility_range_begin = maxf(0.0, NatureMeshes.FADE_FROM - CHUNK_REACH)
			far.visibility_range_end = TREES_VISIBLE_WITHIN
		elif kind == "boulder":
			near.visibility_range_end = STONES_VISIBLE_WITHIN
		elif kind == "pebble":
			near.visibility_range_end = PEBBLES_VISIBLE_WITHIN + CHUNK_REACH
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			near.visibility_range_end = 65.0 + CHUNK_REACH
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_make_solid(plan)


func _add_instances(mesh: Mesh, buffer: PackedFloat32Array, middle: Vector3) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = mesh
	many.instance_count = buffer.size() / 16
	many.buffer = buffer
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = many
	instance.position = middle
	add_child(instance)
	return instance


func _make_solid(plan: Dictionary) -> void:
	var trunks: PackedVector3Array = plan["trunks"]
	var stones: PackedVector3Array = plan["stones"]
	if trunks.is_empty() and stones.is_empty():
		return
	var body := StaticBody3D.new()
	for foot in trunks:
		_add_shape(body, _trunk, foot + Vector3.UP * 2.0)
	for i in stones.size():
		var shape := SphereShape3D.new()
		shape.radius = plan["stone_sizes"][i]
		_add_shape(body, shape, stones[i])
	add_child(body)


func _add_shape(body: StaticBody3D, shape: Shape3D, at: Vector3) -> void:
	var owner_id := body.create_shape_owner(body)
	body.shape_owner_add_shape(owner_id, shape)
	body.shape_owner_set_transform(owner_id, Transform3D(Basis(), at))


## Low plants grow further into a clearing than trees do, up to a share of its radius.
func _is_cleared(x: float, z: float, share := 1.0) -> bool:
	for clearing in _clearings:
		if Vector2(x - clearing.x, z - clearing.y).length() < clearing.z * share:
			return true
	return false
