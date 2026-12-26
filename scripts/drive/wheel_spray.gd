class_name WheelSpray
extends Node3D
## Dust and small stones thrown up by one wheel.

const DUST_SHADER := preload("res://shaders/dust.gdshader")

var car: Car
var wheel: CarWheel

var _dust := GPUParticles3D.new()
var _stones := GPUParticles3D.new()
var _dust_process := ParticleProcessMaterial.new()
var _stone_process := ParticleProcessMaterial.new()

static var _dust_material: ShaderMaterial


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_set_up_dust()
	_set_up_stones()


func _physics_process(_delta: float) -> void:
	var speed := absf(car.forward_speed())
	var stirred := wheel.slip_speed * 1.3 + speed * (0.12 if wheel.is_front else 0.22)
	var active := wheel.in_contact and stirred > 1.5
	_dust.emitting = active and wheel.surface.dust > 0.0
	_stones.emitting = active and wheel.slip_speed > 1.5
	if not active:
		return
	global_position = wheel.contact_point + Vector3.UP * 0.08
	var amount := clampf(stirred / 11.0, 0.0, 1.0)

	# Dust is dragged along by the car for a moment before it hangs in the air.
	var pull := car.linear_velocity * 0.25
	_dust_process.direction = (pull + Vector3.UP * 1.2).normalized()
	_dust_process.initial_velocity_min = pull.length() * 0.5 + 0.3
	_dust_process.initial_velocity_max = pull.length() + 1.4
	_dust.amount_ratio = lerpf(0.25, 1.0, amount)
	_dust_process.color = Color(wheel.surface.dust_color, lerpf(0.3, 0.95, amount) * wheel.surface.dust)

	# Stones leave the way the tyre pushes them.
	var thrown := car.linear_velocity * 0.45 - car.global_basis * Vector3(0, 0, -1) * wheel.slip_speed * 0.5
	_stone_process.direction = (thrown + Vector3.UP * 2.5).normalized()
	_stone_process.initial_velocity_min = thrown.length() * 0.5 + 1.0
	_stone_process.initial_velocity_max = thrown.length() + 3.0
	_stones.amount_ratio = clampf(wheel.slip_speed / 8.0, 0.1, 1.0)


func _set_up_dust() -> void:
	if _dust_material == null:
		var noise := FastNoiseLite.new()
		noise.frequency = 0.012
		noise.fractal_octaves = 5
		var texture := NoiseTexture2D.new()
		texture.width = 256
		texture.height = 256
		texture.seamless = true
		texture.generate_mipmaps = true
		texture.noise = noise
		_dust_material = ShaderMaterial.new()
		_dust_material.shader = DUST_SHADER
		_dust_material.set_shader_parameter("noise", texture)
	_dust_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_dust_process.emission_sphere_radius = 0.15
	_dust_process.spread = 28.0
	_dust_process.gravity = Vector3(0.25, 0.12, 0.1)
	_dust_process.damping_min = 2.0
	_dust_process.damping_max = 4.0
	_dust_process.angle_min = -180.0
	_dust_process.angle_max = 180.0
	_dust_process.scale_min = 2.0
	_dust_process.scale_max = 4.4
	_dust_process.scale_curve = _curve([Vector2(0, 0.25), Vector2(0.2, 0.65), Vector2(1, 1)])
	_dust_process.alpha_curve = _curve([Vector2(0, 0), Vector2(0.08, 1), Vector2(0.4, 0.6), Vector2(1, 0)])
	var quad := QuadMesh.new()
	quad.material = _dust_material
	_set_up(_dust, _dust_process, quad, 170, 3.0)


func _set_up_stones() -> void:
	_stone_process.spread = 22.0
	_stone_process.gravity = Vector3(0, -9.8, 0)
	_stone_process.scale_min = 0.4
	_stone_process.scale_max = 1.5
	var stone := BoxMesh.new()
	stone.size = Vector3(0.018, 0.013, 0.022)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.27, 0.23)
	material.roughness = 0.95
	stone.material = material
	_set_up(_stones, _stone_process, stone, 60, 0.7)


func _set_up(
	particles: GPUParticles3D, process: ParticleProcessMaterial, mesh: Mesh, amount: int, lifetime: float
) -> void:
	particles.process_material = process
	particles.draw_pass_1 = mesh
	particles.amount = amount
	particles.lifetime = lifetime
	particles.emitting = false
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-60, -10, -60), Vector3(120, 30, 120))
	add_child(particles)


func _curve(points: Array[Vector2]) -> CurveTexture:
	var curve := Curve.new()
	for point in points:
		curve.add_point(point)
	var texture := CurveTexture.new()
	texture.curve = curve
	return texture
