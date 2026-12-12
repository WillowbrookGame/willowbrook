extends SceneTree
const AV := preload("res://game/avatars/catalog.gd")
const BOOK := AV.WARDROBE.BOOK

func _init() -> void:
	for i in 6:
		var id: String = BOOK.data.characters[i]
		assert(AV.player_look(id) == BOOK.data.names[i])
		assert(AV.ROSTER.data[BOOK.data.names[i]][0] == id)
		for activity in [AV.Activity.LAND,AV.Activity.SKATE]:
			for code in ["00000","53331","--221",BOOK.data.defaults[i]]:
				var model := AV.instantiate_player(id,activity,code)
				assert(model.get_meta("style","") == code)
				var part := model.find_child("Walker-mesh",true,false) as MeshInstance3D
				assert(part.mesh.get_surface_count() == 1 and part.mesh.get_aabb().size.y > .54)
				assert(part.skin.get_bind_count() == 15 and part.mesh.surface_get_material(0))
				model.free()
		var dive := AV.instantiate_player(id,AV.Activity.DIVE,"53331")
		assert(not dive.has_meta("style") and dive.get_meta("avatar_id") == id)
		dive.free()
	for bad in [null,0,"-","-----x","../..","00002","90000"]:
		assert(not AV.WARDROBE.valid(bad))
	print("PASS six walkers, skate and Reef gear, both haircuts, one skinned surface, invalid styles.")
	quit()
