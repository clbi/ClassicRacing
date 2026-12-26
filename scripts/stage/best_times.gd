class_name BestTimes
extends RefCounted
## Remembers the fastest run on each stage with each car, split times included.

const PATH := "user://basta_tider.cfg"

var _path: String
var _file := ConfigFile.new()


func _init(path := PATH) -> void:
	_path = path
	_file.load(_path)  # A missing file simply means no times yet.


## Split times followed by the finishing time, or empty if that car has not finished the stage.
func get_best(stage: String, car: String) -> Array[float]:
	var times: Array[float] = []
	times.assign(_file.get_value(stage, car, []))
	return times


## Saves the run if it is the fastest so far. Returns whether it was.
func submit(stage: String, car: String, times: Array[float]) -> bool:
	var best := get_best(stage, car)
	if best.size() == times.size() and best[-1] <= times[-1]:
		return false
	_file.set_value(stage, car, times)
	var error := _file.save(_path)
	if error != OK:
		push_warning("Kunde inte spara bästa tiden: %s" % error_string(error))
	return true
