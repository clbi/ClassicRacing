class_name PlaceholderCar
## Simple boxes, used by cars that have no model yet.


## Has the same nodes as a real model.
static func build(spec: CarSpec) -> Node3D:
	var root := Node3D.new()
	var body := _body(spec)
	body.name = "Body"
	root.add_child(body)
	for wheel_name: String in ["WheelFL", "WheelFR", "WheelRL", "WheelRR"]:
		var wheel := _wheel(spec)
		wheel.name = wheel_name
		root.add_child(wheel)
	return root


static func _body(spec: CarSpec) -> Node3D:
	var root := Node3D.new()
	var paint := Color("7a1f1f")
	var half := spec.size.z / 2
	_box(root, Vector3(spec.size.x, 0.52, spec.size.z), Vector3(0, 0.56, 0), paint)
	_box(root, Vector3(spec.size.x * 0.86, 0.5, spec.size.z * 0.5), Vector3(0, 1.06, 0.3), Color("1c2326"))
	_box(root, Vector3(spec.size.x * 0.84, 0.06, spec.size.z * 0.42), Vector3(0, 1.34, 0.3), paint)
	_box(root, Vector3(spec.size.x * 1.02, 0.14, 0.16), Vector3(0, 0.48, -half), Color("22282a"))
	_box(root, Vector3(spec.size.x * 1.02, 0.14, 0.16), Vector3(0, 0.48, half), Color("22282a"))
	for side: float in [-0.6, 0.6]:
		_box(root, Vector3(0.34, 0.2, 0.05), Vector3(side, 0.67, -half - 0.01), Color("fff3cf"))
		_box(root, Vector3(0.34, 0.2, 0.05), Vector3(side, 0.67, half + 0.01), Color("d8322a"))
	return root


static func _wheel(spec: CarSpec) -> Node3D:
	var root := Node3D.new()
	var tyre := CylinderMesh.new()
	tyre.top_radius = spec.wheel_radius
	tyre.bottom_radius = spec.wheel_radius
	tyre.height = 0.2
	_mesh(root, tyre, Vector3.ZERO, Color("15181a")).rotation.z = PI / 2
	_box(root, Vector3(0.215, spec.wheel_radius * 1.2, 0.09), Vector3.ZERO, Color("b9bdbd"))
	_box(root, Vector3(0.215, 0.09, spec.wheel_radius * 1.2), Vector3.ZERO, Color("b9bdbd"))
	return root


static func _box(parent: Node3D, size: Vector3, at: Vector3, color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_mesh(parent, mesh, at, color)


static func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.6
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance
