class_name PaceNotes
## Works out what a co-driver has to say about a stage.

enum Kind { CORNER, CREST, FINISH }

const HAIRPIN := 0
## Corners up to these radii are called 1, 2, 3... and wider ones one more than the last.
const GRADES: Array[float] = [31.0, 42.0, 58.0, 80.0, 125.0]
const LONG := 78.0


## One thing to say, about the stretch of road between two offsets.
class Note:
	var kind: Kind
	var from: float
	var to: float
	## Corners only.
	var is_right := false
	## 1 is the slowest and 6 nearly flat out. HAIRPIN turns almost all the way around.
	var grade := 0
	var is_long := false
	## Metres of easy road after this note, before the next one.
	var gap := 0.0

	## Name of the recording in assets/audio/voice.
	func voice() -> String:
		match kind:
			Kind.CREST: return "kron"
			Kind.FINISH: return "mal"
		var degree := "harnal" if grade == HAIRPIN else str(grade)
		return ("hoger_" if is_right else "vanster_") + degree + ("_lang" if is_long else "")


static func build(layout: StageLayout, route: StageRoute) -> Array[Note]:
	var notes: Array[Note] = []
	var offset := 0.0
	for part: Array in layout.notes:
		var metres: float = part[1]
		if part[0] != "straight":
			metres = roundf(deg_to_rad(part[1]) * part[2])
			var corner := Note.new()
			corner.kind = Kind.CORNER
			corner.from = offset
			corner.to = offset + metres
			corner.is_right = part[0] == "right"
			corner.grade = _grade(part[1], part[2])
			corner.is_long = metres > LONG
			notes.append(corner)
		offset += metres
	for crest: Array in layout.crests:
		var hilltop := Note.new()
		hilltop.kind = Kind.CREST
		hilltop.from = crest[0] - crest[2] * 0.5
		hilltop.to = crest[0]
		notes.append(hilltop)
	var line := Note.new()
	line.kind = Kind.FINISH
	line.from = layout.finish(route)
	line.to = line.from
	notes.append(line)
	notes.sort_custom(func(a: Note, b: Note) -> bool: return a.from < b.from)
	for i in notes.size() - 1:
		notes[i].gap = maxf(notes[i + 1].from - notes[i].to, 0.0)
	return notes


## Recording for a distance worth mentioning, or "" when the next note follows at once.
static func distance_voice(metres: float) -> String:
	var rounded := roundi(metres / 50.0) * 50
	return "" if rounded < 50 else "avstand_%d" % mini(rounded, 400)


static func _grade(degrees: float, radius: float) -> int:
	if degrees >= 110.0 and radius <= 30.0:
		return HAIRPIN
	var grade := 1
	for limit in GRADES:
		if radius > limit:
			grade += 1
	return grade
