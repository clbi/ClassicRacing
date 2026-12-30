extends StageLayout
## Tight, twisting and hilly, with the evening sun low between the trees.


func _init() -> void:
	id = &"kvarnbacken"
	display_name = "Kvarnbacken"
	description = "Trång och krokig i kvällssol"
	landscape_seed = 517
	hilliness = 46.0
	notes = [
		["straight", 205],
		["right", 70, 36],
		["left", 40, 55],
		["straight", 35],
		["left", 35, 65],
		["straight", 60],
		["left", 40, 50],
		["straight", 60],
		["right", 40, 80],
		["straight", 110],
		["right", 50, 80],
		["straight", 50],
		["right", 60, 60],
		["straight", 35],
		["left", 80, 44],
		["straight", 35],
		["right", 50, 70],
		["straight", 80],
		["right", 85, 38],
		["straight", 35],
		["left", 80, 42],
		["straight", 80],
		["right", 75, 36],
		["straight", 140],
		["left", 130, 25],
		["right", 130, 26],
		["straight", 60],
		["left", 95, 44],
		["straight", 60],
		["left", 60, 80],
		["straight", 35],
		["right", 85, 46],
		["left", 40, 80],
		["straight", 60],
		["left", 85, 34],
		["straight", 35],
		["left", 65, 36],
		["right", 140, 24],
		["straight", 50],
		["right", 60, 50],
		["straight", 60],
		["left", 35, 65],
		["straight", 80],
		["right", 65, 44],
		["straight", 80],
		["left", 35, 50],
		["straight", 140],
		["right", 135, 24],
		["straight", 300],
	]
	crests = [
		[628.0, 1.5, 26.0], [1098.0, 1.4, 24.0], [1485.0, 1.9, 30.0], [2594.0, 1.4, 24.0], [2865.0, 1.8, 30.0]
	]
	lake = [1834.0, 92.0, 55.0]
	cottages = [[395.0, 23.0], [1700.0, -24.0], [2484.0, 24.0], [3080.0, -23.0]]
	timber = [[120.0, 12.5], [1330.0, -12.5], [2140.0, 12.5], [2725.0, -12.5]]
	sky = "res://assets/sky/late_afternoon.jpg"
	sky_rotation = 0.0
	sky_energy = 0.95
	sun_height = 19.5
	sun_direction = 144.0
	sun_color = Color(1, 0.76, 0.5)
	sun_energy = 3.0
	sun_glare = 0.2
	exposure = 1.0
	fog_color = Color(0.86, 0.72, 0.56)
	fog_density = 0.0022
