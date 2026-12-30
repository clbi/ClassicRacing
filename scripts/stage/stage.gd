class_name Stage
extends Node3D
## Somewhere to drive. The root of every stage scene extends this. Ground is on collision layer 1.
## Drive puts stage and car together, neither creates the other.

## A timed run has reached the finish.
signal finished(result: StageResult)


## Where the car starts: origin on the ground, -Z along the road.
func start_transform() -> Transform3D:
	return global_transform


## Called when the car stands at the start, and again after each restart.
func begin(_car: Car) -> void:
	pass


## The name of a surface in res://surfaces/.
func surface_at(_world_pos: Vector3) -> StringName:
	return &"gravel"


## Where to put a car that has got stuck, normally the nearest point on the road.
func reset_transform_near(_world_pos: Vector3) -> Transform3D:
	return start_transform()
