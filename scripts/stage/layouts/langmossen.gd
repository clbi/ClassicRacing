extends StageLayout
## Long and fast through the morning mist.


func _init() -> void:
	id = &"langmossen"
	display_name = "Långmossen"
	description = "Lång och snabb i morgondis"
	landscape_seed = 88
	hilliness = 22.0
	notes = [
		["straight", 450],
		["right", 40, 120],
		["straight", 40],
		["right", 25, 120],
		["straight", 150],
		["left", 40, 105],
		["straight", 100],
		["left", 20, 150],
		["straight", 280],
		["right", 50, 85],
		["straight", 40],
		["left", 55, 110],
		["straight", 280],
		["left", 80, 36],
		["straight", 60],
		["left", 25, 140],
		["straight", 200],
		["right", 40, 115],
		["straight", 100],
		["left", 60, 90],
		["straight", 40],
		["right", 45, 105],
		["straight", 280],
		["left", 45, 95],
		["straight", 200],
		["right", 20, 210],
		["straight", 60],
		["right", 20, 160],
		["straight", 100],
		["right", 45, 85],
		["straight", 50],
		["right", 20, 160],
		["straight", 280],
		["right", 20, 200],
		["straight", 100],
		["right", 55, 75],
		["straight", 320],
	]
	crests = [
		[701.0, 1.4, 30.0], [1160.0, 2.0, 34.0], [1650.0, 1.8, 32.0], [2700.0, 2.1, 36.0], [3010.0, 1.6, 32.0],
		[3710.0, 2.0, 34.0]
	]
	lake = [2050.0, -95.0, 68.0]
	cottages = [[900.0, 24.0], [2280.0, 25.0], [3340.0, -24.0]]
	timber = [[330.0, 12.5], [1240.0, -12.5], [2630.0, 12.5], [3800.0, -12.5]]
	sky = "res://assets/sky/misty_morning.jpg"
	sky_rotation = 0.0
	sky_energy = 0.85
	sun_height = 46.0
	sun_direction = 146.0
	sun_color = Color(1, 0.96, 0.9)
	sun_energy = 0.9
	exposure = 0.95
	fog_color = Color(0.78, 0.81, 0.84)
	fog_density = 0.0085
	fog_on_sky = 0.5
