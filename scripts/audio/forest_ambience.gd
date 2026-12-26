class_name ForestAmbience
extends Node3D
## Wind in the trees everywhere, and a bird now and then somewhere around the
## camera. The track scene only needs to contain this node.

const BIRDS := ["cuckoo", "willow_warbler", "great_tit"]

@export var seconds_between_birds := Vector2(4.0, 14.0)

var _bird := AudioStreamPlayer3D.new()
var _wait := 2.0


func _ready() -> void:
	var wind := AudioStreamPlayer.new()
	wind.stream = load("res://assets/audio/forest/wind.wav")
	wind.bus = &"Ambience"
	wind.volume_db = -17.0
	add_child(wind)
	wind.play()
	_bird.bus = &"Ambience"
	_bird.unit_size = 25.0
	_bird.volume_db = -12.0
	add_child(_bird)


func _process(delta: float) -> void:
	if _bird.playing:
		return
	_wait -= delta
	var camera := get_viewport().get_camera_3d()
	if _wait > 0.0 or camera == null:
		return
	_wait = randf_range(seconds_between_birds.x, seconds_between_birds.y)
	var direction := Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	_bird.global_position = camera.global_position + direction * randf_range(25.0, 60.0) + Vector3.UP * 8.0
	_bird.stream = load("res://assets/audio/forest/%s.wav" % BIRDS.pick_random())
	_bird.pitch_scale = randf_range(0.96, 1.04)
	_bird.play()
