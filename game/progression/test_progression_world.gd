extends SceneTree
const TOWN = preload("res://game/town_layout.gd")
const MOWING := preload("res://game/park/test_mowing_preview.gd")
var current: Node3D
const PARK_BIN := "TownLayout/TownScenery/VillageGreen/RecyclingBin"

func _initialize() -> void:
	call_deferred("_run")

func require(guard: bool, message: String) -> bool:
	if not guard:
		push_error(message)
		quit(1)
	return guard

func _run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	current = current_scene
	if not require(current.profile != null and current.town_progress != null,"Town didn't initialize the profile/Job Board"): return
	if not await _check_recycling_bin(): return
	var profile: RefCounted = current.profile
	if not await _door("city_hall"): return
	if not require(is_same(current.profile,profile),"City Hall lost the persistent profile"): return
	current.player.position = Vector3(0,.04,-2.95)
	for i in 20: await physics_frame
	if not require(current._interaction_text()=="Talk to the Mayor","Mayor action missing at City Hall"): return
	current._interact()
	var hire := _find_button(current.room.fields,"Apply for park mowing")
	if not require(hire!=null and not hire.disabled,"Park application missing"): return
	hire.pressed.emit()
	if not require(profile.memberships().has("park") and profile.get_stars()==0 and not profile.starter_activities_completed(),"Mayor did not hire the fresh player for free before the optional errands"): return
	current.room.close_modal()
	current.go_to_town()
	await scene_changed
	current = current_scene
	if not _task("town",Vector3(11,0,-24)) or not _task("town",Vector3(20,0,-27)): return
	var garden: Node3D = current.town_progress.garden
	current.player.position = garden.STAND + Vector3.UP*.04
	for i in 16: await physics_frame
	if not require(current._interaction_text()=="Pick up watering can","Garden needs the watering can"): return
	current._interact()
	if not require(garden.carried,"The garden did not hand over the can"): return
	if not _task("town",Vector3(18.5,0,47)) or not _task("town",Vector3(21.5,0,51)): return
	if not require(profile.get_stars()==3 and profile.starter_activities_completed(),"The optional park and garden activities still pay 3 Stars combined"): return

	if not require(await MOWING.complete_shift(current) and profile.get_stars()==11,"Entry mowing shift should pay 8 stars"): return

	if not await _door("library"): return
	current.player.position = Vector3(0,.04,1.2)
	if not require(current._interaction_text()=="Talk to the librarian","Librarian UI not reachable"): return
	current._interact()
	var ui: Node3D = current.room
	if not require(ui.is_modal_open(),"Pressing E did not open Classes dialog"): return
	# Credit test wallet only, then exercise the actual Classes UI for all tiers.
	var costs := [50,120,200]
	var rewards := [10,13,15]
	for i in range(3):
		var cost: int = costs[i]
		profile.change_stars(cost)
		ui.course_index = ui.JOBS.find("park")
		ui._library_menu(false)
		var button := _find_button(ui.fields,"Pay remaining %d stars" % cost)
		if not require(button != null and not button.disabled,"Tier %d pay button unavailable" % (i+1)): return
		button.pressed.emit()
		if not require(profile.get_stars() == 11 and profile.work_reward("park") == rewards[i] and profile.work_reward("vet") == 3,"Tier %d tuition/pay was not applied just to this job" % (i+1)): return
	ui.close_modal()
	current.go_to_town()
	await scene_changed
	current = current_scene
	if not require(is_same(current.profile,profile) and profile.get_stars()==11,"Tuition or travel changed the wallet"): return
	if not require(await MOWING.complete_shift(current) and profile.get_stars()==26,"Top-tier mowing should pay 15 stars"): return
	print("PASS: shared town profile, starter routes, City Hall hiring, Library tuition and four-lawn mowing payouts")
	quit()

func _check_recycling_bin() -> bool:
	var bin := current.get_node_or_null(PARK_BIN) as Node3D
	if not require(bin != null and bin.is_visible_in_tree(), "Recycling bin must be present before a shift"): return false
	var bench := bin.get_parent().get_node("Bench_22_28") as Node3D
	if not require(bin.global_position.distance_to(bench.global_position) < 2.1, "Recycling bin belongs beside the bench"): return false
	await physics_frame
	var spot := bin.get_node("DropOffSpot") as Marker3D
	var space := bin.get_world_3d().direct_space_state
	var start := bin.global_position + Vector3.UP
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start-Vector3.UP*.9))
	if not require(hit.get("collider") == bin.get_node("SolidBody"), "Recycling bin should be solid"): return false
	start = spot.global_position + Vector3.UP
	hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(start, start-Vector3.UP*1.2))
	return require(hit.get("collider") != bin.get_node("SolidBody") and not hit.is_empty(), "The drop-off approach must have ground and be outside the bin")


func _find_button(node: Node, caption: String) -> Button:
	for candidate in node.get_children():
		if candidate is Button and candidate.text == caption: return candidate
		var nested := _find_button(candidate,caption)
		if nested != null: return nested
	return null

func _door(zone: String) -> bool:
	var entrance: Vector3 = TOWN.BUSINESS_DOORS[zone]
	var side := -1.0 if zone in ["store","cafe"] else 1.0
	current.player.position = entrance + Vector3(0,.04,side*1.3)
	if not require(current._interaction_text().begins_with("Enter"),"Can't enter "+zone): return false
	current._interact()
	if not require(current.changing,"E wasn't routed to "+zone): return false
	await scene_changed
	current = current_scene
	return require(current.current_zone_id()==zone,"Wrong room for "+zone)

func _task(zone: String, pos: Vector3) -> bool:
	current.player.position = pos+Vector3.UP*.04
	if zone == "town" and pos == Vector3(20,0,-27):
		var marker: Dictionary = current.profile.current_marker("town")
		var bin := current.get_node(PARK_BIN) as Node3D
		var at := (bin.get_node("DropOffSpot") as Marker3D).global_position
		var target: Vector3 = marker.get("position", Vector3.INF)
		if not require(Vector2(target.x,target.z).is_equal_approx(Vector2(at.x,at.z)), "Park cleanup must point to the permanent bin"): return false
		current.town_progress._sync_marker()
		if not require(current.town_progress._marker_label.is_visible_in_tree() and not current.town_progress._marker_ring.visible and not current.town_progress._park_props.has("recycling"), "Show just the prompt at the permanent bin"): return false
	elif zone == "town" and pos in [Vector3(11,0,-24),Vector3(12,0,-22),Vector3(20,0,-22)]:
		current.town_progress._sync_marker()
		var expected := "cup" if pos.x == 20.0 else "paper"
		var prop: Node3D = current.town_progress._park_props.get(expected)
		if not require(prop != null and prop.is_visible_in_tree() and not current.town_progress._marker_ring.visible and prop.get_child(0).scene_file_path.contains("willowbrook-cleanup"), "Ground litter must use the authored prop"): return false
	if not require(not current._interaction_text().is_empty(),"Task prompt missing at %s %s" % [zone,pos]): return false
	current._interact()
	# Real action passes wall time to service; advance explicitly to avoid sleeping for each task.
	var now := Time.get_unix_time_from_system()+3.0
	var r: Dictionary = current.profile.advance(zone,current.player.position,now)
	return require(r.get("ok",false),"No task timer completed at %s %s" % [zone,pos])
