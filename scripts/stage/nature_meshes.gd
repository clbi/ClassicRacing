class_name NatureMeshes
extends RefCounted
## Builds the trees, stones and grass from simple shapes, coloured per vertex.

const BARK := Color("4a3a2c")
const PINE_BARK := Color("9a5b36")
const BIRCH_BARK := Color("dcd8cc")
const BIRCH_MARKS := Color("35322e")
const SPRUCE_DARK := Color("1c3320")
const SPRUCE_LIGHT := Color("3b5f35")
const PINE_GREEN := Color("3f6238")
const BIRCH_GREEN := Color("7d9a3c")

var _tool := SurfaceTool.new()
var _random := RandomNumberGenerator.new()


## All trees stand at the origin and are about as tall as real ones, in metres.
static func spruce(detailed: bool) -> ArrayMesh:
	var build := NatureMeshes.new(1)
	var tiers := 8 if detailed else 3
	var sides := 9 if detailed else 5
	if detailed:
		build._tube([Vector2(0.2, -0.4), Vector2(0.16, 2.0)], 6, BARK)
	for tier in tiers:
		var t := float(tier) / tiers
		var bottom := lerpf(1.0, 13.5, t)
		var radius := lerpf(2.5, 0.75, pow(t, 0.9)) * (1.0 if detailed else 0.9)
		var tall := lerpf(3.4, 2.6, t) * (1.0 if detailed else 2.0)
		build._skirt(bottom, radius, minf(bottom + tall, 16.0), sides, t)
	return build._finish()


static func pine(detailed: bool) -> ArrayMesh:
	var build := NatureMeshes.new(2)
	var sides := 7 if detailed else 4
	build._tube(
		[Vector2(0.24, -0.4), Vector2(0.19, 5.0), Vector2(0.1, 13.5)], sides, BARK, PINE_BARK
	)
	var clumps := 7 if detailed else 3
	for i in clumps:
		var t := (i + 0.5) / clumps
		var angle := i * 2.4
		var out := 1.3 * (1.0 - t) + 0.2
		build._blob(
			Vector3(cos(angle) * out, lerpf(9.8, 14.6, t), sin(angle) * out),
			Vector3(1.9, 0.95, 1.9) * lerpf(1.1, 0.75, t) * (1.0 if detailed else 1.3),
			PINE_GREEN,
			detailed
		)
	return build._finish()


static func birch(detailed: bool) -> ArrayMesh:
	var build := NatureMeshes.new(3)
	var trunk: Array[Vector2] = [Vector2(0.17, -0.4)]
	for i in range(1, 12):
		trunk.append(Vector2(lerpf(0.16, 0.05, i / 11.0), i))
	if detailed:
		build._birch_trunk(trunk)
	else:
		build._tube([trunk[0], trunk[-1]], 4, BIRCH_BARK)
	var clumps := 9 if detailed else 3
	for i in clumps:
		var t := (i + 0.5) / clumps
		var angle := i * 2.4
		var out := 1.25 * sin(PI * (0.25 + 0.7 * t))
		build._blob(
			Vector3(cos(angle) * out, lerpf(4.8, 11.6, t), sin(angle) * out),
			Vector3(1.35, 1.5, 1.35) * lerpf(1.1, 0.7, t) * (1.0 if detailed else 1.4),
			BIRCH_GREEN,
			detailed
		)
	return build._finish()


## About one metre across.
static func boulder() -> ArrayMesh:
	var build := NatureMeshes.new(4)
	build._blob(Vector3(0, 0.15, 0), Vector3(0.62, 0.45, 0.5), Color("77776f"), true, Color("4d5a35"))
	return build._finish()


static func grass_tuft() -> ArrayMesh:
	var build := NatureMeshes.new(5)
	for i in 9:
		var angle := i * 2.4
		var foot := Vector3(cos(angle), 0, sin(angle)) * build._random.randf_range(0.02, 0.2)
		var across := Vector3(-sin(angle), 0, cos(angle)) * 0.035
		var tip := foot * 2.2 + Vector3.UP * build._random.randf_range(0.25, 0.55)
		for corner: Vector3 in [foot - across, tip, foot + across]:
			var is_tip := corner == tip
			# Pointing the normals up lights the grass like the ground it grows on.
			build._tool.set_normal(Vector3.UP)
			build._tool.set_color(Color("a5a052") if is_tip else Color("3f5220"))
			build._tool.add_vertex(corner)
	return build._finish(false)


func _init(seed_value: int) -> void:
	_random.seed = seed_value
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


func _finish(flat := true) -> ArrayMesh:
	if flat:
		_tool.generate_normals()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	material.metallic_specular = 0.1
	if not flat:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tool.set_material(material)
	return _tool.commit()


## Triangles are given clockwise as seen from outside.
func _triangle(a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	_tool.set_smooth_group(-1)
	for pair: Array in [[a, ca], [b, cb], [c, cc]]:
		_tool.set_color(pair[1])
		_tool.add_vertex(pair[0])


func _ring(radius: float, y: float, i: int, sides: int) -> Vector3:
	var angle := TAU * i / sides
	return Vector3(cos(angle) * radius, y, sin(angle) * radius)


## Rings are [radius, height] from the bottom up.
func _tube(rings: Array[Vector2], sides: int, low: Color, high := low) -> void:
	for r in rings.size() - 1:
		var a := rings[r]
		var b := rings[r + 1]
		var ca := low.lerp(high, float(r) / maxi(1, rings.size() - 2)) if r > 0 else low
		var cb := low.lerp(high, float(r + 1) / (rings.size() - 1))
		for i in sides:
			var p := _ring(a.x, a.y, i, sides)
			var q := _ring(a.x, a.y, i + 1, sides)
			var s := _ring(b.x, b.y, i, sides)
			var t := _ring(b.x, b.y, i + 1, sides)
			_triangle(p, s, q, ca, cb, ca)
			_triangle(q, s, t, ca, cb, cb)


func _birch_trunk(rings: Array[Vector2]) -> void:
	for r in rings.size() - 1:
		var low := rings[r]
		var high := rings[r + 1]
		var middle := low.lerp(high, _random.randf_range(0.6, 0.85))
		_tube([low, middle], 6, BIRCH_BARK)
		_tube([middle, high], 6, BIRCH_MARKS if r < 2 or _random.randf() < 0.6 else BIRCH_BARK)


## One layer of drooping branches: a cone with an uneven hem.
func _skirt(bottom: float, radius: float, top: float, sides: int, t: float) -> void:
	var hem: Array[Vector3] = []
	var turn := _random.randf() * TAU
	for i in sides * 2:
		var out := radius * (1.0 if i % 2 == 0 else 0.68) * _random.randf_range(0.88, 1.1)
		var angle := turn + TAU * i / (sides * 2)
		var droop := 0.0 if i % 2 == 0 else 0.35
		hem.append(Vector3(cos(angle) * out, bottom + droop, sin(angle) * out))
	var light := SPRUCE_LIGHT.lerp(SPRUCE_DARK, 0.45 * (1.0 - t))
	for i in hem.size():
		var a := hem[i]
		var b := hem[(i + 1) % hem.size()]
		_triangle(a, Vector3(0, top, 0), b, light, SPRUCE_DARK, light)
		_triangle(b, Vector3(0, bottom + 0.7, 0), a, SPRUCE_DARK, SPRUCE_DARK, SPRUCE_DARK)


## A lumpy ball, darker underneath. With a top colour it looks overgrown.
func _blob(
	middle: Vector3, size: Vector3, color: Color, detailed: bool, top := color.lightened(0.12)
) -> void:
	var sides := 7 if detailed else 5
	var rings := 4 if detailed else 2
	var points: Array[Array] = []
	for r in rings + 1:
		var polar := PI * r / rings
		var row: Array[Vector3] = []
		for i in sides:
			var angle := TAU * (i + 0.5 * (r % 2)) / sides
			var bump := _random.randf_range(0.82, 1.15) if r > 0 and r < rings else 1.0
			row.append(Vector3(sin(polar) * cos(angle), -cos(polar), sin(polar) * sin(angle)) * bump)
		points.append(row)
	for r in rings:
		var low := color.darkened(0.45).lerp(top, float(r) / rings)
		var high := color.darkened(0.45).lerp(top, float(r + 1) / rings)
		for i in sides:
			var j := (i + 1) % sides
			var a: Vector3 = middle + points[r][i] * size
			var b: Vector3 = middle + points[r][j] * size
			var c: Vector3 = middle + points[r + 1][i] * size
			var d: Vector3 = middle + points[r + 1][j] * size
			_triangle(a, c, b, low, high, low)
			_triangle(b, c, d, low, high, high)
