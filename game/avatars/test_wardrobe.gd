extends SceneTree
const AV := preload("res://game/avatars/catalog.gd")
const BOOK := AV.WARDROBE.BOOK

func _init() -> void:
	assert(BOOK.data.names.size() == 24)
	assert(AV.WARDROBE.expanded("0011-") == "0011--")
	var samples := ["-----","00000","53331","--221","-----0"]
	# Cover every option on every walker with both arm reaches.
	for row in 9:
		var code := ""
		for items: Array in BOOK.data.items: code += str(row % items.size())
		samples.append(code)
	for i in BOOK.data.names.size():
		var id: String = BOOK.data.characters[i]
		assert(AV.player_look(id) == BOOK.data.names[i])
		assert(AV.ROSTER.data[BOOK.data.names[i]][0] == id)
		for activity in [AV.Activity.LAND,AV.Activity.SKATE]:
			for code in samples+[BOOK.data.defaults[i]]:
				var model := AV.instantiate_player(id,activity,code)
				assert(model.get_meta("style","-----") == code)
				var part := model.find_child("Walker-mesh",true,false) as MeshInstance3D
				assert(part.mesh.get_surface_count() == 1 and part.mesh.get_aabb().size.y > .54)
				assert(part.skin.get_bind_count() == 15 and part.mesh.surface_get_material(0))
				model.free()
		var dive := AV.instantiate_player(id,AV.Activity.DIVE,"53331")
		assert(not dive.has_meta("style") and dive.get_meta("avatar_id") == id)
		var suit := dive.find_child("Walker-mesh",true,false) as MeshInstance3D
		assert(suit.skin.get_bind_count() == 15 and suit.mesh.get_surface_count() == 1)
		if i >= 6:
			assert(suit.mesh is ArrayMesh and suit.mesh == AV.WARDROBE._cache[str([i, _defaults(i), false, true])])
		dive.free()
	for bad in [null,0,"-","-----x","../..","00005","90000","000006","------0"]:
		assert(not AV.WARDROBE.valid(bad))
	print("PASS 24 walkers, skate and Reef gear, all cuts and accessories, one skinned surface, invalid styles.")
	quit()


func _defaults(i: int) -> Array[int]:
	var selection: Array[int] = []
	for j in 6: selection.append(int(BOOK.data.defaults[i][j]))
	return selection
