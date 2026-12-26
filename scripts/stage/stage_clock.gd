class_name StageClock
extends RefCounted
## Times one run between the start line and the finish, with split times on the way.

signal split_passed(index: int, time: float)
signal finished(time: float)

enum State { WAITING, COUNTDOWN, RUNNING, FINISHED }

const COUNTDOWN := 5.0

var state := State.WAITING
var time := 0.0
var countdown_left := 0.0
## Times at the splits passed so far, followed by the finishing time.
var times: Array[float] = []

var _gates: Array[float]  # Offsets of the splits and the finish, in order.
var _offset := 0.0


func _init(splits: Array[float], finish: float) -> void:
	_gates = splits.duplicate()
	_gates.append(finish)


func start_countdown(offset: float) -> void:
	state = State.COUNTDOWN
	countdown_left = COUNTDOWN
	time = 0.0
	times.clear()
	_offset = offset


## Call every physics step with how far along the road the car has come.
func advance(delta: float, offset: float) -> void:
	if state == State.COUNTDOWN:
		countdown_left -= delta
		if countdown_left > 0.0001:
			return
		state = State.RUNNING
		countdown_left = 0.0
		_offset = offset
		return
	if state != State.RUNNING:
		return
	while state == State.RUNNING and offset >= _gates[times.size()]:
		# The line was crossed somewhere between two steps, so work out when.
		var gate := _gates[times.size()]
		var share := clampf(inverse_lerp(_offset, offset, gate), 0.0, 1.0) if offset > _offset else 1.0
		var passed := time + delta * share
		times.append(passed)
		if times.size() == _gates.size():
			state = State.FINISHED
			time = passed
			finished.emit(passed)
		else:
			split_passed.emit(times.size() - 1, passed)
	if state == State.RUNNING:
		time += delta
		_offset = offset


static func format(seconds: float) -> String:
	var hundredths := roundi(seconds * 100.0)
	return "%d:%02d,%02d" % [hundredths / 6000, hundredths / 100 % 60, hundredths % 100]


static func format_difference(seconds: float) -> String:
	var hundredths := roundi(absf(seconds) * 100.0)
	var sign_text := "−" if seconds < 0.0 and hundredths > 0 else "+"
	return "%s%d,%02d" % [sign_text, hundredths / 100, hundredths % 100]
