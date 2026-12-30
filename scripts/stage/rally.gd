class_name Rally
## Driving every stage in a row with one car, for the shortest time in total.

const ID := &"rallyt"

static var active := false
static var stage_index := 0
## Total time after each finished stage.
static var totals: Array[float] = []


static func start() -> void:
	active = true
	stage_index = 0
	totals = []


static func stop() -> void:
	active = false


static func current_stage() -> StringName:
	return Stages.all()[stage_index].id


static func add_time(seconds: float) -> void:
	totals.append(seconds + (totals[-1] if not totals.is_empty() else 0.0))


static func is_finished() -> bool:
	return totals.size() == Stages.LAYOUTS.size()


static func next_stage() -> void:
	stage_index = totals.size()


## Saves the total if it is this car's best. Returns the best total before it, or 0.
static func submit(car: String, best_times := BestTimes.new()) -> float:
	var best := best_times.get_best(ID, car)
	best_times.submit(ID, car, totals)
	return best[-1] if best.size() == totals.size() else 0.0
