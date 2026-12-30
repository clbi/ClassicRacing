class_name Stages
## Every stage in the game, in the order they are driven in the rally.

const LAYOUTS: Array[GDScript] = [
	preload("res://scripts/stage/layouts/skogsvagen.gd"),
	preload("res://scripts/stage/layouts/kvarnbacken.gd"),
	preload("res://scripts/stage/layouts/langmossen.gd"),
]


static func all() -> Array[StageLayout]:
	var layouts: Array[StageLayout] = []
	for script in LAYOUTS:
		layouts.append(script.new())
	return layouts


## The first stage if there is none with that id.
static func layout(id: StringName) -> StageLayout:
	var layouts := all()
	for candidate in layouts:
		if candidate.id == id:
			return candidate
	return layouts[0]
