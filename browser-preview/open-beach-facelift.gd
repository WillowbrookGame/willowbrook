extends SceneTree
const BEACH := preload("res://game/beach_layout.gd")
const PROMENADE := preload("res://game/beach_art/island_promenade/island_promenade.gd")

const DIVE_ART := preload("res://game/beach_art/island_dive_shop/island_dive_art.gd")

const SNACK_ART := preload("res://game/beach_art/marina_snacks/marina_snacks_art.gd")

const CHARTER_ART := preload("res://game/beach_art/deep_sea_charters/deep_sea_charter_art.gd")

const PIER_ART := preload("res://game/beach_art/finn_fishing_pier/finn_fishing_pier_art.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Beach-Facelift-"):
		push_error("Use the separate Beach facelift preview profile.")
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_separate_profile",true)
	var args := OS.get_cmdline_user_args()
	if "--beach-town" in args:
		change_scene_to_file("res://game/town.tscn")
		await scene_changed
		var town := current_scene
		town.player.global_position = Vector3(-5,.1,55.2)
		town.look_yaw = PI
		town.player.rotation.y = PI
		return
	change_scene_to_file("res://game/beach.tscn")
	await scene_changed
	var beach := current_scene
	var layout: Node3D = beach.beach_scenery
	var scenery := layout.get_node("IslandScenery") as Node3D
	if "--beach-probe" in args:
		await probe(scenery, layout, beach)
		return
	beach.player.global_position = Vector3(0,.055,36.4)
	beach.look_yaw = 0
	beach.player.rotation.y = 0
	if "--beach-dive" in args:
		beach.player.global_position = Vector3(-24.15,.055,14.25)
		beach.look_yaw = 0
		beach.player.rotation.y = 0
	if "--beach-snack" in args:
		beach.player.global_position = Vector3(-19,.055,24.7)
		beach.look_yaw = PI
		beach.player.rotation.y = PI
	if "--beach-charter" in args:
		beach.player.global_position = Vector3(29.7,.055,16.4)
		beach.look_yaw = 0
		beach.player.rotation.y = 0
	if "--beach-pier" in args:
		beach.player.global_position = Vector3(.0,.055,6.25)
		beach.look_yaw = 0
		beach.player.rotation.y = 0
	if "--beach-rod" in args:
		beach.player.global_position = Vector3(2.8,.055,3.0)
		beach.look_yaw = 0
		beach.player.rotation.y = 0
	if "--beach-capture" not in args:
		return
	for hud: CanvasLayer in beach.find_children("*","CanvasLayer",true,false): hud.hide()
	beach.player.hide()
	var camera := Camera3D.new()
	beach.add_child(camera)
	camera.make_current()
	if "--beach-rod" in args:
		var fin := scenery.get_node("FishingPier/FinnDisplay") as Node3D
		await frame(camera, fin.to_global(Vector3(-3.1,3.35,4.8)), fin.to_global(Vector3(1.35,1.05,.40)), 49, "beach-finn-rod-pier-view.png")
		await frame(camera, fin.to_global(Vector3(3.35,1.95,4.35)), fin.to_global(Vector3(1.72,1.50,.58)), 52, "beach-finn-rod-thumb-side.png")
		await frame(camera, fin.to_global(Vector3(4.4,2.46,-3.55)), fin.to_global(Vector3(1.26,1.30,.35)), 50, "beach-finn-rod-front-grip.png")
		await frame(camera, Vector3(5.3,1.8,5.2), Vector3(3.07,1.12,2.05), 45, "beach-spinning-rod-loaner.png")
		beach.player.show()
		beach.player.global_position = BEACH.POLE + Vector3.UP*.055
		beach._interact()
		beach.fishing_ui.tick(.02,true)
		beach.player.global_position = Vector3(.3,.55,-18.0)
		await physics_frame
		await physics_frame
		var at: Vector3 = beach.player.global_position
		await frame(camera, at+Vector3(3.4,2.15,-3.4), at+Vector3(-.10,1.35,-.55), 47, "beach-spinning-rod-held.png")
		quit(0)
		return
	if "--beach-pier" in args:
		await frame(camera, Vector3(9.6,6.1,8.6), Vector3(-.40,1.0,-10.5), 58, "beach-finn-pier-approach.png")
		await frame(camera, Vector3(-8.6,5.5,-37.0), Vector3(.35,1.2,-28.5), 60, "beach-finn-pier-platform.png")
		quit(0)
		return
	if "--beach-charter" in args:
		var dock := scenery.get_node("CharterDock") as Node3D
		await frame(camera, dock.to_global(Vector3(9.8,7.9,17.3)), dock.to_global(Vector3(-1.75,2.70,-.4)), 56, "beach-deep-sea-charters.png")
		await frame(camera, dock.to_global(Vector3(7.0,13.0,-26.7)), dock.to_global(Vector3(.0,2.0,-5.2)), 65, "beach-charter-dock.png")
		quit(0)
		return
	if "--beach-snack" in args:
		var kiosk := scenery.get_node("Shops/SnackKiosk") as Node3D
		await frame(camera, kiosk.to_global(Vector3(9.3,4.05,-11.0)), kiosk.to_global(Vector3(0,2.25,2.1)), 53, "beach-marina-snacks.png")
		await frame(camera, kiosk.to_global(Vector3(-2.6,2.2,-9.8)), kiosk.to_global(Vector3(0,2.25,1.5)), 53, "beach-marina-counter.png")
		quit(0)
		return
	if "--beach-dive" in args:
		var shop := scenery.get_node("Shops/DiveShop") as Node3D
		await frame(camera, shop.to_global(Vector3(9.8,5.4,12.0)), shop.to_global(Vector3(.65,2.25,1.35)), 51, "beach-dive-co.png")
		await frame(camera, shop.to_global(Vector3(-3.4,2.8,10.6)), shop.to_global(Vector3(.2,2.07,2.60)), 54, "beach-dive-co-entrance.png")
		quit(0)
		return
	var art := scenery.get_node("IslandPromenade") as Node3D
	var old_path := scenery.get_node("PathToFerry") as Node3D
	art.hide()
	old_path.show()
	var baseline := await frame(camera, Vector3(7.5,6.15,42.6), Vector3(-1.5,1.10,24.0), 60, "")
	art.show()
	old_path.hide()
	var final := await frame(camera, Vector3(7.5,6.15,42.6), Vector3(-1.5,1.10,24.0), 60, "beach-promenade-arrival.png")
	print("BEACH_RENDER baseline=",baseline," revised=",final)
	await frame(camera, Vector3(16.0,11.3,35.4), Vector3(0,0.6,17.5), 59, "beach-promenade-wayfinding.png")
	await frame(camera, Vector3(44,6.8,17.0), Vector3(30,1.0,6.0), 61, "beach-promenade-rentals.png")
	quit(0)

func frame(camera: Camera3D, eye: Vector3, look: Vector3, fov: float, file: String) -> Dictionary:
	camera.position = eye
	camera.look_at(look)
	camera.fov = fov
	for i in 12: await RenderingServer.frame_post_draw
	if not file.is_empty():
		var path := "user://"+file
		if root.get_texture().get_image().save_png(path)!=OK:
			push_error("Could not save "+path)
			quit(1)
			return {}
		print("CAPTURE ",ProjectSettings.globalize_path(path))
	return {"draws": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)}

func probe(scenery: Node3D, layout: Node3D, world: Node3D) -> void:
	await physics_frame
	await physics_frame
	var art := scenery.get_node_or_null("IslandPromenade") as Node3D
	var old_path := scenery.get_node("PathToFerry") as MeshInstance3D
	var routes := [
		Vector3(0,0,37.9),Vector3(0,0,30),Vector3(0,0,20),Vector3(0,0,4),
		Vector3(-12,0,20),Vector3(-43,0,20),Vector3(12,0,20),Vector3(32,0,14),
		Vector3(32,0,6), Vector3(0,0,41.5),Vector3(0,0,-8),
	]
	var fail := art == null or old_path.visible
	if fail:
		push_error("Promenade or replaced path is in the wrong state.")
		quit(1)
		return
	var shapes := art.find_children("*","CollisionShape3D",true,false)
	var bodies := art.find_children("*","CollisionObject3D",true,false)
	var lights := art.find_children("*","Light3D",true,false)
	var segments := art.find_children("*","MeshInstance3D",true,false)
	fail = not (shapes.is_empty() and bodies.is_empty() and lights.is_empty() and segments.size()==4)
	var tris := 0
	var palette: Material = segments[0].material_override if not segments.is_empty() else null
	for piece: MeshInstance3D in segments:
		fail = fail or piece.material_override != palette or piece.mesh.get_surface_count()!=1 or piece.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in piece.mesh.get_surface_count():
			tris += piece.mesh.surface_get_array_index_len(s)/3
	fail = fail or tris<100 or tris>9500
	var vanilla := BEACH.SCENERY.instantiate() as Node3D
	var base := signature(vanilla)
	var native := signature(scenery)
	vanilla.free()
	# Water, ramps, hidden original path and other art keep their authored position.
	fail = fail or native!=base or PROMENADE.install(scenery)!=art
	fail = fail or not layout.has_node("FerryLanding/WillowbrookShuttle") or not scenery.has_node("FishingPier/FinnDisplay/FishingLine")
	var space := scenery.get_world_3d().direct_space_state
	for p: Vector3 in routes:
		var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*1.7,p-Vector3.UP*.5,1)
		if space.intersect_ray(ray).is_empty():
			push_error("Promenade route hit no solid ground at %s" % p)
			fail = true
	if fail: push_error("Island promenade exceeds its visual budget or changed an authored gameplay node.")
	else: print("PASS island promenade: four static palette batches, %d triangles, 12 signs, no collision/lights, 11 walkable samples, unchanged activity scenery and route geometry." % tris)
	var dive_ok := dive_probe(world, scenery)
	var snack_ok := snack_probe(world, scenery)
	var charter_ok := charter_probe(world, scenery)
	var pier_ok := fishing_pier_probe(world, scenery)
	var rod_ok := rod_probe(world, scenery)
	quit(1 if fail or not dive_ok or not snack_ok or not charter_ok or not pier_ok or not rod_ok else 0)

func signature(scenery: Node3D) -> Dictionary:
	var result := {}
	for kind in ["CollisionShape3D","CollisionObject3D","Light3D","Marker3D"]:
		for node: Node3D in scenery.find_children("*",kind,true,false):
			result[str(scenery.get_path_to(node))] = node.transform
	for path in ["Shops/BeachSlide","Shops/DiveShop","Shops/SnackKiosk","LoungeAreas","MooredBoats","CharterDock","FerryPier"]:
		var landmark := scenery.get_node(path) as Node3D
		result[path] = landmark.transform
	return result


func dive_probe(world: Node3D, scenery: Node3D) -> bool:
	var lot := scenery.get_node("Shops/DiveShop") as Node3D
	var art := lot.get_node_or_null("IslandDiveCo") as Node3D
	if art == null or lot.get_node("dive-shop").visible or DIVE_ART.install(scenery) != art:
		push_error("Dive exterior art did not replace the stock visuals.")
		return false
	var surfaces := art.find_children("*","MeshInstance3D",true,false)
	var ok := surfaces.size() == 3 and art.find_children("*","Label3D",true,false).size() == 2
	for kind in ["CollisionObject3D","CollisionShape3D","Light3D"]:
		ok = ok and art.find_children("*",kind,true,false).is_empty()
	var tris := 0
	for piece: MeshInstance3D in surfaces:
		ok = ok and piece.mesh.get_surface_count() == 1
		tris += piece.mesh.surface_get_array_index_len(0)/3
	ok = ok and tris > 500 and tris < 4100
	var space := lot.get_world_3d().direct_space_state
	var ignore: Array[RID] = [world.player.get_rid()]
	var body := lot.get_node("SolidBody") as StaticBody3D
	for from: Vector3 in [Vector3(0,1,6),Vector3(0,1,-6),Vector3(6,1,0),Vector3(-6,1,0),Vector3(0,8,0)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(lot.to_global(from),lot.to_global(Vector3(0,1,0)),1,ignore))
		ok = ok and hit.get("collider") == body
	for z: float in [3.80,4.45,6.00,8.00,10.03]:
		var at := lot.to_global(Vector3(.85,0,z))
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1,ignore))
		ok = ok and not ground.is_empty() and ground.get("collider") != body
	world.player.global_position = Vector3(-24.15,.055,12.45)
	ok = ok and world._interaction_text() == "Enter Dive Shop"
	if ok:
		print("PASS Island Dive Co.: %d triangles, three surfaces, solid roof and walls, and clear portal approach." % tris)
	else:
		push_error("Dive Shop art budget, collision, or portal check failed.")
	return ok


func snack_probe(world: Node3D, scenery: Node3D) -> bool:
	var lot := scenery.get_node("Shops/SnackKiosk") as Node3D
	var art := lot.get_node_or_null("MarinaSnacks") as Node3D
	if art == null or lot.get_node("Model").visible or SNACK_ART.install(scenery) != art:
		push_error("Snack shop did not replace the stock art.")
		return false
	var marina := scenery.get_node("Shops/Marina") as Node3D
	var meshes := art.find_children("*","MeshInstance3D",true,false)
	var ok := meshes.size()==3 and art.find_children("*","Label3D",true,false).size()==4 and marina.visible
	ok = ok and marina.global_position.is_equal_approx(BEACH.MARINA_POSITION)
	for kind in ["CollisionObject3D","CollisionShape3D","Light3D"]:
		ok = ok and art.find_children("*",kind,true,false).is_empty()
	var tris := 0
	for mesh: MeshInstance3D in meshes:
		ok = ok and mesh.mesh.get_surface_count()==1
		tris += mesh.mesh.surface_get_array_index_len(0)/3
	ok = ok and tris>500 and tris<4300
	var shape := lot.get_node("SolidBody/BoxCollision") as CollisionShape3D
	ok = ok and (shape.shape as BoxShape3D).size.is_equal_approx(Vector3(9.8,4.8,6.8))
	var space := lot.get_world_3d().direct_space_state
	var skip: Array[RID] = [world.player.get_rid()]
	for z: float in [-8.05,-5.0,-1.5,-.15]:
		var sample := lot.to_global(Vector3(0,0,z))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(sample+Vector3.UP,sample-Vector3.UP,1,skip))
		ok = ok and not hit.is_empty() and hit.get("collider") != shape.get_parent()
	for at: Vector3 in [Vector3(0,1,-2),Vector3(0,7,3.6)]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(lot.to_global(at), lot.to_global(Vector3(0,1,3.6)),1,skip))
		ok = ok and hit.get("collider") == shape.get_parent()
	if ok:
		print("PASS Marina's Snack Shop: %d triangles, clear customer path, original roof/counter collision, and Marina at her original position." % tris)
	else:
		push_error("Snack shop budget, position, or approach check failed.")
	return ok


func charter_probe(world: Node3D, scenery: Node3D) -> bool:
	var dock := scenery.get_node("CharterDock") as Node3D
	var art := dock.get_node_or_null("DeepSeaCharters") as Node3D
	if art == null or dock.get_node("Model").visible or CHARTER_ART.install(scenery) != art:
		push_error("Charter office/dock art did not replace the old model.")
		return false
	var meshes := art.find_children("*","MeshInstance3D",true,false)
	var ok := meshes.size() == 4
	var tris := 0
	for mesh: MeshInstance3D in meshes:
		ok = ok and mesh.mesh.get_surface_count() == 1
		if mesh.mesh.surface_get_array_index_len(0) > 0:
			tris += mesh.mesh.surface_get_array_index_len(0)/3
		else:
			tris += mesh.mesh.surface_get_array_len(0)/3
	ok = ok and tris > 1000 and tris < 5500
	for kind in ["CollisionObject3D","CollisionShape3D","Light3D"]:
		ok = ok and art.find_children("*",kind,true,false).is_empty()
	var signs := 0
	for label: Label3D in scenery.get_node("IslandPromenade").find_children("*","Label3D",true,false):
		ok = ok and not label.text.containsn("rental")
		if label.text.containsn("charter"): signs += 1
	ok = ok and signs == 2
	var space := dock.get_world_3d().direct_space_state
	var skip: Array[RID] = [world.player.get_rid()]
	for p: Vector3 in [
		Vector3(0,0,11.2),Vector3(0,0,8.5),Vector3(0,0,-4),Vector3(0,0,-9.5),
		Vector3(-6,0,-13),Vector3(6,0,-13),Vector3(-4,0,9.2),Vector3(-4,0,7.0),Vector3(-10,0,7.0)
	]:
		var at := dock.to_global(p)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*2,at-Vector3.UP,1,skip))
		var collider := hit.get("collider") as Node
		if collider == null or not dock.is_ancestor_of(collider):
			push_error("Charter deck/ramp support missing at %s" % p)
			ok = false
	var dock_water := Rect2(25,-11.45,14,5.45)
	for moored: Node3D in scenery.get_node("MooredBoats").get_children():
		ok = ok and BEACH.is_boat_water(moored.global_position)
		for mesh: MeshInstance3D in moored.find_children("*","MeshInstance3D",true,false):
			var b := mesh.global_transform * mesh.get_aabb()
			ok = ok and not Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z)).intersects(dock_water)
	if ok: print("PASS Deep Sea Charters: %d triangles, nine supported dock/ramp samples, both boats clear, no rental signs." % tris)
	else: push_error("Charter office, dock, hull clearance, or sign check failed.")
	return ok


func fishing_pier_probe(world: Node3D, scenery: Node3D) -> bool:
	var pier := scenery.get_node("FishingPier") as Node3D
	var art := pier.get_node_or_null("FinnPierArt") as Node3D
	if art == null or PIER_ART.install(scenery) != art:
		push_error("Finn’s pier art did not mount.")
		return false
	var ok := true
	for path: String in PIER_ART.REPLACED:
		ok = ok and not pier.get_node(path).visible
	var meshes := art.find_children("*","MeshInstance3D",true,false)
	ok = ok and meshes.size() == 4
	var tris := 0
	for mesh: MeshInstance3D in meshes:
		ok = ok and mesh.mesh.get_surface_count() == 1
		tris += maxi(mesh.mesh.surface_get_array_index_len(0), mesh.mesh.surface_get_array_len(0))/3
	ok = ok and tris>1000 and tris<7500
	for kind in ["CollisionObject3D","CollisionShape3D","Light3D"]:
		ok = ok and art.find_children("*",kind,true,false).is_empty()
	var finn := pier.get_node("FinnDisplay") as Node3D
	ok = ok and finn.global_position.is_equal_approx(BEACH.FISHER_NPC) and finn.has_node("FishingLine")
	ok = ok and BEACH.is_water(Vector3(6.0,0,-31)) and not BEACH.is_water(Vector3(1.2,0,-31))
	var space := pier.get_world_3d().direct_space_state
	var skip: Array[RID] = [world.player.get_rid()]
	for p: Vector3 in [
		Vector3(0,0,2.42),Vector3(0,0,1.08),Vector3(0,0,-4),Vector3(0,0,-12),
		Vector3(0,0,-22.95),Vector3(0,0,-23.03),Vector3(2.8,0,-30),Vector3(-2.8,0,-30),Vector3(0,0,-34.85)
	]:
		var at := pier.to_global(p)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP*2,at-Vector3.UP,1,skip))
		var collider := hit.get("collider") as Node
		ok = ok and collider != null and pier.is_ancestor_of(collider)
	for x in [-1,1]:
		var start := Vector3(0,1.15,-17)
		var end := Vector3(x*3,1.15,-17)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(start,end,2,skip))
		ok = ok and hit.get("collider") == pier.get_node("EastRail" if x>0 else "WestRail")
	if ok: print("PASS Finn's pier: %d triangles; route, rail, Finn and casting-water checks passed." % tris)
	else: push_error("Fishing pier clearance, budget, rail, or gameplay check failed.")
	return ok


func rod_probe(world: Node3D, scenery: Node3D) -> bool:
	var fin := scenery.get_node("FishingPier/FinnDisplay") as Node3D
	var finn_rod := fin.get_node("FishingRod/PierSpinningRod") as Node3D
	var loaner := scenery.get_node("LoanerFishingRod/PierSpinningRod") as Node3D
	var held := world.fishing_ui.held_rod as Node3D
	var art := held.get_child(0) as Node3D
	var ok := true
	for rod: Node3D in [finn_rod,loaner,art]:
		var geometry := rod.find_children("*","MeshInstance3D",true,false)
		if geometry.size()!=1 or not rod.scene_file_path.ends_with("pier-spinning-rod.glb"):
			ok = false
			continue
		var piece := geometry[0] as MeshInstance3D
		ok = ok and piece.mesh.get_surface_count()==1 and piece.mesh.surface_get_array_index_len(0)/3 < 2400
		var material := piece.mesh.surface_get_material(0) as StandardMaterial3D
		ok = ok and material != null and material.vertex_color_use_as_albedo
		var bounds := piece.transform * piece.get_aabb()
		ok = ok and absf(bounds.position.y)<.002 and absf(bounds.end.y-1.0)<.002
	var casting_line := fin.get_node("FishingLine") as MeshInstance3D
	var mount = fin.get_node("RodDisplay")
	var rig := fin.get_node("Finn").find_children("*","Skeleton3D",true,false)[0] as Skeleton3D
	var arm := rig.find_bone("arm-right")
	var pose := rig.get_bone_pose_position(arm)
	var hand: Vector3 = mount.hand_world()
	ok = ok and hand.distance_to(finn_rod.to_global(mount.GRIP_POINT)) < .002
	ok = ok and fin.to_global(mount.line_tip).distance_to(finn_rod.to_global(Vector3.UP)) < .002
	# The tip points out over the water, never back across his shoulders.
	var tip_offset: Vector3 = mount.line_tip - fin.to_local(hand)
	ok = ok and tip_offset.x > 2.6 and tip_offset.y > .7
	ok = ok and mount.line_tip.x < fin.get_node("Bobber").position.x
	# Perturb the real arm briefly to prove grip and line follow the pose.
	rig.set_bone_pose_position(arm,pose+Vector3(0,.021,.015))
	mount.refresh()
	ok = ok and hand.distance_to(mount.hand_world()) > .03
	ok = ok and mount.hand_world().distance_to(finn_rod.to_global(mount.GRIP_POINT)) < .002
	ok = ok and fin.to_global(mount.line_tip).distance_to(finn_rod.to_global(Vector3.UP)) < .002
	rig.set_bone_pose_position(arm,pose)
	mount.refresh()
	ok = ok and casting_line.mesh.get_surface_count() == 1 and finn_rod.get_parent_node_3d().to_global(Vector3.UP*3.4).distance_to(finn_rod.to_global(Vector3.UP))<.002
	ok = ok and is_equal_approx(loaner.scale.y,2.45) and is_equal_approx(art.scale.y,1.65)
	world.player.global_position = BEACH.POLE + Vector3.UP*.055
	world._interact()
	world.fishing_ui.tick(.02,true)
	ok = ok and held.visible and world.fishing_ui._rod_tip().distance_to(art.to_global(Vector3.UP))<.002
	if ok: print("PASS spinning rod: player pickup, Finn and loaner use one low-poly model with aligned casting tips.")
	else: push_error("Rod visuals, pickup, or casting tips are out of sync.")
	return ok
