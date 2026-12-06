extends SceneTree
## Check actual imported triangles against the rider envelope over the whole unchanged path.
const TOWN := preload("res://game/town_layout.gd")
const PLAYGROUND := preload("res://game/activities/playground.gd")
const HALF_WIDTH := .57
const HALF_DEPTH := .18
const STANDING_HEIGHT := 2.25
var faces := PackedVector3Array()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var town := TOWN.new()
	root.add_child(town)
	await physics_frame
	var ride := PLAYGROUND.new()
	ride.bind_layout(town)
	var pivot := ride.slide_asset
	var visual := pivot.get_node("WillowSlide") as Node3D
	var meshes: Array[Node] = visual.find_children("*","MeshInstance3D",true,false)
	if visual is MeshInstance3D: meshes.push_front(visual)
	for node: MeshInstance3D in meshes:
		var into_slide := pivot.global_transform.affine_inverse()*node.global_transform
		for vertex: Vector3 in node.mesh.get_faces():
			faces.append(into_slide*vertex)
	if faces.is_empty():
		push_error("No live slide triangles found.")
		quit(1)
		return
	for step in range(81):
		var point:=PLAYGROUND.slide_point(float(step)/80.0)
		for dz in [-HALF_DEPTH,0.0,HALF_DEPTH]:
			var z:=point.z+float(dz)
			var top:=point.y+STANDING_HEIGHT
			var overhead:=maxf(2.67,point.y+.75)
			if top>overhead:
				for x in [-HALF_WIDTH,0.0,HALF_WIDTH]:
					if _hit(Vector3(x,overhead,z),Vector3(x,top,z)):
						push_error("Canopy intersects the rider envelope at slide sample %d." % step)
						quit(1)
						return
			for y in [.30,.48,.68,.89,1.12,1.36,1.62,1.88]:
				if _hit(Vector3(-HALF_WIDTH,point.y+y,z),Vector3(HALF_WIDTH,point.y+y,z)):
					push_error("Slide side intersects the rider envelope at sample %d, height %.2f." % [step,y])
					quit(1)
					return
	print("PASS slide clearance: 81 positions through approach, climb, platform, chute and exit.")
	quit()

func _hit(a: Vector3,b: Vector3) -> bool:
	for i in range(0,faces.size(),3):
		if Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2]) is Vector3:
			return true
	return false
