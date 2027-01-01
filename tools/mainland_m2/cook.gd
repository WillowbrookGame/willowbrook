extends SceneTree
## Offline only. The collider uses the same vertices as the displayed triangles.

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var info = JSON.parse_string(FileAccess.get_file_as_string(dir+"/index.json"))
	var faces := FileAccess.get_file_as_bytes(dir+"/ground.bin").to_float32_array()
	assert(faces.size() == 18 * int(info.triangles))
	var field := Node3D.new()
	field.name = "Mainland"
	if info.has("park_origin"):
		field.set_meta("park_origin",Vector2(info.park_origin[0],info.park_origin[1]))
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.
	build(field, mat, faces, "Relief", 0, int(info.pool_start))
	build(field, mat, faces, "PoolInfill", int(info.pool_start), int(info.pool_end))
	if info.districts:
		build(field,mat,faces,"Valley",int(info.pool_end),int(info.get("shelf_start",info.triangles)))
	if info.has("shelf_start"):
		# Keep Jolt's continuous floor. Index only firm trail triangles
		# by the same grid as survey.mjs, without ray face IDs.
		if info.has("trail_start"):
			var trails := {}
			for f in range(int(info.trail_start)*18,int(info.trail_end)*18,18):
				var a := Vector2(faces[f],faces[f+2])
				var b := Vector2(faces[f+3],faces[f+5])
				var c := Vector2(faces[f+6],faces[f+8])
				var cell := Vector2i(((a+b+c)/(3.*float(info.grid_m))).floor())
				if not trails.has(cell): trails[cell] = PackedVector2Array()
				trails[cell].append_array(PackedVector2Array([a,b,c]))
			field.set_meta("trails",trails)
		build(field,mat,faces,"Shelf",int(info.shelf_start),int(info.triangles))
	var packed := PackedScene.new()
	var err := packed.pack(field)
	if err == OK: err = ResourceSaver.save(packed,dir+"/mainland.scn")
	field.free()
	print("Surface cook ", error_string(err))
	quit(err)

func build(field: Node, mat: Material, faces: PackedFloat32Array, label: String, start: int, end: int) -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for f in range(start*18,end*18,18):
		var a := Vector3(faces[f],faces[f+1],faces[f+2])
		var b := Vector3(faces[f+3],faces[f+4],faces[f+5])
		var c := Vector3(faces[f+6],faces[f+7],faces[f+8])
		var normal := (c-a).cross(b-a).normalized()
		var offset := f+9
		for p in [a,b,c]:
			vertices.append(p)
			normals.append(normal)
			colors.append(Color(faces[offset],faces[offset+1],faces[offset+2]))
			offset += 3
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var floor_body := StaticBody3D.new()
	floor_body.name = label
	if label=="Shelf": floor_body.collision_layer |= 1<<26
	field.add_child(floor_body)
	floor_body.owner = field
	floor_body.add_to_group("mainland_ground",true)
	var surface := MeshInstance3D.new()
	surface.mesh = ArrayMesh.new()
	surface.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	surface.material_override = mat
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_body.add_child(surface)
	surface.owner = field
	var shape := CollisionShape3D.new()
	shape.shape = ConcavePolygonShape3D.new()
	shape.shape.set_faces(vertices)
	floor_body.add_child(shape)
	shape.owner = field
