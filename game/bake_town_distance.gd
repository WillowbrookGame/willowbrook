extends SceneTree
## Rebuild after changing the Town exterior models. Run with --headless --script.
const VISUAL := preload("res://game/town_visual.gd")
const DEST := "res://game/town_distance.res"


func _initialize() -> void:
	var town := preload("res://game/town_scenery.tscn").instantiate()
	var models := {}
	for slot in town.find_children("*", "Node3D", true, false):
		if not slot is VISUAL: continue
		var path: String = slot.model_path
		if not models.has(path):
			models[path] = bake(path)
	for path in ["res://game/town_assets/willowbrook-community-garden/community-garden.glb", "res://game/home/exterior_art/house-starter.glb", "res://game/nursery/art/little-nursery.glb"]:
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
		if part.name in ["HousePaint", "little-nursery - Window mint"]: continue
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
	return result
