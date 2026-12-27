extends SceneTree
const ART:=preload("res://game/scuba/nursery_art.gd")
const BLOCK:=preload("res://game/scuba/city_block.gd")
const KIT:=preload("res://game/scuba/nursery_kit.gd")
const ROOT:="res://game/scuba/reef_kit/"

func _initialize() -> void:
	for i in 5:
		var maker:=ART.new()
		var block:=BLOCK.new()
		block.stone=maker.district(i)
		block.boxes=maker.boxes
		block.drums=maker.drums
		if not maker.lights.is_empty(): block.glass=ART.new().windows(maker.lights)
		print("Nursery ",i," ",block.stone.get_aabb())
		if ResourceSaver.save(block,ROOT+"nursery-%d.res"%i,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	var kit:=KIT.new()
	for part in ["wheel","gate","bars","garden","fish"]:
		kit.set(part,ART.new().call(part))
	quit(0 if ResourceSaver.save(kit,ROOT+"nursery-kit.res",ResourceSaver.FLAG_COMPRESS)==OK else 1)
