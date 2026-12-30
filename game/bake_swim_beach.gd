extends SceneTree
## Offline bake in the ferry's local coordinates. Only static, visible scenery.
const ROOT := "res://game/ferry_art/"

var points := PackedVector3Array()
var normals := PackedVector3Array()
var colors := PackedColorArray()


func _initialize() -> void:
	bake.call_deferred()


func bake() -> void:
	var beach = load(ROOT+"ArrivalPier.tscn").instantiate()
	root.add_child(beach)
	for group in ["Shoreline","IslandServices","IslandCharter"]:
		beach.add_child(load(ROOT+group+".tscn").instantiate())
	beach.get_node("Shoreline/Palms/Palm02").position = Vector3(-42,0,31)
	beach.get_node("Shoreline/Palms/Palm06").position = Vector3(46,0,31)
	var shops = beach.get_node("IslandServices")
	load("res://game/beach_art/marina_snacks/marina_snacks_art.gd").install(shops)
	load("res://game/beach_art/island_dive_shop/island_dive_art.gd").install(shops,load("res://game/beach_art/island_dive_shop/walk-in-shop.glb"))
	load("res://game/beach_art/island_promenade/island_promenade.gd").install(beach)
	load("res://game/beach_art/deep_sea_charters/deep_sea_charter_art.gd").install(beach.get_node("IslandCharter"))
	# Leave the sand, fishing pier, ferry, water and the wind-animated strand in the live scene.
	for key in ["FerryPier","Shoreline","IslandPromenade","IslandServices","IslandCharter"]:
		var before := points.size()
		for item: MeshInstance3D in beach.get_node(key).find_children("*","MeshInstance3D",true,false):
			if not item.mesh or not item.is_visible_in_tree(): continue
			var path := str(beach.get_path_to(item))
			if "/Marina/" in path or "/LoanerFishingRod/" in path: continue
			collect(item)
		if points.size() == before:
			push_error("No visible geometry for "+key)
			quit(1)
			return
	beach.free()
	var mesh := simplify()
	if not mesh:
		quit(1)
		return
	print("Beach from the south: ",points.size()/3," triangles to ",mesh.get_faces().size()/3)
	quit(ResourceSaver.save(mesh,ROOT+"SwimBeach.res",ResourceSaver.FLAG_COMPRESS))


func collect(item: MeshInstance3D) -> void:
	var frame := item.global_transform
	var basis := frame.basis.inverse().transposed()
	for surface in item.mesh.get_surface_count():
		var paint := item.get_active_material(surface) as StandardMaterial3D
		if not paint or paint.transparency or paint.albedo_texture: continue
		var data := item.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = frame * data[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX] if data[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var tinted := paint.vertex_color_use_as_albedo and data[Mesh.ARRAY_COLOR]!=null
		var flat := paint.albedo_color.srgb_to_linear()
		for k in (indices.size() if indices.size() else vertices.size()):
			var v := indices[k] if indices.size() else k
			points.append(vertices[v])
			normals.append((basis*data[Mesh.ARRAY_NORMAL][v]).normalized())
			colors.append(flat*data[Mesh.ARRAY_COLOR][v] if tinted else flat)


func simplify() -> ArrayMesh:
	var shell := TriangleMesh.new()
	if not shell.create_from_faces(points): return null
	var eyes: Array[Vector3] = []
	for x in [-130,-55,-12,30,110]:
		for y in [-4,1,7]: eyes.append(Vector3(x,y,-44))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0,points.size(),3):
		var a := points[i]
		var b := points[i+1]
		var c := points[i+2]
		var center := (a+b+c)/3.
		var area := .5*(b-a).cross(c-a).length()
		# Preserve long rails, deck supports and large wall panels from any angle.
		if area < .45:
			var span := maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))
			if span < .75 and area < .000009*pow(maxf(20.,44.+center.z),2): continue
			var exposed := false
			for eye in eyes:
				if shell.intersect_segment(center+center.direction_to(eye)*.002,eye).is_empty():
					exposed = true
					break
			if not exposed: continue
		for j in range(i,i+3):
			surface.set_normal(normals[j])
			surface.set_color(colors[j])
			surface.add_vertex(points[j])
	surface.index()
	return surface.commit()
