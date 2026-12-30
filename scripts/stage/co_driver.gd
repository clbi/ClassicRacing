class_name CoDriver
extends Node
## Reads the pace notes aloud a few seconds before each corner, and counts down at the start.

const VOICE := "res://assets/audio/voice/%s.wav"
## A note is read this many seconds before the car gets there, but never later than the
## shortest distance or earlier than the longest.
const SECONDS_AHEAD := 3.4
const NEAREST := 50.0
const FURTHEST := 170.0

var notes: Array[PaceNotes.Note]

var _offset := 0.0
var _next := 0
var _queue: Array[Dictionary] = []  # voice, and the offset after which it is too late to say it.
var _player := AudioStreamPlayer.new()


func _init(p_notes: Array[PaceNotes.Note]) -> void:
	notes = p_notes


func _ready() -> void:
	_player.bus = &"CoDriver"
	_player.finished.connect(_say_next)
	add_child(_player)


func reset(offset: float) -> void:
	_offset = offset
	_next = 0
	_queue.clear()
	_player.stop()


## Call every physics step with how far the car has come, and its speed in m/s.
func follow(offset: float, speed: float) -> void:
	_offset = offset
	var ahead := clampf(speed * SECONDS_AHEAD, NEAREST, FURTHEST)
	while _next < notes.size() and notes[_next].from <= offset + ahead:
		var note := notes[_next]
		_next += 1
		if note.from < offset:
			continue
		say(note.voice(), note.from)
		var distance := PaceNotes.distance_voice(note.gap)
		if distance != "" and note.kind != PaceNotes.Kind.FINISH:
			say(distance, note.to)


## Notes that are not behind the car yet and close enough to show, the nearest first.
func upcoming(count: int, within: float) -> Array[PaceNotes.Note]:
	var found: Array[PaceNotes.Note] = []
	for note in notes:
		if note.to >= _offset and note.from < _offset + within and found.size() < count:
			found.append(note)
	return found


func say(voice: String, before_offset := INF) -> void:
	_queue.append({"voice": voice, "before": before_offset})
	if is_inside_tree() and not _player.playing:
		_say_next()


func _say_next() -> void:
	while not _queue.is_empty():
		var line: Dictionary = _queue.pop_front()
		if line["before"] < _offset or not GameSettings.co_driver:
			continue
		_player.stream = load(VOICE % line["voice"])
		_player.play()
		return
