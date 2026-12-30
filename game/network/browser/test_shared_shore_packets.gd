extends SceneTree

const Schema := preload("res://game/network/browser/message_schema.gd")

func _initialize() -> void:
	# A nearby Snowbell walker arrives in the shared beach frame. A normal
	# beach pose must still satisfy the smaller bounds on that zone.
	var walker := {"zone":"beach","id":1,"alias":"Walker","x":264.6,"y":.3,"z":-486.,
		"yaw":1.2,"grounded":true,"moving":true}
	var packet := {"type":"world","zone":"snowbell","presence":[],"players":[],"shorePlayers":[]}
	var ok := Schema.valid(packet)
	packet.shorePlayers.append(walker)
	ok = ok and Schema.valid(packet) and not Schema._pose(walker)
	packet.zone="private"
	ok = ok and Schema.valid(packet)
	packet.zone="town"
	ok = ok and not Schema.valid(packet)
	packet.zone="snowbell"
	walker.z=-1201.
	ok = ok and not Schema.valid(packet)
	walker.z=-486.
	walker.grounded="true"
	ok = ok and not Schema.valid(packet)
	if ok: print("PASS Snowbell roster and far pier coordinates, ordinary bounds and malformed rows")
	else: push_error("Shared shore packets failed validation")
	quit(0 if ok else 1)
