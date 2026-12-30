class_name StageLayout
extends RefCounted
## What makes one stage different from another: the road, what stands beside it, and the light.
## Offsets are metres from where the road begins, and lateral distances are positive to the right.

var id := &""
var display_name := ""
var description := ""

## ["straight", metres] or ["left" / "right", degrees, radius].
var notes: Array = []
## Hilltops to fly over: [offset, height, half length].
var crests: Array = []
## [offset, lateral distance to the middle, radius].
var lake: Array[float] = []
## [offset, lateral distance]
var cottages: Array = []
var timber: Array = []
var start := 60.0
var road_after_finish := 130.0
## Another number gives another landscape.
var landscape_seed := 240
## Metres between the deepest valley and the middle height, roughly.
var hilliness := 34.0

var sky := "res://assets/sky/partly_cloudy.jpg"
var sky_rotation := -1.4304
var sky_energy := 1.3
## Towards the ground in degrees, then the compass direction. Has to match the sun in the sky.
var sun_height := 48.5
var sun_direction := 65.0
var sun_color := Color(1, 0.93, 0.82)
var sun_energy := 2.6
## How strongly the sun glares in damp gravel. A low sun needs less.
var sun_glare := 1.0
var exposure := 0.92
var fog_color := Color(0.62, 0.70, 0.78)
var fog_density := 0.0016
## How much the fog hides the sky.
var fog_on_sky := 0.0


func finish(route: StageRoute) -> float:
	return route.length - road_after_finish


## Two split times that divide the stage in three.
func splits(route: StageRoute) -> Array[float]:
	var driven := finish(route) - start
	return [start + driven / 3.0, start + driven * 2.0 / 3.0]
