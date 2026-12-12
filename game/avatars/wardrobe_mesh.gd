extends RefCounted
## The parts use the same joint order and palette indices as the shipped
## walkers. Keep the destination skin, animations and personal palette.
const BOOK := preload("res://game/network/browser/fashion.json")
const ORIGINAL := "-----"
static var _pieces := {}
static var _cache := {}


static func valid(code: Variant) -> bool:
	if not code is String or code.length() != 5: return false
	for i in 5:
		if code[i] == "-": continue
		if code.unicode_at(i) < 48 or code.unicode_at(i) >= 48 + BOOK.data.items[i].size(): return false
	return true


static func apply(model: Node3D, code: String, skating: bool) -> void:
	if not valid(code) or code == ORIGINAL: return
	var person: int = BOOK.data.names.find(str(model.get_meta("player_look","")))
	if person < 0: return
	var target := model.find_child("Walker-mesh", true, false) as MeshInstance3D
	if not target: return
	var selections: Array[int] = []
	for i in 5:
		selections.append(int(code[i]) if code[i] != "-" else int(BOOK.data.defaults[person][i]))
	var key := str([person, selections, skating])
	if not _cache.has(key):
		if _pieces.is_empty():
			var source := load("res://game/avatars/trail/pieces.glb") as PackedScene
			if not source: return
			var kit := source.instantiate()
			for piece: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
				_pieces[str(piece.name)] = piece.mesh
			kit.free()
		var cut := person * 2 + selections[4]
		var hat := "Hat%d" % selections[2]
		# A missing hat must restore the crown, never leave a hole in the hair.
		var parts := ["Face%d" % person, "Hair%d" % cut, hat if _pieces.has(hat) else "Crown%d" % cut,
			"Outfit%d" % selections[0], ("Skate%d" if skating else "Sleeves%d") % selections[0],
			"Shoes%d" % selections[1]]
		var bag := "Bag%d" % selections[3]
		if _pieces.has(bag): parts.append(bag)
		var mesh := _combine(parts)
		if not mesh: return
		mesh.surface_set_material(0,target.mesh.surface_get_material(0))
		if _cache.size() >= 16: _cache.erase(_cache.keys().front())
		_cache[key] = mesh
	target.mesh = _cache[key]
	model.set_meta("style", code)


static func _combine(parts: Array) -> ArrayMesh:
	# One draw surface even in a busy square. Rebuild only on a new combination.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uv := PackedVector2Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	for part: String in parts:
		if not _pieces.has(part): return null
		var data: Array = _pieces[part].surface_get_arrays(0)
		var offset := vertices.size()
		var local: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for i in local.size(): local[i] += offset
		indices.append_array(local)
		vertices.append_array(data[Mesh.ARRAY_VERTEX])
		normals.append_array(data[Mesh.ARRAY_NORMAL])
		uv.append_array(data[Mesh.ARRAY_TEX_UV])
		bones.append_array(data[Mesh.ARRAY_BONES])
		weights.append_array(data[Mesh.ARRAY_WEIGHTS])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
