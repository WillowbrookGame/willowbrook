extends RefCounted
## The parts use the same joint order and palette indices as the shipped
## walkers. Keep the destination skin, animations and personal palette.
const BOOK := preload("res://game/network/browser/fashion.json")
const ORIGINAL := "-----"
const SLOT_COUNT := 6
static var _pieces := {}
static var _cache := {}


static func valid(code: Variant) -> bool:
	if not code is String or code.length() not in [5, SLOT_COUNT]: return false
	for i in code.length():
		if code[i] == "-": continue
		if code.unicode_at(i) < 48 or code.unicode_at(i) >= 48 + BOOK.data.items[i].size(): return false
	return true


# The first five slots keep their original indices. A missing sixth slot
# follows the player's native frames (including Leo's round glasses).
static func expanded(code: String) -> String:
	return code.rpad(SLOT_COUNT,"-") if valid(code) else ORIGINAL + "-"


static func apply(model: Node3D, code: String, skating: bool, diving := false, hide_bag := false) -> void:
	var person: int = BOOK.data.names.find(str(model.get_meta("player_look","")))
	if person < 0: return
	var baked: bool = person == int(BOOK.data.rigs[person])
	if diving or not valid(code): code = ORIGINAL
	if baked and code == ORIGINAL and not hide_bag: return
	var target := model.find_child("Walker-mesh", true, false) as MeshInstance3D
	if not target: return
	var style := expanded(code)
	var selections: Array[int] = []
	for i in SLOT_COUNT:
		selections.append(int(style[i]) if style[i] != "-" else int(BOOK.data.defaults[person][i]))
	# Flight gear occupies the bag slot without changing the saved outfit.
	if hide_bag: selections[3] = 0
	var key := str([person, selections, skating, diving])
	if not _cache.has(key):
		if _pieces.is_empty():
			var source := load("res://game/avatars/trail/pieces.glb") as PackedScene
			if not source: return
			var kit := source.instantiate()
			for piece: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
				_pieces[str(piece.name)] = piece.mesh
			kit.free()
		var cut := int(BOOK.data.hair[person][selections[4]])
		var face := "Face%d" % person
		var parts := [face, ("Dive%d" if diving and _pieces.has("Dive%d" % cut) else "Hair%d") % cut]
		var hat := "Hat%d" % selections[2]
		parts.append(hat if not diving and _pieces.has(hat) else "Crown%d" % cut)
		if diving:
			parts.append("Wetsuit")
		else:
			parts.append_array(["Outfit%d" % selections[0], ("Skate%d" if skating else "Sleeves%d") % selections[0],
				"Shoes%d" % selections[1]])
			var bag := "Bag%d" % selections[3]
			if _pieces.has(bag): parts.append(bag)
			var frames := "Frames%d" % selections[5]
			if _pieces.has(frames): parts.append(frames)
		var mesh := _combine(parts)
		if not mesh: return
		mesh.surface_set_material(0,_pieces[face].surface_get_material(0))
		if _cache.size() >= 32: _cache.erase(_cache.keys().front())
		_cache[key] = mesh
	target.mesh = _cache[key]
	if not diving: model.set_meta("style", code)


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
