class_name RallyStage
extends Stage
## Builds the road and surroundings of one layout, and times the car driving it.

## The car starts with its middle this far behind the start line.
const BEHIND_LINE := 8.0
const START_COLOR := Color("1d5a28")
const SPLIT_COLOR := Color("1f4e9c")
const FINISH_COLOR := Color("a8231c")
## Further from the middle than this, the car no longer follows the road.
const OFF_ROAD := 15.0

## Set before adding the stage to the tree.
var layout: StageLayout
var terrain: StageTerrain
var route: StageRoute
var clock: StageClock
var co_driver: CoDriver
var best_times := BestTimes.new()
var ghost_folder := GhostRun.FOLDER

var _car: Car
## How far the car has come. Only moves while the car follows the road, so driving
## through the forest to a later part of the stage gains nothing.
var _offset := 0.0
var _hud := StageHud.new()
var _ghost: GhostCar
var _recording: GhostRun
var _counted := 0


func _ready() -> void:
	if layout == null:
		layout = Stages.layout(GameSettings.stage)
	_set_light()
	terrain = StageTerrain.new(layout)
	route = terrain.route
	clock = StageClock.new(layout.splits(route), layout.finish(route))
	co_driver = CoDriver.new(PaceNotes.build(layout, route))
	add_child(terrain)
	var clearings: Array[Vector3] = []
	for place: Array in layout.cottages:
		clearings.append(StageProps.clearing(route, place, StageProps.COTTAGE_CLEARING))
	for place: Array in layout.timber:
		clearings.append(StageProps.clearing(route, place, StageProps.TIMBER_CLEARING))
	add_child(StageForest.new(terrain, clearings))
	_add_props()
	add_child(co_driver)
	_hud.pace_notes.co_driver = co_driver
	add_child(_hud)
	clock.split_passed.connect(_on_split_passed)
	clock.finished.connect(_on_finished)


func start_transform() -> Transform3D:
	return route.transform_at(layout.start - BEHIND_LINE)


func surface_at(world_pos: Vector3) -> StringName:
	var place := route.locate(world_pos)
	var from_middle := absf(place.y)
	if from_middle <= StageTerrain.ROAD_HALF_WIDTH + 0.3:
		return &"gravel"
	return &"verge" if from_middle <= StageTerrain.VERGE_EDGE else &"forest"


func reset_transform_near(world_pos: Vector3) -> Transform3D:
	if _car != null:
		return route.transform_at(_offset)
	var place := route.locate(world_pos)
	return start_transform() if place == Vector2.INF else route.transform_at(place.x)


func begin(car: Car) -> void:
	_car = car
	_car.controls_locked = true
	_offset = layout.start - BEHIND_LINE
	_counted = 0
	clock.start_countdown(_offset)
	co_driver.reset(_offset)
	_hud.reset(layout.display_name, _best_at(-1))
	_recording = GhostRun.new()
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	var run := GhostRun.load_saved(layout.id, _car_id(), ghost_folder)
	if not run.is_empty():
		_ghost = GhostCar.new(run, _car.spec)
		_ghost.visible = false
		add_child(_ghost)


## Metres from where the road begins to how far the car has come.
func progress() -> float:
	return _offset


func _physics_process(delta: float) -> void:
	if _car == null:
		return
	var place := route.locate_near(_car.global_position, _offset)
	var on_road := absf(place.y) < OFF_ROAD
	if on_road:
		_offset = place.x
	var was_counting := clock.state == StageClock.State.COUNTDOWN
	clock.advance(delta, _offset)
	_hud.pace_notes.offset = _offset
	match clock.state:
		StageClock.State.COUNTDOWN:
			var left := ceili(clock.countdown_left)
			_hud.show_countdown(clock.countdown_left)
			if left != _counted:
				_counted = left
				co_driver.say("start_%d" % left)
		StageClock.State.RUNNING:
			if was_counting:
				_car.controls_locked = false
				_hud.show_go()
				co_driver.say("start_kor")
			_recording.record(clock.time, _car.global_transform)
			co_driver.follow(_offset, _car.linear_velocity.length())
			_hud.show_time(clock.time)
			_hud.show_off_road(not on_road)


func _process(_delta: float) -> void:
	if _ghost == null:
		return
	if clock.state != StageClock.State.RUNNING or not GameSettings.ghost:
		_ghost.visible = false
		return
	var between := Engine.get_physics_interpolation_fraction() - 1.0
	var time := maxf(0.0, clock.time + between / Engine.physics_ticks_per_second)
	_ghost.show_at(time, _car.global_position)


func _on_split_passed(index: int, time: float) -> void:
	_hud.show_split(index, time, _best_at(index))


func _on_finished(time: float) -> void:
	var result := StageResult.new()
	result.layout = layout
	result.car = _car.spec
	result.times = clock.times.duplicate()
	result.previous_best = _best()
	result.is_best = best_times.submit(layout.id, _car_id(), clock.times)
	if result.is_best:
		_recording.record(time, _car.global_transform)
		_recording.save(layout.id, _car_id(), ghost_folder)
		co_driver.say("basta_tid")
	_car.controls_locked = true
	_hud.show_finish(time)
	finished.emit(result)


func hide_hud() -> void:
	_hud.visible = false


## Empty when this car has not finished the stage before.
func _best() -> Array[float]:
	var best := best_times.get_best(layout.id, _car_id())
	return best if best.size() == layout.splits(route).size() + 1 else ([] as Array[float])


## 0 when this car has not finished the stage before.
func _best_at(index: int) -> float:
	var best := _best()
	return 0.0 if best.is_empty() else best[index]


func _car_id() -> String:
	return _car.spec.id


func _set_light() -> void:
	var environment: Environment = $WorldEnvironment.environment.duplicate()
	var sky := Sky.new()
	var picture := PanoramaSkyMaterial.new()
	picture.panorama = load(layout.sky)
	picture.energy_multiplier = layout.sky_energy
	sky.sky_material = picture
	environment.sky = sky
	environment.sky_rotation.y = layout.sky_rotation
	environment.tonemap_exposure = layout.exposure
	environment.fog_light_color = layout.fog_color
	environment.fog_density = layout.fog_density
	environment.fog_sky_affect = layout.fog_on_sky
	$WorldEnvironment.environment = environment
	var sun: DirectionalLight3D = $Sun
	sun.rotation_degrees = Vector3(-layout.sun_height, layout.sun_direction, 0)
	sun.light_color = layout.sun_color
	sun.light_energy = layout.sun_energy
	sun.light_specular = layout.sun_glare


func _add_props() -> void:
	var props := StageProps.new(terrain)
	add_child(props)
	props.add_gate(layout.start, "START", START_COLOR)
	var splits := layout.splits(route)
	for i in splits.size():
		props.add_gate(splits[i], "MELLANTID %d" % (i + 1), SPLIT_COLOR)
	props.add_gate(layout.finish(route), "MÅL", FINISH_COLOR)
	props.add_corner_signs()
	for place: Array in layout.cottages:
		props.add_cottage(place[0], place[1])
	for place: Array in layout.timber:
		props.add_timber(place[0], place[1])
	props.add_barrier(4.0)
	props.add_barrier(route.length - 4.0)
