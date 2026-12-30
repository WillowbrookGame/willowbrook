extends SceneTree
## Run with --headless --script res://game/test_town_stream.gd -- --town-stream
const LAYOUT := preload("res://game/town_layout.gd")
const STREAM := preload("res://game/town_stream.gd")
var failures := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func run() -> void:
	var layout := LAYOUT.new()
	root.add_child(layout)
	var stream := layout.get_node_or_null("TownStream") as STREAM
	if not stream:
		push_error("Missing TownStream. Pass -- --town-stream and check the roof and distance caches.")
		quit(1)
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	stream.set_process(false)
	await process_frame
	await process_frame
	var physics := layout.find_children("*","CollisionObject3D",true,false)
	var skyline := preload("res://game/town_skyline.gd").new()
	var shops := layout.scenery.get_node("ShopsAndLots")
	var quay := layout.get_node("FerryLanding")
	quay.hide()
	skyline.update(layout,true,-130.)
	if layout.has_meta("walk_library"):
		check(skyline.proxy!=null and not shops.visible, "Use the western skyline")
		check(layout.scenery.get_node("StarterHomes").visible, "Keep homes and paint live")
		check(layout.find_children("*","CollisionObject3D",true,false)==physics, "Keep original collision")
		skyline.update(layout,true,-122.)
		check(not shops.visible, "Hold skyline in the transition band")
		skyline.update(layout,true,-115.)
		check(shops.visible and not quay.visible, "Restore only previously visible groups")
		skyline.update(layout,true,-122.)
		check(shops.visible, "Keep original scenery in the transition band")
		skyline.update(layout,true,-170.)
		skyline.update(layout,false,-170.)
		check(shops.visible and not skyline.proxy.visible, "Restore after leaving the route")
	else:
		check(shops.visible and not skyline.proxy, "Keep full scenery without the walk-in Library")
	quay.show()
	var ocean := preload("res://game/town_skyline.gd").new()
	var waterfront := layout.scenery.get_node("Waterfront")
	var roads := layout.scenery.get_node("Roads")
	var birds := layout.scenery.get_node("TownBirds")
	birds.hide()
	var streets := Node3D.new()
	root.add_child(streets)
	var inactive := Node3D.new()
	streets.add_child(inactive)
	inactive.hide()
	for turn in 3:
		streets.visible = turn != 1
		var residential := streets if turn != 2 else null
		ocean.show_ocean(layout, residential)
		ocean.show_ocean(layout, residential)
		if layout.has_meta("walk_library"):
			check(ocean.proxy and ocean.proxy.visible and not shops.visible and not roads.visible, "Use the ocean skyline")
			check(streets.visible == (turn == 2), "Hide only connected residential streets at sea")
			check(waterfront.visible and quay.visible and layout.scenery.get_node("StarterHomes").visible, "Keep bay, ferry and homes live")
			check(layout.find_children("*","CollisionObject3D",true,false)==physics, "Preserve physics from the sea")
		else:
			check(shops.visible and not ocean.proxy, "Ocean fallback without Library")
			check(streets.visible == (turn != 1), "Keep residential visibility on fallback")
		ocean.restore()
		check(streets.visible == (turn != 1) and not inactive.visible, "Restore residential visibility without revealing inactive streets")
		check(shops.visible and roads.visible and not birds.visible, "Restore only visible inland groups")
	streets.free()
	birds.show()
	var visited := {}
	var first_count := -1
	for lap in 2:
		for target in stream.sites:
			camera.position = target.center
			for step in stream.sites.size()+1:
				var before := stream.loads
				stream._process(0)
				check(stream.loads-before <= 1, "Too many loads in a frame")
				if stream.previous == camera.position: break
			await process_frame
			check(target.detailed, "Missing detail at " + str(target.center))
			if target.near:
				visited[target.slot] = true
				check(target.near.scene_file_path == target.slot.model_path, "Wrong model")
				var bounds := target.far.global_transform * target.far.get_aabb()
				for part: MeshInstance3D in target.near.find_children("*","MeshInstance3D",true,false):
					var tolerance := bounds.grow(.05)
					for point in part.global_transform * part.mesh.get_faces():
						if not tolerance.has_point(point):
							check(false, "Silhouette mismatch " + target.slot.model_path)
							break
			for site in stream.sites:
				check(site.far.visible != site.detailed, "Expected exactly one view")
				if site.slot:
					check(is_instance_valid(site.near) == site.detailed, "Orphaned model")
				for piece in site.pieces:
					check(piece.visible == site.detailed, "Trim visibility")
		camera.position = Vector3(0, 20, 200)
		for step in stream.sites.size()+1: stream._process(0)
		await process_frame
		await process_frame
		check(stream.loads == stream.releases, "Unbalanced releases")
		check(layout.find_children("*","CollisionObject3D",true,false) == physics, "Physics changed")
		var count := layout.find_children("*","MeshInstance3D",true,false).size()
		if lap == 0: first_count = count
		check(count == first_count, "Growing mesh count")
	var expected := 51 if "--library-stream" in OS.get_cmdline_user_args() else 52
	check(visited.size() == expected, "Check all streamed placements")
	var registered := stream.sites.size()
	for tier in ["family", "cottage", "family", "starter"]:
		layout.set_home_exteriors([{"plot":0,"variant":tier,"paint":"sage"}])
		var shell := layout.home_facade(0)
		var siding := shell.find_child("HousePaint", true, false) as MeshInstance3D
		check(siding.visible and siding.get_surface_override_material(0)!=null, "Live painted siding")
		check(stream.sites.size() == registered + (0 if tier=="starter" else 1), "Release retired trim")
		var model := shell.get_child(0)
		var door := model.get_node("FrontDoor") as MeshInstance3D
		var shape := shell.get_node("HouseWalls").get_child(0)
		for near in [true,false,true]:
			camera.position = layout.HOME_DOORS[0] if near else Vector3(0,20,200)
			for step in stream.sites.size()+1: stream._process(0)
			check(door.visible==near, "Switch original door with the facade")
			check(siding.visible and shape==shell.get_node("HouseWalls").get_child(0), "Keep paint and collision")
			await process_frame
	camera.position = Vector3(0,20,200)
	for step in stream.sites.size()+1: stream._process(0)
	check(stream.loads == stream.releases, "Balanced after facade changes")
	if not failures: print("PASS Town stream sites ", stream.sites.size(), " loads ", stream.loads, " releases ", stream.releases)
	layout.free()
	camera.free()
	quit(failures)
