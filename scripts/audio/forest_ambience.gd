class_name ForestAmbience
extends Node3D
## Wind in the trees and birds, recorded in real forests. The track scene only
## needs to contain this node.


func _ready() -> void:
	var forest := AudioStreamPlayer.new()
	forest.stream = load("res://assets/audio/forest/ambience.wav")
	forest.bus = &"Ambience"
	forest.volume_db = -20.0
	add_child(forest)
	forest.play()
