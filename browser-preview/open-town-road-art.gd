extends SceneTree
const ROAD_ART := preload("res://game/town_assets/town-road-art/town_road_art.gd")
const ROAD_LIST := "res://game/town_assets/town-road-art/road_tiles.json"

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Town-Roads-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_separate_profile",true)
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town := current_scene
	var player := town.get("player") as CharacterBody3D
	player.global_position = Vector3(-55.7,.08,-41.21)
	town.look_yaw = PI
	player.rotation.y = PI
	await physics_frame
	var roads := town.get_node("TownLayout/TownScenery/Roads") as Node3D
	var tile_names: Array[String] = []
	var sample_spots: Array[Vector3] = []
	var tiles: Array[Node3D] = []
	var ignore: Array[RID] = [player.get_rid()]
	for child: Node3D in roads.get_children():
		if not child.name.begins_with("Road_"): continue
		tiles.append(child)
		tile_names.append(str(child.name))
		for offset in [Vector3.ZERO,Vector3(4.79,0,0),Vector3(0,0,4.79)]:
			sample_spots.append(child.global_position+offset)
	tile_names.sort()
	var manifest = JSON.parse_string(FileAccess.get_file_as_string(ROAD_LIST))
	if not manifest is Dictionary or tile_names != manifest.get("tiles",[]):
		push_error("Art manifest and authored Town grid differ.")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	var art := roads.get_node_or_null("TownRoadArt") as Node3D
	if art == null or tiles.any(func(tile: Node3D) -> bool: return tile.visible):
		push_error("Normal Town entry did not install the road art.")
		quit(1)
		return
	if args.has("--classic") or args.has("--capture") or args.has("--probe"):
		art.hide()
		for tile in tiles: tile.visible = tile.name != ROAD_ART.SWAPPED_TILE or not town.get_node("NeighborhoodLane").visible
	if args.has("--classic"): return
	var capture_run := args.has("--capture")
	var probe := args.has("--probe")
	var before_contacts: Array[Dictionary] = []
	var grinds := rails(roads)
	if probe:
		for pos in sample_spots: before_contacts.append(contact(player,pos,ignore))
	var cam: Camera3D
	var baseline := {}
	if capture_run:
		town.get_node("WorldHUD").hide()
		player.hide()
		cam = Camera3D.new()
		town.add_child(cam)
		cam.make_current()
		frame(cam,Vector3(-22,50,-24),Vector3(-1,0,1),59)
		baseline=await capture("town-roads-before.png")
	art.show()
	for tile in tiles: tile.hide()
	if capture_run:
		var revised := await capture("town-roads-after.png")
		print("RENDER BASELINE ",baseline," PREVIEW ",revised)
		frame(cam,Vector3(16,24,47),Vector3(-5,1.2,17),55)
		await capture("town-roads-market.png")
		frame(cam,Vector3(63,16,-12),Vector3(48,1,-3),56)
		await capture("town-roads-residential.png")
		quit(0)
	if probe:
		await physics_frame
		var meshes := art.find_children("*","MeshInstance3D",true,false)
		var surfaces := 0
		var ok := art.get_node("RoadChunks").find_children("*","MeshInstance3D",true,false).size()==7 \
			and art.find_children("*","CollisionObject3D",true,false).is_empty()
		for mi: MeshInstance3D in meshes: surfaces+=mi.mesh.get_surface_count()
		ok=ok and surfaces==16 and grinds==rails(roads) and grinds.size()>30
		for i in sample_spots.size():
			var after := contact(player,sample_spots[i],ignore)
			var before := before_contacts[i]
			ok=ok and not after.is_empty() and before.get("collider")==after.get("collider") \
				and (before.get("position",Vector3.INF) as Vector3).is_equal_approx(after.get("position",Vector3.ZERO))
		var lane_tile := art.get_node("RoadChunks/NeighborhoodRoadTile") as Node3D
		for lane_visible: bool in [true, false]:
			ROAD_ART.set_neighborhood_lane_visible(roads, lane_visible)
			ok = ok and lane_tile.visible == not lane_visible and not roads.get_node(ROAD_ART.SWAPPED_TILE).visible
		ROAD_ART.set_neighborhood_lane_visible(roads, town.get_node("NeighborhoodLane").visible)
		if ok:
			print("PASS %d road tiles, %d identical contact samples, %d unchanged curb rails, %d road surfaces." % [
				tiles.size(),sample_spots.size(),grinds.size(),surfaces])
		else:
			push_error("Road art changed a physics contract or exceeded the surface budget.")
		quit(0 if ok else 1)

func rails(roads: Node3D) -> Array:
	var paths: Array = []
	for rail in roads.get_node("CurbGrinds").get_children():
		paths.append([rail.get_node("GrindStart").global_position,rail.get_node("GrindEnd").global_position])
	return paths

func contact(player: Node3D, at: Vector3, ignore: Array[RID]) -> Dictionary:
	return player.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1,ignore))

func frame(cam: Camera3D, at: Vector3, focus: Vector3, fov: float) -> void:
	cam.position=at
	cam.look_at(focus)
	cam.fov=fov

func capture(file: String) -> Dictionary:
	var draws: Array[int] = []
	var primitives: Array[int] = []
	for n in 16:
		await RenderingServer.frame_post_draw
		if n>=6:
			draws.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
			primitives.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var target := "user://"+file
	if root.get_texture().get_image().save_png(target)!=OK:
		push_error("Screenshot could not be saved.")
	print("CAPTURE ",ProjectSettings.globalize_path(target))
	draws.sort()
	primitives.sort()
	return {"draws":draws[draws.size()/2],"primitives":primitives[primitives.size()/2]}
