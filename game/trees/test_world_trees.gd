extends SceneTree
## Native world foliage smoke. Add -- --capture after the script name for screenshots.
const TOWN := "res://game/town.tscn"
const BEACH := "res://game/beach.tscn"
const NEIGHBORHOOD := "res://game/home/neighborhood/neighborhood.tscn"
const SKATE := "res://game/skatepark/skatepark_preview.tscn"
const TREE_PATH := "res://game/trees/"
const PARK_PATH := "res://game/park/green_art/park-"

var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, detail: String) -> void:
	if ok: return
	failures += 1
	push_error(detail)

func load_live(path: String) -> Node3D:
	change_scene_to_file(path)
	await scene_changed
	for i in 7: await physics_frame
	return current_scene as Node3D

func art_under(node: Node) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for child: Node3D in node.find_children("*","Node3D",true,false):
		var scene := child.scene_file_path
		if scene.begins_with(TREE_PATH) or scene in [PARK_PATH+"oak.glb",PARK_PATH+"willow.glb"]:
			found.append(child)
		check(not scene.contains("kenney-suburban/tree-") and not scene.contains("beach-nature/tree_palm"),"Unexpected old tree instance: "+scene)
	return found

func snapshot(world: Node3D, eye: Vector3, target: Vector3, location: String, fov := 60.0) -> void:
	if "--capture" not in OS.get_cmdline_user_args() or DisplayServer.get_name() == "headless": return
	var camera := Camera3D.new()
	camera.fov = fov
	world.add_child(camera)
	camera.position = eye
	camera.look_at(target)
	camera.make_current()
	var hud := world.get_node_or_null("WorldHUD") as CanvasLayer
	if hud != null: hud.hide()
	await RenderingServer.frame_post_draw
	var file := "user://willowbrook-tree-"+location+".png"
	check(root.get_texture().get_image().save_png(file)==OK,"Could not capture "+location)
	print("TREE_CAPTURE ",ProjectSettings.globalize_path(file))

func run() -> void:
	for species in ["silver-spruce","ridge-cedar","sun-maple","shore-palm","bent-palm"]:
		var model := (load(TREE_PATH+species+".glb") as PackedScene).instantiate() as Node3D
		root.add_child(model)
		var meshes := model.find_children("*","MeshInstance3D",true,false)
		if model is MeshInstance3D: meshes.push_front(model)
		check(meshes.size()==1,species+" should import as one mesh")
		if meshes.size()==1:
			var colored := meshes[0] as MeshInstance3D
			check(colored.mesh.get_surface_count()==1,species+" color should need one draw surface")
			var material := colored.mesh.surface_get_material(0) as StandardMaterial3D
			check(material != null and material.vertex_color_use_as_albedo,species+" must render its authored palette")
			check(absf(colored.get_aabb().position.y)<.001 and is_equal_approx(colored.get_aabb().size.y,1.0),species+" units/origin drift")
			check(colored.mesh.surface_get_array_len(0)<3700,species+" is over its mesh budget")
		model.queue_free()
	var town := await load_live(TOWN)
	var green := town.get_node("TownLayout/TownScenery/Trees")
	check(art_under(green).size()==35,"Town should have 35 original tree visuals")
	for trunk: Node3D in green.get_children():
		check(trunk.has_node("SolidBody") and art_under(trunk).size()==1,"Tree anchor or collision missing: "+str(trunk.name))
	for pairs in [["Tree_38",Vector3(13,0,-29.2)],["Tree_40",Vector3(25,0,-27)],["ParkBenchTree",Vector3(27.4,0,-20.4)]]:
		var trunk := green.get_node(pairs[0]) as Node3D
		check(trunk.position.is_equal_approx(pairs[1]) and trunk.has_node("VillageGreenTree"),"Keep approved Village Green silhouette and anchor")
	await snapshot(town,Vector3(36,10,-61),Vector3(2,5,-45),"town")
	var beach := await load_live(BEACH)
	var palms := beach.find_child("Palms",true,false)
	check(palms != null and art_under(palms).size()==8,"Beach should have eight original palms")
	for anchor: Node3D in palms.get_children():
		var crown := anchor.get_child(0) as Node3D
		check(crown.position.is_zero_approx(),str(anchor.name)+" should keep its foot at the scene anchor")
	await snapshot(beach,Vector3(-32,7,48),Vector3(-47,3.6,25),"beach",62.0)
	var hood := await load_live(NEIGHBORHOOD)
	check(art_under(hood).size()==9,"Neighborhood: each of the eight lots plus turnaround has a tree")
	await snapshot(hood,Vector3(3,4,-22),Vector3(-7,1.8,-10),"neighborhood",72.0)
	var skate := await load_live(SKATE)
	check(art_under(skate).size()==31,"Skatepark should have 31 original front and backdrop tree visuals")
	for i in range(1,15):
		var trunk := skate.find_child("TreeTrunk"+str(i),true,false)
		var tree := skate.find_child("Tree"+str(i),true,false)
		check(trunk is StaticBody3D and tree is Node3D,"Skatepark tree and trunk collision must stay paired.")
		if trunk is Node3D and tree is Node3D:
			check(Vector2(trunk.position.x,trunk.position.z).is_equal_approx(Vector2(tree.position.x,tree.position.z)),"Skatepark tree and collider x/z must stay aligned.")
	await snapshot(skate,Vector3(-17,6,-16),Vector3(-26,3.0,15),"skatepark")
	if failures==0: print("PASS World foliage: all 83 trees in live scenes; existing collision and art budgets verified.")
	quit(1 if failures else 0)
