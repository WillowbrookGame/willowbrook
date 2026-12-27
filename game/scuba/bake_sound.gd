extends SceneTree
## Run in the editor build after changing the ship or the terrain.
func _initialize() -> void:
	for part: String in ["basin","garden","hull","cabin","pilot","screw"]:
		var model: ArrayMesh=preload("res://game/scuba/lantern_sound.gd").new().call(part)
		var path:="res://game/scuba/reef_kit/kestrel-"+part+".res"
		if ResourceSaver.save(model,path,ResourceSaver.FLAG_COMPRESS)!=OK:
			push_error(path)
			quit(1)
			return
		print(part,"  ",model.get_faces().size()/3," triangles")
	quit()
