extends RefCounted
## Follow server time between replies using monotonic ticks only. This estimate
## drives presentation. It never controls saves, rewards or activity timers.

const PHASES := ["Sunrise", "Day", "Sunset", "Night"]
var _window: Dictionary
var _anchor: int
var _at: int
var _correction := 0
var _last_tick: int
var _next_sync := 0
var _sent := -1
var _seq := 0

func _init(sample: Dictionary, ticks: int) -> void:
	_window = sample
	_anchor = int(sample.serverMs)
	_at = ticks
	_last_tick = ticks

func _estimate(ticks: int) -> int:
	var elapsed := maxi(0, ticks - _at)
	# Ease small errors at up to 50 ms/s, without running backwards.
	var limit := floori(elapsed * 0.05)
	return _anchor + elapsed + clampi(_correction, -limit, limit)

func refresh() -> void:
	_sent = -1
	_next_sync = 0

func poll(ticks: int, send: Callable) -> void:
	if ticks - _last_tick > 2000:
		refresh()
	_last_tick = ticks
	if ticks < _next_sync:
		return
	_seq += 1
	_sent = ticks
	_next_sync = ticks + 1500
	send.call({"type":"worldClock", "seq":_seq})

func receive(reply: Dictionary, ticks: int) -> void:
	if _sent < 0 or int(reply.seq) != _seq or ticks - _sent > 1000:
		return
	var sample: Dictionary = reply.worldClock
	var target := int(sample.serverMs) + roundi((ticks - _sent) * 0.5)
	_sent = -1
	_next_sync = ticks + 10000
	_anchor = _estimate(ticks)
	_at = ticks
	_correction = target - _anchor
	if absi(_correction) > 500:
		_anchor = target
		_correction = 0
	# Keep the previous interval while easing up to a boundary.
	if _anchor >= int(sample.startMs) or int(_window.endMs) != int(sample.startMs):
		_window = sample

func snapshot(ticks := Time.get_ticks_msec()) -> Dictionary:
	var now := _estimate(ticks)
	var i := PHASES.find(_window.phase)
	var start := int(_window.startMs)
	var end := int(_window.endMs)
	if now >= end:
		start = end
		end = int(_window.nextEndMs)
		i = (i + 1) % PHASES.size()
	if now >= end:
		return {}
	return {"serverMs":now, "nightMs":int(_window.get("nightMs",0)), "phase":PHASES[i], "startMs":start, "endMs":end,
		"next":PHASES[(i + 1) % PHASES.size()]}
