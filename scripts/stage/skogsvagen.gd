class_name Skogsvagen
extends RefCounted
## The layout of the stage "Skogsvägen". Offsets are metres from where the road begins.

const ID := "skogsvagen"
const NAME := "Skogsvägen"
const START := 60.0
const ROAD_AFTER_FINISH := 130.0

const NOTES := [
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
## [offset, height, half length]
const CRESTS := [
	[400.0, 1.3, 26.0], [985.0, 1.8, 28.0], [1830.0, 1.6, 26.0], [2560.0, 1.9, 30.0]
]
## [offset, lateral distance to the middle, radius]
const LAKE: Array[float] = [2130.0, -88.0, 62.0]
## [offset, lateral distance]
const COTTAGES := [[640.0, 24.0], [2380.0, 25.0], [2960.0, -24.0]]
const TIMBER := [[270.0, -12.5], [1240.0, 12.5], [1700.0, -12.5], [2760.0, 12.5]]


static func finish(route: StageRoute) -> float:
	return route.length - ROAD_AFTER_FINISH


## Two split times that divide the stage in three.
static func splits(route: StageRoute) -> Array[float]:
	var driven := finish(route) - START
	return [START + driven / 3.0, START + driven * 2.0 / 3.0]
