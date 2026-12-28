extends SceneTree

const SCHEMA := preload("res://game/network/browser/message_schema.gd")

func _initialize() -> void:
	var payload := {"pets":{"owned":[],"activeId":null},"home":{"plot":6,"variant":"starter","address":{"zone":"neighborhood","block":0,"lot":0}},"mortgage":null,"bankEligible":true,"homePlots":[]}
	var ok := SCHEMA._pet_payload(payload)
	payload.home.address.block = 1
	ok = ok and not SCHEMA._pet_payload(payload)
	payload.home.address.block = 0
	payload.home.plot = 5
	ok = ok and not SCHEMA._pet_payload(payload)
	payload.home.erase("address")
	ok = ok and SCHEMA._pet_payload(payload)
	payload.home.plot = 6
	ok = ok and not SCHEMA._pet_payload(payload)
	var packet := {"type":"world","zone":"neighborhood","housingBlock":0,"presence":[],"players":[{"zone":"neighborhood","id":1,"alias":"Fixture","x":-27.0,"y":0.0,"z":-12.42,"yaw":0.0,"grounded":true,"moving":false}]}
	ok = ok and SCHEMA.valid(packet)
	packet.cedarLots = []
	for slot in 8:
		packet.cedarLots.append({"lot":slot,"variant":"starter","paint":"default","occupied":false,"trees":false,"decor":false,"fence":false})
	packet.players[0].x = -147.
	ok = ok and SCHEMA.valid(packet)
	packet.housingBlock = 1
	ok = ok and not SCHEMA.valid(packet)
	packet.mapleLots = packet.cedarLots.duplicate(true)
	packet.housingBlocks = 2
	packet.players[0].x = -244.
	ok = ok and SCHEMA.valid(packet)
	packet.players[0].x = -348.
	packet.vehicles = {"rows":[{"id":"a7","kind":"car","tier":0,"x":-286.,"z":-20.,"yaw":0.,"speed":0.,"driver":null,"passenger":null,"canDrive":true}],"self":null,"parkHome":false,"recallHome":false}
	ok = ok and SCHEMA.valid(packet)
	packet.vehicles.rows[0].x = -1827.
	ok = ok and not SCHEMA.valid(packet)
	packet.erase("vehicles")
	packet.players[0].x = -1827.
	ok = ok and not SCHEMA.valid(packet)
	packet.players[0].x = -616.
	packet.housingBlock = 3
	packet.fourStreets = true
	ok = ok and SCHEMA.valid(packet)
	packet.fernLots = packet.mapleLots
	ok = ok and not SCHEMA.valid(packet)
	packet.erase("fernLots")
	packet.erase("mapleLots")
	packet.housingBlocks = 1
	ok = ok and SCHEMA.valid(packet)
	packet.housingBlock = 4
	ok = ok and not SCHEMA.valid(packet)
	packet.nearbyStreets = []
	ok = ok and not SCHEMA.valid(packet)
	packet.housingBlocks = 13
	packet.housingBlock = 12
	packet.mapleLots = packet.cedarLots.duplicate(true)
	packet.fernLots = packet.cedarLots
	packet.birchLots = packet.cedarLots
	packet.players[0].x = -1822.
	packet.nearbyStreets = [packet.cedarLots,packet.cedarLots]
	ok = ok and SCHEMA.valid(packet)
	packet.nearbyStreets.pop_back()
	ok = ok and not SCHEMA.valid(packet)
	for field in ["fourStreets","nearbyStreets","fernLots","birchLots"]: packet.erase(field)
	packet.housingBlock = 1
	packet.housingBlocks = 2
	packet.mapleLots = packet.cedarLots.duplicate(true)
	packet.players[0].x = -244.
	ok = ok and SCHEMA.valid({"type":"vehicleEvent","ok":true,"text":"Exit","exit":{"x":-1822.,"z":-12.}})
	packet.mapleLots[0].lot = 1
	ok = ok and not SCHEMA.valid(packet)
	packet.erase("mapleLots")
	packet.housingBlock = 0
	packet.cedarLots[7].lot = 6
	ok = ok and not SCHEMA.valid(packet)
	packet.cedarLots.pop_back()
	ok = ok and not SCHEMA.valid(packet)
	packet.erase("cedarLots")
	packet.housingBlock = 13
	ok = ok and not SCHEMA.valid(packet)
	packet.erase("housingBlock")
	ok = ok and not SCHEMA.valid(packet)
	ok = ok and SCHEMA.valid({"type":"homeVisit","action":"enter","ok":true,"plot":6,"variant":"starter"})
	ok = ok and not SCHEMA.valid({"type":"homeVisit","action":"enter","ok":true,"plot":110,"variant":"starter"})
	if ok:
		print("PASS Godot neighborhood packet validation")
	else:
		push_error("Neighborhood packet validation failed")
	quit(0 if ok else 1)
