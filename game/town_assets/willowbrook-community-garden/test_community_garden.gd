extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const FILE := "user://garden-proof.cfg"
var fails := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		fails += 1
		push_error(message)

func frames(count: int) -> void:
	for i in count:
		await physics_frame

func press_interact() -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_E
		event.pressed = down
		root.push_input(event,true)

func run() -> void:
	if not OS.get_user_data_dir().contains("willowbrook-garden-preview-"):
		quit(1)
		return
	set_meta("willowbrook_save_override",FILE)
	set_meta("garden_start_here",true)
	if change_scene_to_file("res://game/town.tscn") != OK:
		quit(1)
		return
	await scene_changed
	await frames(12)
	var town := current_scene
	var area := town.get_node("TownLayout/TownScenery/NurseryAndGarden")
	var art := area.get_node_or_null("CommunityGarden")
	check(art != null and art.find_children("*","MeshInstance3D",true,false).size() == 6, "All six garden art groups are present")
	check(area.get_node("Sign_CommunityGarden/Label3D1").is_visible_in_tree(), "Garden sign visible in native town")
	check(town.player.position.distance_to(Vector3(20,.04,43)) < .35, "Preview starts at the garden entrance")
	check(not town.profile.starter_eligible(), "Garden preview is not pre-completed")
	var space: PhysicsDirectSpaceState3D = town.get_world_3d().direct_space_state
	for i in 2:
		var body := area.get_node("RaisedGardenBed_%d/SolidBody" % i)
		var start := Vector3(17+6*i,1.8,49)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*2))
		check(hit.get("collider") == body, "Both cedar beds retain their solid collisions")
		var from_edge := Vector3(20,.16,47+4*i)
		var to_bed := Vector3(17+6*i,.16,47+4*i)
		var side := space.intersect_ray(PhysicsRayQueryParameters3D.create(from_edge,to_bed))
		check(side.get("collider") == body, "The original watering approaches lead to the corresponding bed")
	for z in [44,46,47,49,51,52]:
		var center := Vector3(20,.17,z)
		var aisle := space.intersect_ray(PhysicsRayQueryParameters3D.create(center-Vector3.RIGHT*.7,center+Vector3.RIGHT*.7))
		check(aisle.is_empty(), "Central walking aisle is open at z=%d" % z)
	if DisplayServer.get_name() != "headless":
		var camera := Camera3D.new()
		town.add_child(camera)
		camera.fov = 55
		camera.global_position = Vector3(25.5,7.4,39.4)
		camera.look_at(Vector3(19.9,.65,48.3))
		camera.make_current()
		await frames(12)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("user://community-garden-town.png") == OK, "Saved actual Town render")
		print("GARDEN_CAPTURE=",ProjectSettings.globalize_path("user://community-garden-town.png"))
		town.camera.make_current()
		camera.queue_free()
	var places := [Vector3(18.5,.04,47),Vector3(21.5,.04,51)]
	var before: int = town.profile.get_stars()
	for i in 2:
		town.player.global_position = places[i]
		town.player.velocity = Vector3.ZERO
		await frames(5)
		check(town._interaction_text().to_lower().contains("water"), "Town offers watering at original spot %d" % i)
		press_interact()
		await frames(4)
		var pending: Dictionary = town.profile.snapshot().starter.run
		check(pending.get("name") == "garden" and pending.get("step") == i and pending.has("started"), "Public interaction starts watering step %d" % i)
		if pending.has("started"):
			town.profile.advance("town", places[i],float(pending.started)+2.1)
	check(town.profile.get_stars() == before+2, "Watering the two beds awards the same two Stars")
	var loaded := PROFILE.new(FILE)
	check(loaded.get_stars() == before+2 and loaded.snapshot().starter.completed.has("garden"),"Watering completion and Stars reload from disk")
	check(not loaded.starter_eligible(), "Watering alone does not remove the other starter requirement")
	if fails == 0:
		print("PASS Community Garden: original two-step watering, solid beds, open aisle, persistent two-Star payout, and unchanged hiring gate.")
	quit(fails)
