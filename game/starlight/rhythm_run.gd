extends RefCounted
## Study-friendly rhythm model: one judgment per cue, no penalty for an early tap.
const FILE := "res://game/starlight/chart.json"
var chart: Dictionary
var states: Array[int] = []
var hits := 0
var finished := false

func _init() -> void:
	chart = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	states.resize(chart.beats.size())
	states.fill(0)

func judge_time(t: float) -> void:
	if finished: return
	for i in states.size():
		if states[i] == 0 and t > float(chart.beats[i].at)+float(chart.window): states[i] = -1
	finished = t >= float(chart.end)

func press(lane: int, t: float) -> bool:
	judge_time(t)
	if finished: return false
	for i in states.size():
		var row: Dictionary = chart.beats[i]
		if states[i] == 0 and int(row.lane) == lane and absf(t-float(row.at)) <= float(chart.window):
			states[i] = 1
			hits += 1
			return true
	return false

func upcoming(t: float, lane: int) -> int:
	for i in states.size():
		var note: Dictionary = chart.beats[i]
		if states[i] == 0 and int(note.lane)==lane and float(note.at)-t <= float(chart.preview):
			return i
	return -1
