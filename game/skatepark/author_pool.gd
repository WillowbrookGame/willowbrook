extends SceneTree
## Rebuild the editable deck/basin mesh and matching collision resources.
## godot --headless --path . --script res://game/skatepark/author_pool.gd
const OUTPUT := "res://game/skatepark/pool/"
const RIM := preload("res://game/skatepark/pool/pool_rim.gd")
const HALF_WIDTH := RIM.HALF_WIDTH
const HALF_LENGTH := RIM.HALF_LENGTH

func _initialize() -> void:
	var angles := RIM.angles()
	var stone := _material(Color("#b39d80"))
	var coping := _material(Color("#d5c2b1"))
	var tile := _material(Color("#588c97"))
	var upper_wall := _material(Color("#a8c5b9"))
	var lower_wall := _material(Color("#8caca4"))
	var plaster := _material(Color("#789b96"))
	var stripe := _material(Color("#7ea7a6"))
	var lip: Array[Vector3] = []
	var rim: Array[Vector3] = []
	var outer: Array[Vector3] = []
	var rings: Array = []
	var offsets := [0.0, 0.035, 0.095, 0.18, 0.29, 0.43, 0.59, 0.77, 1.0, 1.0]
	for i in offsets.size():
		rings.append([] as Array[Vector3])
	for angle in angles:
		var ray := Vector2(cos(angle), sin(angle))
		var edge := RIM.edge_at(angle)
		var inward := -edge.normalized()
		var exit_blend := RIM.entrance_at(angle)
		var inset := lerpf(3.2, 7.3, exit_blend)
		var plane: Vector2 = ray * minf(HALF_WIDTH / maxf(absf(ray.x), 0.00001), HALF_LENGTH / maxf(absf(ray.y), 0.00001))
		outer.append(Vector3(plane.x, 0, plane.y))
		lip.append(Vector3(edge.x - inward.x * 0.35, 0, edge.y - inward.y * 0.35))
		rim.append(Vector3(edge.x, 0, edge.y))
		for i in offsets.size():
			var t: float = offsets[i]
			var p := edge + inward * inset * t
			var depth := lerpf(3.65, 1.55, clampf((p.y + 9.0) / 18.0, 0.0, 1.0))
			var profile := lerpf(sqrt(1.0 - pow(1.0 - t, 2.0)), smoothstep(0.0, 1.0, t), exit_blend)
			if i == offsets.size() - 1:
				p *= 0.60
				depth = lerpf(3.65, 1.55, clampf((p.y + 9.0) / 18.0, 0.0, 1.0))
			rings[i].append(Vector3(p.x, -depth * profile, p.y))
	var deck := ArrayMesh.new()
	_band(deck, lip, outer, stone)
	_band(deck, rim, lip, coping)
	var basin := ArrayMesh.new()
	for i in range(1, rings.size()):
		_band(basin, rings[i], rings[i - 1], [tile, stripe, upper_wall, upper_wall, lower_wall, lower_wall, plaster, plaster, plaster][i - 1])
	var floor_st := SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	floor_st.set_material(plaster)
	var floor_ring: Array[Vector3] = rings.back()
	for i in floor_ring.size():
		_triangle(floor_st, Vector3(0, -2.60, 0), floor_ring[i], floor_ring[(i + 1) % floor_ring.size()])
	floor_st.generate_normals()
	floor_st.index()
	floor_st.commit(basin)
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var failed := false
	for id: String in ["deck", "basin"]:
		var mesh := deck if id == "deck" else basin
		var shape := mesh.create_trimesh_shape()
		failed = ResourceSaver.save(mesh, OUTPUT + id + "_mesh.tres") != OK or failed
		failed = ResourceSaver.save(shape, OUTPUT + id + "_collision.tres") != OK or failed
	quit(1 if failed else 0)

func _material(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.94
	return m

func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func _band(mesh: ArrayMesh, inner: Array[Vector3], outer: Array[Vector3], mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for i in inner.size():
		var j := (i + 1) % inner.size()
		_triangle(st, inner[i], outer[i], outer[j])
		_triangle(st, inner[i], outer[j], inner[j])
	st.generate_normals()
	st.index()
	st.commit(mesh)
