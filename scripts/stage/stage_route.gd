class_name StageRoute
extends RefCounted
## The road's centreline, measured in metres from where the road begins.
##
## Positions along it are called offsets. Lateral distance is positive to the right.

## Distance between the stored points.
const STEP := 2.0
## locate() finds nothing further from the road than this.
const REACH := 44.0
## Corners tighten and open over roughly this distance instead of starting abruptly.
const EASING := 14
const HILL_SMOOTHING := 34.0

var length: float
var points := PackedVector3Array()
var headings := PackedFloat32Array()  # Radians, 0 is -Z and right turns add.
var _cells := {}  # Vector2i -> PackedInt32Array of point indices


## Each note is ["straight", metres] or ["left" / "right", degrees, radius].
func _init(notes: Array) -> void:
	var curvature := PackedFloat32Array()
	for note: Array in notes:
		var metres: float = note[1]
		var bend := 0.0
		if note[0] != "straight":
			metres = deg_to_rad(note[1]) * note[2]
			# Whole metres only, so spread the exact angle over them.
			bend = deg_to_rad(note[1]) / roundf(metres) * (1.0 if note[0] == "right" else -1.0)
		for i in roundi(metres):
			curvature.append(bend)
	curvature = _smooth(_smooth(curvature, EASING), EASING)

	var position := Vector3.ZERO
	var heading := 0.0
	for i in curvature.size():
		if i % int(STEP) == 0:
			points.append(position)
			headings.append(heading)
		heading += curvature[i] * 0.5
		position += direction(heading)
		heading += curvature[i] * 0.5
	length = (points.size() - 1) * STEP

	for i in points.size():
		var cell := _cell(points[i])
		if not _cells.has(cell):
			_cells[cell] = PackedInt32Array()
		_cells[cell].append(i)


## Gives the road its height: the landscape's, evened out, plus crests to fly over.
## Each crest is [offset, height, half its length].
func lay_on(landscape: Callable, crests: Array) -> void:
	var heights := PackedFloat32Array()
	for point in points:
		heights.append(landscape.call(point.x, point.z))
	var reach := int(HILL_SMOOTHING / STEP)
	heights = _smooth(_smooth(heights, reach), reach)
	for i in points.size():
		for crest: Array in crests:
			var from_top: float = absf(i * STEP - crest[0]) / crest[2]
			if from_top < 1.0:
				heights[i] += crest[1] * (0.5 + 0.5 * cos(PI * from_top))
		points[i].y = heights[i]


func position_at(offset: float) -> Vector3:
	var at := clampf(offset, 0.0, length) / STEP
	var i := mini(int(at), points.size() - 2)
	return points[i].lerp(points[i + 1], at - i)


func heading_at(offset: float) -> float:
	var at := clampf(offset, 0.0, length) / STEP
	var i := mini(int(at), points.size() - 2)
	return lerpf(headings[i], headings[i + 1], at - i)


## Horizontal direction to the right of the road.
func right_at(offset: float) -> Vector3:
	var heading := heading_at(offset)
	return Vector3(cos(heading), 0, sin(heading))


## On the road surface, facing along it (-Z forward) and following its slope.
func transform_at(offset: float, lateral := 0.0) -> Transform3D:
	var ahead := position_at(offset + STEP) - position_at(offset - STEP)
	var origin := position_at(offset) + right_at(offset) * lateral
	return Transform3D(Basis.looking_at(ahead), origin)


## Radius of the bend, negative to the left. INF where the road is straight.
func radius_at(offset: float) -> float:
	var turn := heading_at(offset + STEP) - heading_at(offset - STEP)
	return INF if absf(turn) < 0.001 else 2.0 * STEP / turn


## Closest place on the road as Vector2(offset, lateral), or Vector2.INF beyond REACH.
func locate(position: Vector3) -> Vector2:
	var centre := _cell(position)
	var best := -1
	var best_distance := REACH * REACH
	for x in range(centre.x - 1, centre.x + 2):
		for z in range(centre.y - 1, centre.y + 2):
			for i: int in _cells.get(Vector2i(x, z), PackedInt32Array()):
				var distance := _flat_distance_squared(position, i)
				if distance < best_distance:
					best_distance = distance
					best = i
	return Vector2.INF if best < 0 else _project(position, best)


## Like locate(), but only looks near a known offset, so that another part of the road
## that happens to pass close by is never mistaken for this one.
func locate_near(position: Vector3, offset: float, reach := 40.0) -> Vector2:
	var first := maxi(0, int((offset - reach) / STEP))
	var last := mini(points.size() - 1, int((offset + reach) / STEP) + 1)
	var best := first
	for i in range(first, last + 1):
		if _flat_distance_squared(position, i) < _flat_distance_squared(position, best):
			best = i
	return _project(position, best)


func _project(position: Vector3, i: int) -> Vector2:
	var from_point := position - points[i]
	var along := from_point.dot(direction(headings[i]))
	var offset := clampf(i * STEP + along, 0.0, length)
	var from_road := position - position_at(offset)
	from_road.y = 0.0
	var side := 1.0 if from_road.dot(right_at(offset)) >= 0.0 else -1.0
	return Vector2(offset, from_road.length() * side)


func _flat_distance_squared(position: Vector3, i: int) -> float:
	var x := position.x - points[i].x
	var z := position.z - points[i].z
	return x * x + z * z


static func direction(heading: float) -> Vector3:
	return Vector3(sin(heading), 0, -cos(heading))


static func _cell(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / REACH), floori(position.z / REACH))


## Moving average that keeps the sum, and with it the angle of every corner.
static func _smooth(values: PackedFloat32Array, reach: int) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	result.resize(values.size())
	var half := reach / 2
	var last := values.size() - 1
	var total := 0.0
	for i in range(-half, half + 1):
		total += values[clampi(i, 0, last)]
	for i in values.size():
		result[i] = total / (2 * half + 1)
		total += values[mini(i + half + 1, last)] - values[maxi(i - half, 0)]
	return result
