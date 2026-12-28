extends SceneTree
## Offline visibility bake from the two western streets. No house data.
const SKY := preload("res://game/town_skyline.gd")
const LAYOUT := preload("res://game/town_layout.gd")
var positions := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	run.call_deferred()


func run() -> void:
	var layout := LAYOUT.new()
	root.add_child(layout)
	var stream := layout.get_node_or_null("TownStream")
	if not stream or not layout.has_meta("walk_library"):
		push_error("Pass -- --town-stream --library-stream after baking Town distance meshes")
		quit(1)
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(-170,2,-12)
	camera.make_current()
	stream.set_process(false)
	for step in stream.sites.size()+1: stream._process(0)
	await process_frame
	var festival := preload("res://game/town_assets/jubilee/festival.gd").new()
	root.add_child(festival)
	var kit := festival.ART.instantiate()
	for piece in kit.find_children("*","MeshInstance3D",true,false):
		festival._kit[piece.name] = piece.mesh
	kit.free()
	festival._paint.vertex_color_use_as_albedo = true
	festival._landscape(layout.scenery)
	for group in SKY.GROUPS:
		var node := layout.scenery.get_node(group)
		for item: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
			if item.is_visible_in_tree() and item.mesh: collect(item)
	var result := reduce()
	if not result:
		push_error("Cannot build the western skyline visibility mesh")
		quit(1)
		return
	print("Western skyline: ",positions.size()/3," triangles to ",result.get_faces().size()/3)
	var error := ResourceSaver.save(result,SKY.CACHE,ResourceSaver.FLAG_COMPRESS)
	festival.free()
	camera.free()
	layout.free()
	quit(error)


func collect(item: MeshInstance3D) -> void:
	if item.visibility_range_end>0 and item.visibility_range_end<45: return
	var world := item.global_transform
	var basis := world.basis.inverse().transposed()
	for index in item.mesh.get_surface_count():
		var mat := item.get_active_material(index) as StandardMaterial3D
		if not mat or mat.albedo_texture or mat.transparency: continue
		var arrays := item.mesh.surface_get_arrays(index)
		if arrays.is_empty() or arrays[Mesh.ARRAY_NORMAL]==null: continue
		var vertices: PackedVector3Array = world * arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var tint := mat.albedo_color
		var use_vertex := mat.vertex_color_use_as_albedo and arrays[Mesh.ARRAY_COLOR]!=null
		for k in (indices.size() if not indices.is_empty() else vertices.size()):
			var v := indices[k] if not indices.is_empty() else k
			positions.append(vertices[v])
			normals.append((basis * arrays[Mesh.ARRAY_NORMAL][v]).normalized())
			colors.append(tint * arrays[Mesh.ARRAY_COLOR][v] if use_vertex else tint)


func reduce() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shell := TriangleMesh.new()
	if not shell.create_from_faces(positions): return null
	var eyes: Array[Vector3] = []
	for x in [-114,-245]:
		for z in [-44,-12,20]:
			for y in [1,6]: eyes.append(Vector3(x,y,z))
	for i in range(0,positions.size(),3):
		var a := positions[i]
		var b := positions[i+1]
		var c := positions[i+2]
		var center := (a+b+c)/3.
		var area := .5*(b-a).cross(c-a).length()
		# Always keep large panels. Cull subpixel detail and enclosed faces.
		if area < 1.0:
			if area < .000001 * pow(maxf(45.,center.x+114.),2): continue
			var exposed := false
			for eye in eyes:
				var start := center + center.direction_to(eye)*.002
				if shell.intersect_segment(start,eye).is_empty():
					exposed = true
					break
			if not exposed: continue
		for j in range(i,i+3):
			surface.set_normal(normals[j])
			surface.set_color(colors[j])
			surface.add_vertex(positions[j])
	surface.index()
	return surface.commit()
