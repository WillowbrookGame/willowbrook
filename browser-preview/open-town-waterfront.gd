extends "res://browser-preview/open-town-road-art.gd"
const FERRY_ART := preload("res://game/town_assets/ferry-waterfront/ferry_waterfront_art.gd")
const SKATE_ART := preload("res://game/skatepark/gate_art/town_skate_gate_art.gd")

func run() -> void:
	await super.run()
	if current_scene == null:
		return
	var town := current_scene
	var layout := town.get_node("TownLayout") as Node3D
	var scenery := layout.get_node("TownScenery") as Node3D
	var physics_before := route_contract(layout)
	var ferry_art := FERRY_ART.install(scenery) as Node3D
	var gate_art := SKATE_ART.install(scenery) as Node3D
	var player := town.get("player") as CharacterBody3D
	var args := OS.get_cmdline_user_args()
	if args.has("--start-skate"):
		player.global_position = Vector3(-49,.10,41.65)
	else:
		player.global_position = Vector3(-5,.10,42.05)
	town.look_yaw = PI
	player.rotation.y = PI
	if args.has("--waterfront-probe"):
		var ferry := layout.get_node("FerryLanding")
		var ok := ferry_art != null and gate_art != null and route_contract(layout) == physics_before \
			and ferry.has_node("WillowbrookShuttle") and physics_before.size() > 100 and rails(scenery.get_node("Roads")).size() == 59
		ok = ok and not scenery.has_node("NurseryAndGarden/FlowerYellowA43")
		var pond := scenery.get_node("Pond/WillowPondBlender") as Node3D
		var pond_bounds := art_bounds(pond)
		# Actual art includes reeds and shoreline rocks, not just the water.
		var gap_ok := pond_bounds.end.x <= -7.03 and pond_bounds.position.x >= -16.3 and pond_bounds.end.z <= 55.70
		if not gap_ok: push_error("Pond clearance: %s" % pond_bounds)
		else: print("POND_CLEAR path=%.2f m, nursery-side margin=%.2f m, apron=%.2f m" % [-6.74-pond_bounds.end.x, pond_bounds.position.x+16.3, 56.26-pond_bounds.end.z])
		ok = ok and gap_ok
		var pavers := ferry_art.find_child("FerryPavers", true, false) as MeshInstance3D if ferry_art != null else null
		var stone := pavers.material_override as StandardMaterial3D if pavers != null else null
		ok = ok and stone != null and stone.albedo_texture != null and stone.texture_repeat
		player.global_position = Vector3(-5,.10,56.6)
		ok = ok and town._near_ferry() and town._interaction_text() == "Ferry to the island"
		player.global_position = town.skate_town.gate.global_position
		ok = ok and town.skate_town.prompt() == "Visit the Skate Park"
		if ok:
			print("PASS waterfront art preserves all collision, entrances, 59 curb rails, textured pavers and both interaction prompts.")
		else:
			push_error("Waterfront changed a collision, route, light, or interaction contract.")
		quit(0 if ok else 1)
	elif args.has("--waterfront-capture"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.make_current()
		frame(cam, Vector3(-1.0,11.7,39.1), Vector3(-5.2,0.7,52.2), 59)
		await capture("waterfront-ferry-walk.png")
		frame(cam, Vector3(-12.9,4.65,52.3), Vector3(-3.2,.9,60.6), 62)
		await capture("waterfront-ferry-dock.png")
		frame(cam, Vector3(-38.2,4.7,33.8), Vector3(-49.0,1.25,47.0), 49)
		await capture("waterfront-skate-gate.png")
		quit(0)
	else:
		scene_changed.connect(_restore_preview_on_return)

func _restore_preview_on_return() -> void:
	if current_scene != null and current_scene.scene_file_path == "res://game/town.tscn":
		var scenery := current_scene.get_node("TownLayout/TownScenery") as Node3D
		FERRY_ART.install(scenery)
		SKATE_ART.install(scenery)

func route_contract(layout: Node3D) -> Array:
	var out: Array = []
	for kind in ["CollisionObject3D","CollisionShape3D","Marker3D","Light3D"]:
		for obj: Node3D in layout.find_children("*",kind,true,false):
			out.append([str(layout.get_path_to(obj)),obj.global_transform])
	out.append(rails(layout.get_node("TownScenery/Roads")))
	var ferry := layout.get_node("FerryLanding")
	out.append(ferry.boarding_points())
	out.append(ferry.deck_position())
	return out

func art_bounds(root_node: Node3D) -> AABB:
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for mesh: MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			var verts: PackedVector3Array = mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for vertex: Vector3 in verts:
				var world := mesh.global_transform * vertex
				lo = lo.min(world)
				hi = hi.max(world)
	return AABB(lo,hi-lo)
