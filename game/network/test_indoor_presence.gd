extends SceneTree

const MAP := preload("res://game/map.gd")
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
var session: Node
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		push_error(detail)


func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	session = root.get_node("WillowbrookSession")
	session.admitted = true
	_check(not session._network_zone("home:0"), "Homes must use the separate visitor channel")
	for zone: String in MAP.ROOM_NAMES:
		if zone == "home":
			continue
		var first := await _arrival(zone,"Elm","Oak")
		var second := await _arrival(zone,"Oak","Elm")
		_check(first.distance_to(second) >= .8, zone + ": simultaneous arrivals overlapped")
		if zone == "city_hall":
			var third := await _arrival(zone,"Elm","Oak",first)
			var fourth := await _arrival(zone,"Oak","Elm",first)
			_check(third.distance_to(fourth) >= .8, "Two arrivals chose the same fallback spot")
			await _check_crowded_door(first,second)
	session.admitted = false
	if failures == 0:
		print("PASS indoor presence, separate arrival spots and departure in every public room")
	quit(failures)


func _arrival(zone: String, local: String, other: String, occupied := Vector3.INF) -> Vector3:
	session._name = local
	set_meta("room_destination",zone)
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	var player: CharacterBody3D = current_scene.player
	var at := player.global_position
	_check(session.zone == zone and session._network_zone(zone), zone + ": not bound for multiplayer")
	var pose := {"id":2,"alias":other,"zone":zone,"x":at.x,"y":at.y,"z":at.z,"yaw":0.0,"moving":false,"grounded":true}
	_check(SCHEMA.valid({"type":"world","zone":zone,"players":[pose],"presence":[]}), zone + ": browser rejected peer")
	pose.position = at
	var visitors := [pose]
	if occupied.is_finite():
		visitors.append(pose.merged({"id":3,"alias":"Ash","position":occupied},true))
	elif zone == "city_hall" and local == "Elm":
		# The first LAN update can arrive a couple of seconds after loading the room.
		for tick in 2 * Engine.physics_ticks_per_second:
			await physics_frame
	session._receive_local(visitors,[])
	for frame in 12:
		await physics_frame
	_check(session._ghosts.has(2) and session._ghosts[2].model.is_visible_in_tree(), zone + ": missing visitor")
	_check(player.is_on_floor() and player.global_position.distance_to(at) >= .8, zone + ": entrance still occupied")
	var landed := player.global_position
	if occupied.is_finite():
		_check(landed.distance_to(occupied) >= .8, "Arrival landed on a waiting player")
	session._receive_local([],[])
	await process_frame
	await process_frame
	_check(session._ghosts.is_empty(), zone + ": visitor remained after leaving")
	return landed


func _check_crowded_door(first: Vector3, second: Vector3) -> void:
	var player: CharacterBody3D = current_scene.player
	var start: Vector3 = current_scene.room.spawn_position()
	var visitor := {"id":2,"alias":"Ash","zone":"city_hall","position":start,"yaw":0.0,"grounded":true,"moving":false}
	player.global_position = start
	session.space_room_arrival()
	session._receive_local([visitor,visitor.merged({"id":3,"alias":"Elm","position":first},true),
			visitor.merged({"id":4,"alias":"Birch","position":second},true)],[])
	for frame in 6:
		await physics_frame
	for row: Dictionary in session.rows.values():
		_check(player.global_position.distance_to(row.position) >= .8, "Chose an occupied spot")
	session._receive_local([],[])
	# When every alternate is assigned, the last arrival can keep the doorway.
	var arrivals := []
	for alias in ["Ash","Birch","Cedar","Elm","Fir","Maple"]:
		arrivals.append(visitor.merged({"id":arrivals.size()+2,"alias":alias},true))
	player.global_position = start
	session.space_room_arrival()
	session._receive_local(arrivals,[])
	for frame in 6:
		await physics_frame
	_check(player.global_position.distance_to(start) < .1, "Reused a spot assigned to an earlier arrival")
	session._receive_local([],[])
	player.global_position = start
	session.space_room_arrival()
	player.held["up"] = true
	for frame in 3:
		await physics_frame
	player.held.clear()
	var walked_to := player.global_position
	session._receive_local([visitor],[])
	for frame in 6:
		await physics_frame
	session._receive_local([],[])
	_check(walked_to.distance_to(start) > .1 and player.global_position.distance_to(walked_to) < .1,
		"Late arrival data moved a player who had already walked away")
