class_name CarCamera
extends Camera3D
## Follows the car from behind, or sits in the driver's seat.

const DISTANCE := 5.6
const HEIGHT := 2.1

var car: Car
var cockpit := false

var _heading := Vector3.FORWARD


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	snap()


## Skip the smoothing, after the car has been moved.
func snap() -> void:
	_heading = -car.global_basis.z
	_follow(1.0)


func _process(delta: float) -> void:
	_follow(delta)


func _follow(delta: float) -> void:
	var at := car.get_global_transform_interpolated()
	near = 0.05 if cockpit else 0.2
	if cockpit:
		fov = 72.0
		global_transform = Transform3D(at.basis, at * car.eye_position())
		return

	# Look partly where the car is going rather than where it points, so slides are easy to read.
	var forward := -at.basis.z
	var velocity := car.linear_velocity
	if car.forward_speed() > 4.0:
		forward = forward.normalized().lerp(velocity.normalized(), 0.45)
	forward.y = 0.0
	if forward.length() > 0.1:
		_heading = _heading.slerp(forward.normalized(), 1.0 - exp(-delta * 7.0)).normalized()
	var speed := velocity.length()
	fov = lerpf(58.0, 74.0, clampf(speed / 45.0, 0.0, 1.0))
	var target := at.origin + Vector3.UP * 1.0
	global_position = target - _heading * DISTANCE + Vector3.UP * (HEIGHT - 1.0)
	_stay_above_ground()
	look_at(target + _heading * 2.0)


func _stay_above_ground() -> void:
	var from := global_position + Vector3.UP * 4.0
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * 0.6, Car.GROUND_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit.normal.y > 0.5:
		global_position.y = maxf(global_position.y, hit.position.y + 0.6)
