extends SceneTree
## Isolated offline playtest; never touches the normal profile.
const PROFILE := preload("res://game/progression/profile.gd")
const VIEW := preload("res://game/progression/delivery_presentation.gd")

var _file := ""

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var test := OS.get_environment("WB_VERIFY_DELIVERY") == "1"

	if test: _file = "user://delivery-verify-%d.cfg" % OS.get_process_id()
	var profile := PROFILE.new(_file)
	var seed_state: Dictionary = profile.snapshot()
	seed_state.memberships = ["delivery"]
	seed_state.classes["delivery"] = {"tier":1,"paid":0}
	seed_state.stars = 12
	if not _check(profile.commit(seed_state),"Could not seed a disposable profile"): return
	for trial in range(250):
		profile._rng.seed = trial
		if profile._rng.randi_range(0,11) == 0:
			profile._rng.seed = trial
			break
	set_meta("willowbrook_save_override",_file)
	if test: create_timer(7.0).timeout.connect(func(): _check(false,"Delivery test timed out"))
	set_meta("willowbrook_profile",profile)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed

	var map: Node3D = current_scene
	var town_layout: Node3D = map.get_node("TownLayout")
	var door: Vector3 = town_layout.get_script().get_script_constant_map().BUSINESS_DOORS.store
	map.player.global_position = door+Vector3(0,.04,-1.9)
	map.look_yaw = PI
	map.player.rotation.y = PI
	if not test: return
	await _frames(12)
	if not _check(map._interaction_text().contains("General Store"),"Town did not offer the real Store door"): return

	map._interact()
	await scene_changed

	map = current_scene
	if not _check(map.room_id=="store","Did not walk into the actual store scene"): return
	map.player.global_position = Vector3(-3,.04,2.6)
	await _frames(12)

	map._interact()
	if not _check(profile.delivery_visual_state().stage=="pickup","Existing Start Delivery interaction failed"): return
	await _frames(2)
	var view: Node3D = map.delivery_presentation
	if not _check(is_instance_valid(view._station) and view._station.get_node("DeliveryParcel").visible,"Parcel did not appear at the pickup station"): return

	map._interact()
	if not _check(profile.delivery_visual_state().destination=="library","Existing pickup did not choose the Library fixture"): return
	var before: int = profile.get_stars()
	await _frames(6)
	if not _check(view._pickup_time > 0.0 and view.parcel.visible and not view._station.get_node("DeliveryParcel").visible,"Pickup did not move the visible parcel from the station into the player's arms"): return
	await _frames(28)
	if not _check(view._arms.size()==2 and view._arms[0]>=0 and view._arms[1]>=0,"Player rig did not enter the carry pose"): return
	map.player.global_position = Vector3(0,.04,6.5)
	await _frames(8)

	map._interact()
	await scene_changed

	map = current_scene
	await _frames(12)
	view = map.delivery_presentation
	if not _check(view.parcel.visible and is_instance_valid(view.recipient),"Parcel or recipient did not survive the Store-to-Town transition"): return
	var reloaded := PROFILE.new(_file)
	if not _check(reloaded.delivery_visual_state().destination=="library","Reload did not preserve the held parcel"): return
	var refused: Dictionary = profile.perform("town",map.player.position,-1.0,true)
	if not _check(not refused.get("ok",false) and profile.get_stars()==before and view.parcel.visible,"An out-of-range handoff changed the parcel or payout"): return
	map.player.global_position = Vector3(-16,.04,-16.65)
	await _frames(12)
	if not _check(map._interaction_text()=="Hand parcel to the librarian","Library interaction did not use the new handoff prompt"): return

	map._interact()
	await _frames(7)
	if not _check(profile.get_stars()==before+5 and view._handoff_time > 0 and view.parcel.visible,"Confirmed handoff did not animate with the original trained payout"): return
	var in_flight: Vector3 = view.parcel.global_position
	await _frames(22)
	if not _check(view.parcel.global_position.distance_to(in_flight)>.10,"Handoff did not visibly move the parcel"): return
	await _frames(36)
	if not _check(not view.parcel.visible and not is_instance_valid(view.recipient),"Completed handoff left duplicate parcel or NPC"): return

	map._interact()
	if not _check(profile.get_stars()==before+5 and PROFILE.new(_file).get_stars()==before+5,"Payout duplicated or did not persist"): return
	var online := {"current":{"job":"delivery","kind":"delivery","zone":"store"}}
	if not _check(VIEW.account_stage(online)=="pickup","Confirmed account pickup projection did not match the store"): return
	online.current.merge({"zone":"town","x":-16,"z":-17},true)
	if not _check(VIEW.account_stage(online)=="library" and VIEW.account_stage({"current":null})=="","Confirmed account carry projection failed"): return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(_file))
	print("PASS physical delivery: real Store pickup, avatar carry, Town transition, Library handoff, range check, saved five-Star trained payout and no double pay.")
	quit()

func _frames(count: int) -> void:
	for i in count: await physics_frame

func _check(ok: bool, reason: String) -> bool:
	if not ok:
		push_error(reason)
		quit(1)
	return ok
