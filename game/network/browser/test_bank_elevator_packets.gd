extends SceneTree

const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const ELEVATOR := preload("res://game/skyhill/bank_elevator_timetable.gd")


func _initialize() -> void:
	var packet := {"type":"world", "zone":"town", "presence":[], "players":[]}
	var lift := ELEVATOR.new()
	var idle := lift.snapshot(1, 0)
	lift.request(0, false, 1, 0)
	var open := lift.snapshot(1, 0)
	lift.request(0, true, 1, 0)
	for row in [idle, open, lift.snapshot(1, 500), lift.snapshot(1, ELEVATOR.RIDE_MS)]:
		packet.bankElevator = row
		# Exercise JSON.parse, which converts the integer floors to floats.
		var received := SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer())
		if not SCHEMA.valid(packet) or received.is_empty() or not ELEVATOR.valid(received.bankElevator):
			push_error("Rejected a valid Town snapshot with elevator %s" % [row])
			quit(1)
			return
	for invalid in [[0, 0.5], [1, 2], [2, -1], [3, "1"], [4, 0], [5, -2], [5, false]]:
		packet.bankElevator = idle.duplicate()
		packet.bankElevator[invalid[0]] = invalid[1]
		if not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty():
			push_error("Accepted invalid elevator data %s" % [packet.bankElevator])
			quit(1)
			return
	print("PASS native and JSON Town snapshots with idle, open, moving and arrived elevators")
	quit()
