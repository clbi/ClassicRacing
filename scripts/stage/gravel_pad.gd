extends Stage
## A big open gravel field with cones, for getting to know a car.

const SIZE := 800.0


func _ready() -> void:
	_add_light()
	_add_ground()
	# A circle to slide around, a slalom, and scattered cones that show speed.
	for i in 16:
		_add_cone(Vector3(60, 0, -60) + Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 16) * 14.0)
	for i in 10:
		_add_cone(Vector3(0, 0, -40.0 - i * 22.0))
	for x in range(-350, 351, 50):
		for z in range(-350, 351, 50):
			if absi(x) > 20 or z > 20:
				_add_cone(Vector3(x, 0, z))


func start_transform() -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(-6, 0, 0))


func reset_transform_near(world_pos: Vector3) -> Transform3D:
	if absf(world_pos.x) > SIZE / 2 or absf(world_pos.z) > SIZE / 2:
		return start_transform()
	return Transform3D(Basis.IDENTITY, Vector3(world_pos.x, 0, world_pos.z))


func _add_light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 35, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("5d86ab")
	sky_material.sky_horizon_color = Color("cfd9d8")
	sky_material.ground_horizon_color = Color("a9a797")
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = Sky.new()
	environment.sky.sky_material = sky_material
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 0.4
	environment.ambient_light_color = Color("8f9aa0")
	environment.ambient_light_energy = 0.5
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color("c3cbc6")
	environment.fog_density = 0.0015
	environment.fog_sky_affect = 0.15
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)


func _add_ground() -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	body.add_child(shape)
	add_child(body)

	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	noise.fractal_octaves = 6
	var ramp := Gradient.new()
	ramp.set_color(0, Color("5f574a"))
	ramp.set_color(1, Color("94886f"))
	var texture := NoiseTexture2D.new()
	texture.width = 1024
	texture.height = 1024
	texture.seamless = true
	texture.generate_mipmaps = true
	texture.noise = noise
	texture.color_ramp = ramp
	var material := StandardMaterial3D.new()
	material.albedo_texture = texture
	material.roughness = 1.0
	material.uv1_scale = Vector3.ONE * SIZE / 8.0
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	plane.material = material
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	add_child(ground)


func _add_cone(at: Vector3) -> void:
	var cone := RigidBody3D.new()
	cone.mass = 2.0
	cone.collision_layer = Car.LOOSE_OBJECT_LAYER
	cone.collision_mask = Car.GROUND_LAYER | Car.CAR_LAYER | Car.LOOSE_OBJECT_LAYER
	cone.sleeping = true
	var shape := CollisionShape3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = 0.2
	cylinder.height = 0.7
	shape.shape = cylinder
	shape.position.y = 0.35
	cone.add_child(shape)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.03
	mesh.bottom_radius = 0.2
	mesh.height = 0.7
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("e8611c")
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.position.y = 0.35
	cone.add_child(visual)
	add_child(cone)
	cone.position = at
