extends SceneTree
const TOWN := preload("res://game/town_layout.gd")
const ISLAND := preload("res://game/beach_layout.gd")
const LANDING := preload("res://game/ferry_landing.gd")
const TOWN_SCENE := "res://game/town.tscn"
const ISLAND_SCENE := "res://game/beach.tscn"
var failed := false


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, detail: String) -> bool:
	if not condition and not failed:
		failed = true
		push_error(detail)
		quit(1)
	return condition


func _terrain(scene: Node3D, at: Vector3) -> Dictionary:
	var space := scene.get_world_3d().direct_space_state
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1))


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e,true)


func _sample_approach(scene, place: LANDING, label: String) -> void:
	for z: float in [-2.30,-1.70,-.6,.31,.65,1.3,2.0,LANDING.RAMP_Z,3.49]:
		for x: float in [-2.18,0.0,1.98]:
			scene.player.global_position = place.to_global(Vector3(x,.079,z))
			_check(scene._interaction_text()==label,"Prompt missing on the signed approach at %s: %s" % [Vector2(x,z),scene._interaction_text()])
	var far := place.to_global(Vector3(0,.04,-4.10))
	scene.player.global_position = far
	_check(not scene._near_ferry(),"Ferry can be activated before reaching the marked pier")
	scene.player.global_position = place.to_global(Vector3(0,1.55,1.2))
	_check(not scene._near_ferry(),"Ferry can be activated from above the pier")
	scene.player.global_position = place.to_global(Vector3(3.72,-.30,LANDING.RAMP_Z))
	_check(not scene._near_ferry(),"Ferry can be activated from water")
	scene.player.global_position = place.to_global(Vector3(0,.08,.65))
	scene._refresh_prompt()
	_check(scene.enter_button.visible and not scene.changing,"Approaching the ferry should show the action without automatically traveling")


func _walk_ramp(scene, place: LANDING) -> void:
	scene.player.global_position = place.to_global(Vector3(1.62,.12,LANDING.RAMP_Z))
	scene.player.rotation.y = 0.0
	scene.player.velocity = Vector3.ZERO
	scene.player.held["right"] = true
	for _frame in range(26):
		await physics_frame
	scene.player.held.clear()
	var at := place.to_local(scene.player.global_position)
	_check(at.x > 2.77 and at.x < 3.25 and at.y > .34,"Movement should reach the elevated gangway lip without entering water: %s" % at)
	_check(scene._near_ferry(),"Prompt must remain available on physical gangway")


func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file(TOWN_SCENE)
	await scene_changed
	await physics_frame
	await physics_frame
	var town := current_scene
	var dock: LANDING = town._ferry_landing()
	_check(dock != null,"Town landing missing")
	_check(town.has_node("TownLayout/TownScenery/Waterfront/TownBayWater") and not town.has_node("TownLayout/OpenBeachGate"),"Old gate is still present or no water was added")
	_check(_terrain(town,Vector3(-24,0,65)).is_empty(),"Town floor stretches over the bay")
	_check(not _terrain(town,Vector3(-5,0,61)).is_empty(),"Town ferry pier is not solid")
	_check(town._interaction_text() != "Ferry to Island","Ferry prompt visible from Town spawn")
	await _sample_approach(town,dock,"Ferry to Island")
	await _walk_ramp(town,dock)
	_key(KEY_E)
	town._interact()
	if not _check(town.changing and town.player.movement_locked,"Keyboard boarding/repeat lock missing"): return
	if not _check(await _check_ride(town),"Town boarding, visible departure and late card did not complete"): return
	await scene_changed
	await physics_frame
	await physics_frame
	var island := current_scene
	_check(island.scene_file_path == ISLAND_SCENE and island.current_zone_id() == "beach","Island changed its multiplayer scene identity")
	_check(island.player.position.distance_to(ISLAND.SPAWN) < .25 and not _terrain(island,ISLAND.SPAWN).is_empty(),"Arrival didn't use safe Island landing")
	_check(_terrain(island,Vector3(22,0,46)).is_empty(),"Island terrain stretches past the visible shore")
	_check(island.fishing_ui != null and island.fishing_ui.wave_audio.playing,"Existing fishing or island waves missing")
	for pair: Array in [[Vector3(2.8,0,2),"rod"],[Vector3(0,0,-17),"fishing pier"],[Vector3(32,0,-7),"charter dock"],[Vector3(-19,0,28.5),"shop"],[Vector3(-46.05,0,3.5),"slide"]]:
		_check(not _terrain(island,pair[0]).is_empty(),"Missing floor for "+pair[1])
		island.player.position = pair[0]
		_check(not island._near_ferry(),"Ferry overlaps existing "+pair[1]+" interaction")
	var island_dock: LANDING = island._ferry_landing()
	await _sample_approach(island,island_dock,"Ferry to Town")
	await _walk_ramp(island,island_dock)
	island.enter_button.pressed.emit()
	if not _check(island.changing,"Existing touch interaction button didn't board the ferry"): return
	if not _check(await _check_ride(island),"Island boarding, visible departure and late card did not complete"): return
	await scene_changed
	var returned := current_scene
	_check(returned.scene_file_path == TOWN_SCENE and returned.player.position.distance_to(TOWN.BEACH_RETURN) < .25,"Return arrival didn't use safe Town landing")
	returned.player.position = TOWN.BEACH_DOOR + Vector3(0,.04,.65)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_X
	pad.pressed = true
	root.push_input(pad,true)
	_check(returned.changing,"Existing controller X didn't board the ferry")
	if not failed:
		print("PASS: no-dead-strip routes, physical gangways, independent fishing interactions, keyboard/touch/controller boarding, stow before sail, and safe round trip.")
		quit()


func _check_ride(origin) -> bool:
	var landing: LANDING = origin.ferry_crossing.landing
	if landing == null:
		return false
	var boat := landing.get_node("WillowbrookShuttle") as Node3D
	var ramp := landing.get_node("BoardingGangway") as Node3D
	_check(boat.has_node("ShuttleArt") and boat.find_child("*Ramp*",true,false)==null and boat.find_child("PortGate",true,false)==null,"Boat must have a fixed lip, not a second ramp")
	_check(ramp.get_parent()==landing and is_equal_approx(ramp.rotation.z,landing.open_angle()),"One gangway, attached to the dock")
	_check(landing.to_global(LANDING.RAMP_END).distance_to(landing.deck_entry_position())<.04,"Gangway must meet the fixed deck lip flush")
	var start_z := boat.position.z
	var start_player: Vector3 = origin.player.global_position
	var saw_walk := false
	var saw_deck := false
	var saw_fold := false
	var saw_carried := false
	for _frame in range(390):
		await process_frame
		if not is_instance_valid(origin) or current_scene != origin:
			return false
		var moved := boat.position.z-start_z
		var on_deck: bool = origin.ferry_crossing.segment == origin.ferry_crossing.points.size()
		if not on_deck:
			_check(moved < .002 and not is_instance_valid(origin.ferry_crossing.card),"Boat departed or card covered player before boarding")
			saw_walk = saw_walk or (origin.arena_avatar.visible and origin.arena_animation.current_animation=="walk" and origin.ferry_crossing.foot.distance_to(start_player) > .08)
		elif moved < .001:
			saw_deck = saw_deck or (saw_walk and origin.arena_avatar.visible and origin.arena_avatar.global_position.distance_to(landing.deck_position()) < .28)
			saw_fold = saw_fold or ramp.rotation.z >= LANDING.FOLDED_ANGLE-.001
		else:
			_check(ramp.rotation.z >= LANDING.FOLDED_ANGLE-.001,"Hull moved before the dock gangway cleared")
			saw_carried = saw_carried or (saw_deck and saw_fold and moved > 1.30 and origin.arena_avatar.visible and origin.arena_avatar.global_position.distance_to(landing.deck_position()) < .28)
		_check(origin.player.global_position.distance_to(start_player)<.006,"Network player moved during cinematic")
		if is_instance_valid(origin.ferry_crossing.card):
			_check(on_deck and moved > 4.0,"Sailing card hid the rider too early")
			return saw_walk and saw_deck and saw_fold and saw_carried
	return false
