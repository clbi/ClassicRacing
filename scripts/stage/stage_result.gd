class_name StageResult
extends RefCounted
## How a run went, for showing at the finish.

var layout: StageLayout
var car: CarSpec
## Split times followed by the finishing time.
var times: Array[float] = []
## The same for the fastest run before this one. Empty when there was none.
var previous_best: Array[float] = []
var is_best := false
