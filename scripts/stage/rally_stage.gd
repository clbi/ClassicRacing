class_name RallyStage
extends Stage
## "Skogsvägen": builds the road and its surroundings, and times the car driving it.

## The car starts with its middle this far behind the start line.
const BEHIND_LINE := 8.0
const START_COLOR := Color("1d5a28")
const SPLIT_COLOR := Color("1f4e9c")
const FINISH_COLOR := Color("a8231c")
## Further from the middle than this, the car no longer follows the road.
const OFF_ROAD := 15.0

var terrain := StageTerrain.new(Skogsvagen.NOTES, Skogsvagen.CRESTS, Skogsvagen.LAKE)
var route := terrain.route
var clock := StageClock.new(Skogsvagen.splits(route), Skogsvagen.finish(route))
var best_times := BestTimes.new()

var _car: Car
## How far the car has come. Only moves while the car follows the road, so driving
## through the forest to a later part of the stage gains nothing.
var _offset := 0.0
var _hud := StageHud.new()


func _ready() -> void:
	add_child(terrain)
	var clearings: Array[Vector3] = []
	for place: Array in Skogsvagen.COTTAGES:
		clearings.append(StageProps.clearing(route, place, StageProps.COTTAGE_CLEARING))
	for place: Array in Skogsvagen.TIMBER:
		clearings.append(StageProps.clearing(route, place, StageProps.TIMBER_CLEARING))
	add_child(StageForest.new(terrain, clearings))
	_add_props()
	add_child(_hud)
	clock.split_passed.connect(_on_split_passed)
	clock.finished.connect(_on_finished)


func start_transform() -> Transform3D:
	return route.transform_at(Skogsvagen.START - BEHIND_LINE)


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
	_offset = Skogsvagen.START - BEHIND_LINE
	clock.start_countdown(_offset)
	_hud.reset(_best_at(-1))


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
	match clock.state:
		StageClock.State.COUNTDOWN:
			_hud.show_countdown(clock.countdown_left)
		StageClock.State.RUNNING:
			if was_counting:
				_car.controls_locked = false
				_hud.show_go()
			_hud.show_time(clock.time)
			_hud.show_off_road(not on_road)


func _on_split_passed(index: int, time: float) -> void:
	_hud.show_split(index, time, _best_at(index))


func _on_finished(time: float) -> void:
	var previous := _best_at(-1)
	var is_best := best_times.submit(Skogsvagen.ID, _car_id(), clock.times)
	_hud.show_result(time, previous, is_best)


## 0 when this car has not finished the stage before.
func _best_at(index: int) -> float:
	var best := best_times.get_best(Skogsvagen.ID, _car_id())
	return 0.0 if best.size() != Skogsvagen.splits(route).size() + 1 else best[index]


func _car_id() -> String:
	return _car.spec.resource_path.get_file().get_basename()


func _add_props() -> void:
	var props := StageProps.new(terrain)
	add_child(props)
	props.add_gate(Skogsvagen.START, "START", START_COLOR)
	var splits := Skogsvagen.splits(route)
	for i in splits.size():
		props.add_gate(splits[i], "MELLANTID %d" % (i + 1), SPLIT_COLOR)
	props.add_gate(Skogsvagen.finish(route), "MÅL", FINISH_COLOR)
	props.add_corner_signs()
	for place: Array in Skogsvagen.COTTAGES:
		props.add_cottage(place[0], place[1])
	for place: Array in Skogsvagen.TIMBER:
		props.add_timber(place[0], place[1])
	props.add_barrier(4.0)
	props.add_barrier(route.length - 4.0)
