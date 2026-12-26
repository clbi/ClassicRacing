extends SceneTree
## Photographs every detailed tree from two sides, for NatureMeshes.distant_tree().
## Needs a display:
## godot --path . --rendering-method forward_plus --script res://tools/nature/bake_trees.gd

const PIXELS := Vector2i(512, 1138)


func _initialize() -> void:
	for kind: String in NatureMeshes.TREES:
		var sheet := Image.create(PIXELS.x * 2, PIXELS.y, false, Image.FORMAT_RGBA8)
		for side in 2:
			sheet.blit_rect(await _photograph(kind, side), Rect2i(Vector2i.ZERO, PIXELS), Vector2i(PIXELS.x * side, 0))
		sheet.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
		sheet.fix_alpha_edges()
		sheet.save_png("res://assets/nature/far_%s.png" % kind)
	quit()


func _photograph(kind: String, side: int) -> Image:
	var view := SubViewport.new()
	view.size = PIXELS
	view.transparent_bg = true
	view.own_world_3d = true
	view.debug_draw = Viewport.DEBUG_DRAW_UNSHADED
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var model := MeshInstance3D.new()
	model.mesh = NatureMeshes.tree(kind)
	view.add_child(model)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = NatureMeshes.PICTURE_SIZE.y
	view.add_child(camera)
	# The first picture is seen along Z and the second along X, like the crossed cards.
	var from := Vector3.BACK if side == 0 else Vector3.LEFT
	var middle := Vector3.UP * (NatureMeshes.PICTURE_SIZE.y / 2.0 - NatureMeshes.PICTURE_BELOW)
	camera.look_at_from_position(middle + from * 30.0, middle)
	camera.make_current()
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	picture.convert(Image.FORMAT_RGBA8)
	view.queue_free()
	return picture
