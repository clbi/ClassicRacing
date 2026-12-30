extends StageLayout
## A bit of everything, in the middle of the day.


func _init() -> void:
	id = &"skogsvagen"
	display_name = "Skogsvägen"
	description = "Lite av allt, mitt på dagen"
	notes = [
		["straight", 170],
		["right", 35, 90],
		["straight", 60],
		["left", 65, 60],
		["straight", 150],
		["right", 25, 160],
		["left", 50, 75],
		["right", 85, 38],
		["straight", 50],
		["left", 75, 42],
		["straight", 230],
		["right", 60, 55],
		["left", 40, 110],
		["straight", 90],
		["right", 125, 24],
		["straight", 110],
		["left", 45, 85],
		["left", 85, 34],
		["straight", 200],
		["right", 30, 180],
		["left", 35, 130],
		["straight", 120],
		["left", 70, 45],
		["straight", 45],
		["right", 90, 40],
		["straight", 70],
		["right", 40, 100],
		["straight", 180],
		["left", 130, 26],
		["straight", 90],
		["right", 55, 65],
		["left", 30, 140],
		["straight", 60],
		["right", 65, 50],
		["straight", 320],
	]
	crests = [
		[400.0, 1.3, 26.0], [985.0, 1.8, 28.0], [1830.0, 1.6, 26.0], [2560.0, 1.9, 30.0]
	]
	lake = [2130.0, -88.0, 62.0]
	cottages = [[640.0, 24.0], [2380.0, 25.0], [2960.0, -24.0]]
	timber = [[270.0, -12.5], [1240.0, 12.5], [1700.0, -12.5], [2760.0, 12.5]]
