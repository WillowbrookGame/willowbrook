extends SceneTree

const SCHEMA := preload("res://game/network/browser/message_schema.gd")

func _initialize() -> void:
	var town := {"type":"world","zone":"town","presence":[],"players":[],"homeExteriors":[{"plot":0,"variant":"starter","paint":"sage"}]}
	var neighborhood := {"type":"world","zone":"neighborhood","housingBlock":0,"presence":[],"players":[],"neighborhoodLots":[{"lot":0,"variant":"family","paint":"sky","fence":false,"trees":false,"decor":false}]}
	var owner := {"pets":{"owned":[],"activeId":null},"home":{"plot":0,"variant":"starter","paint":"butter"},"mortgage":null,"bankEligible":true,"homePlots":[]}
	var ok := SCHEMA.valid(town) and SCHEMA.valid(neighborhood) and SCHEMA._pet_payload(owner)
	town.homeExteriors[0].owner = 42
	ok = ok and not SCHEMA.valid(town)
	town.homeExteriors = [{"plot":0,"variant":"cottage"}]
	ok = ok and SCHEMA.valid(town)
	neighborhood.neighborhoodLots[0].paint = "#123456"
	owner.home.paint = "unlisted"
	ok = ok and not SCHEMA.valid(neighborhood) and not SCHEMA._pet_payload(owner)
	owner.home.erase("paint")
	ok = ok and SCHEMA._pet_payload(owner)
	var args := OS.get_cmdline_user_args()
	if args.size() == 1:
		var packets: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
		if not packets is Array or packets.is_empty():
			ok = false
		else:
			for packet in packets:
				if not packet is Dictionary or not SCHEMA.valid(packet):
					push_error("Rejected real house paint packet: " + str(packet.get("type","invalid")))
					ok = false
	if ok:
		print("PASS Godot house paint packet validation")
	else:
		push_error("House paint packet validation failed")
	quit(0 if ok else 1)
