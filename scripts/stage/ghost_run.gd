class_name GhostRun
extends RefCounted
## Where a car was during a run, so that the run can be shown again.

const FOLDER := "user://spokbilar"
const PER_SECOND := 20.0
const NUMBERS := 7  # Position and rotation

var _samples := PackedFloat32Array()


## Call every physics step while the clock runs.
func record(time: float, at: Transform3D) -> void:
	if time * PER_SECOND < _samples.size() / NUMBERS:
		return
	var turn := at.basis.get_rotation_quaternion()
	_samples.append_array([at.origin.x, at.origin.y, at.origin.z, turn.x, turn.y, turn.z, turn.w])


func duration() -> float:
	return maxf(0.0, (_samples.size() / NUMBERS - 1) / PER_SECOND)


func is_empty() -> bool:
	return _samples.size() < NUMBERS * 2


func at_time(time: float) -> Transform3D:
	var last := _samples.size() / NUMBERS - 1
	var place := clampf(time * PER_SECOND, 0.0, last)
	var i := mini(int(place), last - 1)
	return _sample(i).interpolate_with(_sample(i + 1), place - i)


func save(stage: StringName, car: String, folder := FOLDER) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open(_path(stage, car, folder), FileAccess.WRITE)
	if file == null:
		push_warning("Kunde inte spara spökbilen: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_var(_samples)


## Empty when that car has no saved run on the stage.
static func load_saved(stage: StringName, car: String, folder := FOLDER) -> GhostRun:
	var run := GhostRun.new()
	var file := FileAccess.open(_path(stage, car, folder), FileAccess.READ)
	if file != null:
		var saved: Variant = file.get_var()
		if saved is PackedFloat32Array and saved.size() % NUMBERS == 0:
			run._samples = saved
	return run


func _sample(i: int) -> Transform3D:
	var at := i * NUMBERS
	var turn := Quaternion(_samples[at + 3], _samples[at + 4], _samples[at + 5], _samples[at + 6])
	return Transform3D(Basis(turn.normalized()), Vector3(_samples[at], _samples[at + 1], _samples[at + 2]))


static func _path(stage: StringName, car: String, folder: String) -> String:
	return "%s/%s_%s.dat" % [folder, stage, car]
