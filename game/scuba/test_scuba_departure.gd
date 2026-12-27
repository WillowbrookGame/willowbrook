extends SceneTree
## Exercise both exits from the crossing without a browser session or real save.
const TRIP := preload("res://game/scuba/departure.gd")
var failed := false

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	var shop := current_scene
	shop.player.position = Vector3(-1.5,.04,0)
	shop._interact()
	shop.room._start_trip()
	var trip: TRIP = shop.room._trip
	_check(root.disable_3d and not trip._viewport.disable_3d,"Only the boat world should draw")
	var first: Node3D = trip._boat.get_node("Passenger")
	_check(first.get_meta("avatar_id")==shop.arena_avatar.get_meta("avatar_id"),"Passenger must match the Dive Shop player")
	_check(first.scene_file_path.ends_with("-dive.glb"),"The first crossing should start in a wetsuit")
	_check(not trip._skip.visible, "Early skip while the reef is unavailable")
	trip._prepare_reef(true)
	_check(trip._parts.size()==1 and trip._ready_scene==null and not trip._skip.visible,"First load step leaves the crossing cancellable")
	trip._back.pressed.emit()
	_check(not root.disable_3d,"Cancel restores the shop immediately")
	await process_frame
	_check(shop.room._trip == null and not shop.zone_modal and not has_meta("scuba_arrival") and not has_meta("scuba_avatar"), "Cancel did not restore the shop")
	shop._apply_player_avatar("female-c")
	TRIP.AVATARS.WARDROBE.apply(shop.arena_avatar,"53331",false)
	shop._interact()
	shop.room._start_trip()
	trip = shop.room._trip
	var rider: Node3D = trip._boat.get_node("Passenger")
	var suit := rider.scene_file_path
	_check(rider.get_meta("avatar_id")=="female-c" and suit==shop.arena_avatar.scene_file_path.get_basename()+"-dive.glb","New trip must use the selected character's wetsuit")
	_check(not rider.has_meta("style") and shop.arena_avatar.get_meta("style")=="53331","Suit should leave the shop outfit intact")
	_check(TRIP.AVATARS.animator(rider).current_animation=="idle","Passenger should stand on deck")
	trip._fail()
	_check(trip._retry.visible and not trip._skip.visible, "Failure should allow retry")
	trip._retry.pressed.emit()
	for part in TRIP.REEF_PARTS:
		trip._prepare_reef(true)
		_check(trip._parts.back()!=null and not trip._skip.visible,"Load "+part+" before offering Dive now")
	for i in 180:
		await process_frame
		if trip._skip.visible: break
	_check(trip._skip.visible and trip._ready_scene != null, "Retry did not enable diving")
	_check(trip._parts.is_empty(),"The loaded scene takes ownership of the warmed resources")
	_check(trip._boat.get_node("Passenger")==rider,"Retry should keep the passenger on deck")
	for screen in [Vector2i(360,640),Vector2i(640,360),Vector2i(1024,768)]:
		root.size = screen
		await process_frame
		for button in [trip._back,trip._skip]:
			_check(root.get_visible_rect().encloses(button.get_global_rect()), "Boat control outside viewport")
	trip._skip.pressed.emit()
	for i in 150:
		if current_scene != shop: break
		await process_frame
	_check(current_scene != shop, "Dive now did not shorten the crossing")
	if current_scene == null: await scene_changed
	_check(current_scene.scene_file_path == TRIP.REEF and not has_meta("scuba_arrival"), "Missing reef or stale transition")
	_check(current_scene.avatar.get_meta("avatar_id")=="female-c" and not has_meta("scuba_avatar"),"Passenger should become the same diver")
	_check(not root.disable_3d,"Arrival restores the reef")
	_check(current_scene.avatar.scene_file_path==suit,"Keep the same wetsuit in the water")
	unload_current_scene()
	# Fixed-fps tests can exit before the mixer releases the reef's audio.
	var release_at:=Time.get_ticks_msec()+200
	while Time.get_ticks_msec()<release_at:
		if DisplayServer.get_name()=="headless": OS.delay_msec(10)
		await process_frame
	if not failed:
		print("PASS outbound wetsuit, standing pose, shop outfit, cancel, retry and early dive")
	quit(1 if failed else 0)
