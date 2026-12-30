class_name GameSettings
## The player's choices, kept between runs.

const PATH := "user://settings.cfg"
## Folders in res://cars/, in the order they are shown.
const CARS: Array[StringName] = [
	&"volvo_240", &"saab_900_turbo", &"volvo_740_turbo", &"toyota_celica"
]
## Sound buses the player can turn down.
const VOLUME_NAMES := {
	&"Master": "Allt ljud", &"Engine": "Motor", &"Tyres": "Däck och grus", &"Ambience": "Skog och vind",
	&"CoDriver": "Kartläsare",
}

## 0 gives a direct wheel, 1 a very soft one around the centre.
static var steering_softness := 0.35
static var vibration := 0.7
static var assist := 0.5
static var automatic := true
static var cockpit_camera := false
static var co_driver := true
static var pace_arrows := true
static var ghost := true
static var car := CARS[0]
static var stage: StringName = &"skogsvagen"
## See Graphics.
static var graphics := Graphics.HIGH
static var fullscreen := true
static var show_fps := false
## Bus -> share of its normal volume.
static var volumes := {&"Master": 1.0, &"Engine": 1.0, &"Tyres": 1.0, &"Ambience": 1.0, &"CoDriver": 1.0}

static var _normal_volumes := {}


static func load_saved() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	steering_softness = file.get_value("driving", "steering_softness", steering_softness)
	vibration = file.get_value("driving", "vibration", vibration)
	assist = file.get_value("driving", "assist", assist)
	automatic = file.get_value("driving", "automatic", automatic)
	cockpit_camera = file.get_value("driving", "cockpit_camera", cockpit_camera)
	co_driver = file.get_value("driving", "co_driver", co_driver)
	pace_arrows = file.get_value("driving", "pace_arrows", pace_arrows)
	ghost = file.get_value("driving", "ghost", ghost)
	stage = file.get_value("driving", "stage", stage)
	graphics = clampi(file.get_value("graphics", "level", graphics), Graphics.LOW, Graphics.HIGH)
	fullscreen = file.get_value("graphics", "fullscreen", fullscreen)
	show_fps = file.get_value("graphics", "show_fps", show_fps)
	for bus: StringName in volumes:
		volumes[bus] = clampf(file.get_value("sound", bus, volumes[bus]), 0.0, 1.0)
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
	file.set_value("driving", "co_driver", co_driver)
	file.set_value("driving", "pace_arrows", pace_arrows)
	file.set_value("driving", "ghost", ghost)
	file.set_value("driving", "car", car)
	file.set_value("driving", "stage", stage)
	file.set_value("graphics", "level", graphics)
	file.set_value("graphics", "fullscreen", fullscreen)
	file.set_value("graphics", "show_fps", show_fps)
	for bus: StringName in volumes:
		file.set_value("sound", bus, volumes[bus])
	file.save(PATH)


static func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)


static func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply_window()
	save()


## Turns each bus down from the level it was mixed at.
static func apply_volumes() -> void:
	for bus: StringName in volumes:
		var index := AudioServer.get_bus_index(bus)
		if not _normal_volumes.has(bus):
			_normal_volumes[bus] = AudioServer.get_bus_volume_db(index)
		# Squared, because the ear hears loudness that way.
		AudioServer.set_bus_volume_db(index, _normal_volumes[bus] + linear_to_db(maxf(pow(volumes[bus], 2.0), 0.0001)))


static func shape_steering(amount: float) -> float:
	return signf(amount) * pow(absf(amount), 1.0 + steering_softness)


static func car_spec(id: StringName) -> CarSpec:
	return load("res://cars/%s/%s.tres" % [id, id])
