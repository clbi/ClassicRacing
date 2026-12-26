class_name WheelDust
extends CPUParticles3D
## Dust thrown up behind one wheel.

var car: Car
var wheel: CarWheel


func _ready() -> void:
	amount = 48
	lifetime = 1.6
	local_coords = false
	emitting = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	direction = Vector3.UP
	spread = 50.0
	initial_velocity_min = 0.4
	initial_velocity_max = 1.8
	gravity = Vector3(0, -0.3, 0)
	damping_min = 0.5
	damping_max = 1.2
	scale_amount_min = 0.6
	scale_amount_max = 1.3
	var growth := Curve.new()
	growth.add_point(Vector2(0, 0.25))
	growth.add_point(Vector2(1, 1.0))
	scale_amount_curve = growth
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.4))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	color_ramp = fade

	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	puff.gradient = Gradient.new()
	puff.gradient.set_color(0, Color.WHITE)
	puff.gradient.set_color(1, Color(1, 1, 1, 0))
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = puff
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 1.9)
	quad.material = material
	mesh = quad


func _physics_process(_delta: float) -> void:
	var stirred := wheel.slip_speed * 1.2 + absf(car.forward_speed()) * 0.15
	emitting = wheel.in_contact and wheel.surface.dust > 0.0 and stirred > 1.5
	if emitting:
		global_position = wheel.contact_point + Vector3.UP * 0.1
		var strength := clampf(stirred / 9.0, 0.15, 1.0) * wheel.surface.dust
		color = Color(wheel.surface.dust_color, strength)
