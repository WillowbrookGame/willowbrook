extends "res://browser-preview/open-town-road-art.gd"
const FURNITURE := preload("res://game/town_assets/street-props/cafe-bank-street-props.glb")

func run() -> void:
	await super.run()
	if current_scene == null:
		return
	var town := current_scene
	var player := town.get("player") as CharacterBody3D
	var roads := town.get_node("TownLayout/TownScenery/Roads") as Node3D
	var art := FURNITURE.instantiate() as Node3D
	art.name = "CafeBankStreetFurniture"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .88
	var meshes := art.find_children("*","MeshInstance3D",true,false)
	var surfaces := 0
	for mi: MeshInstance3D in meshes:
		mi.material_override = palette
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		surfaces += mi.mesh.get_surface_count()
	roads.add_child(art)
	# Hide the superseded artwork only; leave authored anchors and collision alone.
	var scenery := roads.get_parent()
	var replaced: Array[Node3D] = []
	for name in ["StreetSignPost","StreetSignPost2","StreetPostCap","StreetPostCap2"]:
		replaced.append(scenery.get_node("StreetLandmarks/" + name) as Node3D)
	for name in ["StreetLantern9","StreetLantern10"]:
		replaced.append(scenery.get_node("VillageGreen/" + name) as Node3D)
	for node in replaced: node.hide()
	player.global_position = Vector3(16,.08,18.65)
	town.look_yaw = PI
	player.rotation.y = PI
	var args := OS.get_cmdline_user_args()
	if args.has("--furniture-probe"):
		var has_base := roads.has_node("TownRoadArtPreview") and rails(roads).size() == 59
		var clean := art.find_children("*","CollisionObject3D",true,false).is_empty()
		var ok := has_base and clean and meshes.size() == 4 and surfaces == 4
		ok = ok and art.find_children("*","Light3D",true,false).is_empty()
		ok = ok and replaced.size() == 6 and replaced.all(func(node: Node3D) -> bool: return not node.is_visible_in_tree()) and art.has_node("VillageGreenLanterns")
		if ok: print("PASS street props: matching park lanterns, no legacy duplicates, 4 surfaces, no lights or collision, 59 curb grind rails retained.")
		else: push_error("Street furniture exceeded the display budget or affected Town collision setup.")
		ok = ok and art.find_children("*","Light3D",true,false).is_empty()
		quit(0 if ok else 1)
	if args.has("--furniture-capture"):
		town.get_node("WorldHUD").hide()
		player.hide()
		var cam := Camera3D.new()
		town.add_child(cam)
		cam.make_current()
		frame(cam,Vector3(9,4.5,9),Vector3(14,2.0,21),72)
		await capture("street-props-cafe.png")
		frame(cam,Vector3(-40,5,-25),Vector3(-50,2,-34),64)
		await capture("street-props-bank.png")
		frame(cam,Vector3(-27.5,2.55,-26.35),Vector3(-31.4,1.87,-30.84),44)
		await capture("street-props-wayfinding.png")
		frame(cam,Vector3(3.2,3.3,-29.3),Vector3(9.0,2.1,-28.2),57)
		await capture("street-props-park.png")
		frame(cam,Vector3(0.0,3.0,10.5),Vector3(-5.3,2.62,6.8),44)
		await capture("street-props-street-names.png")
		quit(0)
