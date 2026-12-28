extends SceneTree
## Rebuild after changing the Town exterior models. Run with --headless --script.
const VISUAL := preload("res://game/town_visual.gd")
const STREAM := preload("res://game/town_stream.gd")
const BUILDINGS := [
	"paintball-arena.glb", "willow-arcade.glb", "willow-library.glb", "walk-in-library.glb",
	"sunny-cafe.glb", "town-store.glb", "willow-bank.glb", "pet-vet.glb", "beauty-salon.glb",
	"house-starter.glb", "house-cottage.glb", "house-family.glb", "starlight-stage.glb",
	"little-nursery.glb",
]
const DEST := "res://game/town_distance.res"


func _initialize() -> void:
	var town := preload("res://game/town_scenery.tscn").instantiate()
	var models := {}
	for slot in town.find_children("*", "Node3D", true, false):
		if not slot is VISUAL: continue
		var path: String = slot.model_path
		if not models.has(path):
			models[path] = bake(path)
	for path in [
		"res://game/town_assets/willowbrook-community-garden/community-garden.glb",
		"res://game/nursery/art/little-nursery.glb", STREAM.WALK_LIBRARY,
		"res://game/home/exterior_art/house-starter.glb",
		"res://game/home/exterior_art/house-cottage.glb",
		"res://game/home/exterior_art/house-family.glb",
	]:
		models[path] = bake(path)
	town.free()
	var cache := Resource.new()
	cache.set_meta("models", models)
	var error := ResourceSaver.save(cache, DEST, ResourceSaver.FLAG_COMPRESS)
	print("Baked ", models.size(), " Town exteriors")
	quit(error)


func bake(path: String) -> ArrayMesh:
	var model := (load(path) as PackedScene).instantiate() as Node3D
	assert(model.find_children("*","CollisionObject3D",true,false).is_empty())
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if part.name in ["HousePaint", "little-nursery - Window mint", "DoorLeaf"]: continue
		var local := part.transform
		var parent := part.get_parent()
		while parent != model:
			local = parent.transform * local
			parent = parent.get_parent()
		var normal_matrix := local.basis.inverse().transposed()
		for i in part.mesh.get_surface_count():
			var mat := part.get_active_material(i) as StandardMaterial3D
			assert(mat and not mat.albedo_texture and not mat.transparency)
			var tint := mat.albedo_color
			var arrays := part.mesh.surface_get_arrays(i)
			var positions: PackedVector3Array = local * arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			# Keep the original silhouette and normals. Skip only tiny faces
			# on the dense flower beds that cover less than a pixel at range.
			for j in range(0, indices.size(), 3):
				if path.ends_with("community-garden.glb") or path.ends_with("little-nursery.glb"):
					var a := positions[indices[j]]
					if (positions[indices[j+1]]-a).cross(positions[indices[j+2]]-a).length() < .004:
						continue
				for k in 3:
					var v := indices[j+k]
					var color := tint
					if mat.vertex_color_use_as_albedo and arrays[Mesh.ARRAY_COLOR] != null:
						color *= arrays[Mesh.ARRAY_COLOR][v]
					surface.set_color(color)
					surface.set_normal((normal_matrix * arrays[Mesh.ARRAY_NORMAL][v]).normalized())
					surface.add_vertex(positions[v])
	model.free()
	surface.index()
	var result := surface.commit()
	assert(result.get_surface_count() == 1, path)
	if path.get_file() in BUILDINGS:
		return exterior(result, path)
	return result


# Offline only. Probe small faces from outside the opaque shell. Retain large
# panels, then sample the center and three corners of each detail triangle.
# A single exposed sample keeps the original triangle, colors and normals.
func exterior(source: ArrayMesh, path: String) -> ArrayMesh:
	var faces := source.get_faces()
	var shell := TriangleMesh.new()
	if not shell.create_from_faces(faces): return source
	var directions: Array[Vector3] = []
	for x in [-1,0,1]:
		for y in [-1,0,1]:
			for z in [-1,0,1]:
				if x or y or z: directions.append(Vector3(x,y,z).normalized())
	var arrays := source.surface_get_arrays(0)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for j in range(0, faces.size(), 3):
		var a := faces[j]
		var b := faces[j+1]
		var c := faces[j+2]
		var normal := (b-a).cross(c-a)
		var center := (a+b+c)/3.
		var visible := normal.length() >= .10
		if not visible:
			for sample: Vector3 in [center, a.lerp(center,.10), b.lerp(center,.10), c.lerp(center,.10)]:
				for dir in directions:
					if absf(dir.dot(normal)) < .000001: continue
					if shell.intersect_ray(sample + dir*.0002,dir).is_empty():
						visible = true
						break
				if visible: break
		if visible:
			kept.append(indices[j])
			kept.append(indices[j+1])
			kept.append(indices[j+2])
	arrays[Mesh.ARRAY_INDEX] = kept
	var compact := SurfaceTool.new()
	compact.create_from_arrays(arrays)
	compact.deindex()
	compact.index()
	var result := compact.commit()
	print(path.get_file()," triangles ",indices.size()/3," -> ",kept.size()/3)
	return result
