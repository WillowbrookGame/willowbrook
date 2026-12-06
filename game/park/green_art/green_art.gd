extends RefCounted
## Visual layer for the Village Green playtest. Preserve the existing scene
## nodes, collision, layout anchors and lawn/path sampling geometry.
const PATHS := preload("res://game/park/green_art/park-paths.glb")
const FOUNTAIN := preload("res://game/park/green_art/park-fountain.glb")
const BENCH := preload("res://game/park/green_art/park-bench.glb")
const OAK := preload("res://game/park/green_art/park-oak.glb")
const WILLOW := preload("res://game/park/green_art/park-willow.glb")
const FLOWERS := preload("res://game/park/green_art/park-flowers.glb")
const LANTERN := preload("res://game/park/green_art/park-lantern.glb")

static func apply_to(park: Node3D) -> void:
	var vertical := park.get_node("MeshInstance3D2") as MeshInstance3D
	var horizontal := park.get_node("MeshInstance3D3") as MeshInstance3D
	_remove_legacy_flowers(park)
	var north_south := vertical.mesh as BoxMesh
	var east_west := horizontal.mesh as BoxMesh
	# If someone moved paths in the editor, don't cover their new lawn edges.
	if north_south.size.is_equal_approx(Vector3(3,.11,12)) and east_west.size.is_equal_approx(Vector3(20,.11,3)) and vertical.position.distance_to(horizontal.position)<.005 and vertical.rotation.is_zero_approx() and horizontal.rotation.is_zero_approx() and vertical.scale.is_equal_approx(Vector3.ONE) and horizontal.scale.is_equal_approx(Vector3.ONE):
		vertical.hide()
		horizontal.hide()
		var paths := PATHS.instantiate() as Node3D
		paths.name = "VillageGreenPavers"
		paths.position = horizontal.position+Vector3.UP*.050
		park.add_child(paths)
	var art := park.get_node("VillageGreenFountain/Art") as Node3D
	_replace(art,"WillowFountainModel",FOUNTAIN,"CarvedWillowFountain")
	for id in ["Bench_10_28","Bench_22_28","Bench_10_20","Bench_22_20"]:
		var frame := park.get_node(id+"/Art") as Node3D
		var seat := _replace(frame,"bench2",BENCH,"OakAndIronBench")
		seat.scale = Vector3.ONE/1.30
		seat.rotation.y = PI
		var bed := FLOWERS.instantiate() as Node3D
		bed.name = "BenchFlowerBed"
		bed.position = Vector3(0,0,-.46)
		bed.scale = Vector3.ONE/1.30
		frame.add_child(bed)
	for id in ["StreetLantern9","StreetLantern10"]:
		var post := park.get_node(id) as Node3D
		var lamp := _replace(post,"street_lantern2",LANTERN,"ForgedParkLantern")
		lamp.position.y = -.18
		lamp.scale = Vector3(1.17,1.17,1.17)
	var trees := park.get_parent().get_node_or_null("Trees")
	if trees == null: return
	for data in [["Tree_38",OAK,.25,1.0],["Tree_40",OAK,2.7,.89],["ParkBenchTree",WILLOW,-.55,1.0]]:
		var trunk := trees.get_node_or_null(data[0]) as Node3D
		if trunk == null or not trunk.has_node("Art"): continue
		(trunk.get_node("Art") as Node3D).hide()
		var replacement := (data[1] as PackedScene).instantiate() as Node3D
		replacement.name = "VillageGreenTree"
		replacement.rotation.y = float(data[2])
		replacement.scale = Vector3.ONE*float(data[3])
		trunk.add_child(replacement)

static func _remove_legacy_flowers(park: Node3D) -> void:
	var grass := park.get_node("MeshInstance3D1") as MeshInstance3D
	for node: Node3D in park.get_parent().find_children("*","Node3D",true,false):
		var source := node.scene_file_path
		if not source.begins_with("res://game/town_assets/kenney-nature/flower_"): continue
		var place := grass.to_local(node.global_position)
		var rect := grass.get_aabb()
		if absf(place.x)>rect.size.x*.5 or absf(place.z)>rect.size.z*.5: continue
		node.hide()
		node.queue_free()

static func _replace(parent: Node3D,previous: String,scene: PackedScene,new_name: String) -> Node3D:
	(parent.get_node(previous) as Node3D).hide()
	var piece := scene.instantiate() as Node3D
	piece.name = new_name
	parent.add_child(piece)
	return piece
