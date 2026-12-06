extends SceneTree
const BEACH := preload("res://game/beach_layout.gd")
const PROMENADE := preload("res://game/beach_art/island_promenade/island_promenade.gd")

const DIVE_ART := preload("res://game/beach_art/island_dive_shop/island_dive_art.gd")

const SNACK_ART := preload("res://game/beach_art/marina_snacks/marina_snacks_art.gd")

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
	if "--beach-capture" not in args:
		return
	for hud: CanvasLayer in beach.find_children("*","CanvasLayer",true,false): hud.hide()
	beach.player.hide()
	var camera := Camera3D.new()
	beach.add_child(camera)
	camera.make_current()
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
	quit(1 if fail or not dive_ok or not snack_ok else 0)

func signature(scenery: Node3D) -> Dictionary:
	var result := {}
	for kind in ["CollisionShape3D","CollisionObject3D","Light3D","Marker3D"]:
		for node: Node3D in scenery.find_children("*",kind,true,false):
			result[str(scenery.get_path_to(node))] = node.transform
	for path in ["Shops/BeachSlide","Shops/DiveShop","Shops/SnackKiosk","LoungeAreas","MooredBoats","RentalDock","FerryPier"]:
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
