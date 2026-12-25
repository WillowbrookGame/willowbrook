extends SceneTree
## Regenerate with --headless --script res://game/inventory/test_baked_roofs.gd -- --bake
const FILE := "res://game/inventory/town_roofs.res"

func _initialize() -> void:
	set_meta("build_town_roofs",true)
	call_deferred("_check")

func _check() -> void:
	var layout := preload("res://game/town_layout.gd").new()
	root.add_child(layout)
	var bake := "--bake" in OS.get_cmdline_user_args()
	if bake:
		var data:=Resource.new()
		var roofs:={}
		for body in layout.scenery.find_children("RoofSurface","StaticBody3D",true,false):
			roofs[String(body.get_parent().name)] = body.get_child(0).shape
		data.set_meta("shapes",roofs)
		if ResourceSaver.save(data,FILE,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	var saved:Dictionary=load(FILE).get_meta("shapes")
	var count:=0
	for body in layout.scenery.find_children("RoofSurface","StaticBody3D",true,false):
		var path := String(body.get_parent().name)
		var shape: ConcavePolygonShape3D=body.get_child(0).shape
		var baked:=saved.get(path) as ConcavePolygonShape3D
		if baked==null or baked.get_faces()!=shape.get_faces():
			push_error("Rebuild roof collision for "+path)
			quit(1)
			return
		count+=1
	print("Verified ",count," Town roof shapes")
	quit(0 if count==15 else 1)
