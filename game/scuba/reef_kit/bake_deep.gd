extends SceneTree
const ART:=preload("res://game/scuba/deep_art.gd")

func _initialize() -> void:
	for part in ["basin","garden","bell","thermal0","thermal1","shell1","shell2","shell3","jelly"]:
		var art:=ART.new()
		var mesh: Mesh
		if part.begins_with("thermal"): mesh=art.thermal(part.right(1).to_int())
		elif part.begins_with("shell"): mesh=art.shell(part.right(1).to_int())
		else: mesh=art.call(part)
		var path: String="res://game/scuba/reef_kit/deep-"+part+".res"
		if ResourceSaver.save(mesh,path,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	quit(0)
