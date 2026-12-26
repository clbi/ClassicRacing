class_name GameSettings
## The player's choices, kept between runs.

const PATH := "user://settings.cfg"
## Folders in res://cars/, in the order they are shown.
const CARS: Array[StringName] = [
	&"volvo_240", &"saab_900_turbo", &"volvo_740_turbo", &"toyota_celica"
]

## 0 gives a direct wheel, 1 a very soft one around the centre.
static var steering_softness := 0.35
static var vibration := 0.7
static var assist := 0.5
static var automatic := true
static var cockpit_camera := false
static var car := CARS[0]
## See Graphics.
static var graphics := Graphics.HIGH


static func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	steering_softness = file.get_value("driving", "steering_softness", steering_softness)
	vibration = file.get_value("driving", "vibration", vibration)
	assist = file.get_value("driving", "assist", assist)
	automatic = file.get_value("driving", "automatic", automatic)
	cockpit_camera = file.get_value("driving", "cockpit_camera", cockpit_camera)
	graphics = file.get_value("graphics", "level", graphics)
	var saved: StringName = file.get_value("driving", "car", car)
	if saved in CARS:
		car = saved


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("driving", "steering_softness", steering_softness)
	file.set_value("driving", "vibration", vibration)
	file.set_value("driving", "assist", assist)
	file.set_value("driving", "automatic", automatic)
	file.set_value("driving", "cockpit_camera", cockpit_camera)
	file.set_value("driving", "car", car)
	file.set_value("graphics", "level", graphics)
	file.save(PATH)


static func shape_steering(amount: float) -> float:
	return signf(amount) * pow(absf(amount), 1.0 + steering_softness)


static func car_spec(id: StringName) -> CarSpec:
	return load("res://cars/%s/%s.tres" % [id, id])
