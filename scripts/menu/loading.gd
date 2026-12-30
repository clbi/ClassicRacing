class_name LoadingScreen
extends Control
## Shown while a stage is being built, which takes some seconds.

const SCENE := "res://scenes/loading.tscn"


static func drive(tree: SceneTree) -> void:
	tree.paused = false
	tree.change_scene_to_file(SCENE)


func _ready() -> void:
	var layout := Stages.layout(Rally.current_stage() if Rally.active else GameSettings.stage)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(centre)
	var box := MenuStyle.column(centre, 6)
	if Rally.active:
		MenuStyle.label(box, "Sträcka %d av %d" % [Rally.stage_index + 1, Stages.LAYOUTS.size()], 20, MenuStyle.ACCENT)
	MenuStyle.label(box, layout.display_name, 54)
	MenuStyle.label(box, layout.description, 20, MenuStyle.MUTED)
	MenuStyle.label(box, "Laddar banan …", 18, MenuStyle.MUTED)
	for label: Label in box.get_children():
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Let the text reach the screen before the work begins.
	for i in 3:
		await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/drive.tscn")
