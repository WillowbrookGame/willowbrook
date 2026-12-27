extends SceneTree
## Run headlessly after editing the large procedural batches. Keep interactive
## parts live, but never build thousands of fronds in one swim tick.
const CANYON:=preload("res://game/scuba/canyon_art.gd")
const CAVERN:=preload("res://game/scuba/cavern_art.gd")
const SECTOR:=preload("res://game/scuba/reef_sector.gd")

func _initialize() -> void:
	const PATH:=preload("res://game/scuba/prism_path.gd")
	for i in PATH.RULES.data.rooms.size():
		var kit:=preload("res://game/scuba/prism_kit.gd").new()
		kit.bake(PATH.COLORS[i],PATH.RULES.data.rooms[i].has("prism"))
		if ResourceSaver.save(kit,SECTOR.KIT+"hall-%d.res"%i,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	var layout:=Node3D.new()
	layout.name="OuterReef"
	var walls:=SECTOR.new()
	walls.name="CanyonCliffs"
	walls.solid=true
	var gardens:=SECTOR.new()
	gardens.name="Gardens"
	for group in [walls,gardens]:
		layout.add_child(group)
		group.owner=layout
	var parts:=CANYON.new().cliffs()
	for i in parts.size():
		_bake(walls,parts[i],"canyon-cliffs"+("-"+str(i) if i else ""))
	_bake(gardens,CANYON.new().garden(),"canyon-garden")
	_bake(gardens,CAVERN.new().garden(),"cavern-garden")
	var scene:=PackedScene.new()
	var ok:=scene.pack(layout)==OK and ResourceSaver.save(scene,SECTOR.KIT+"outer-reef.tscn")==OK
	layout.free()
	quit(0 if ok else 1)

func _bake(group: Node,mesh: ArrayMesh,id: String) -> void:
	var file:=id+".res"
	if ResourceSaver.save(mesh,SECTOR.KIT+file,ResourceSaver.FLAG_COMPRESS)!=OK:
		push_error("Cannot save "+file)
		quit(1)
		return
	var box:=mesh.get_aabb()
	var corner:=Vector2(box.position.x,box.position.z).floor()
	group.pieces[file]=Rect2(corner,Vector2(box.end.x,box.end.z).ceil()-corner)
