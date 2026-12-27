extends SceneTree
const ART:=preload("res://game/scuba/city_art.gd")
const BLOCK:=preload("res://game/scuba/city_block.gd")
const RELICS:=preload("res://game/scuba/city_relics.gd")
const KIT:=preload("res://game/scuba/city_kit.gd")
const ROOT:="res://game/scuba/reef_kit/"

func _initialize() -> void:
	for i in 6:
		var maker:=ART.new()
		var block:=BLOCK.new()
		block.stone=maker.block(i) if i<5 else maker.ground()
		block.boxes=maker.boxes
		block.drums=maker.drums
		if not maker.lights.is_empty(): block.glass=ART.new().windows(maker.lights)
		print("City ",i," ",block.stone.get_aabb())
		if ResourceSaver.save(block,ROOT+"city-%d.res"%i,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	for i in 4:
		var kit:=KIT.new()
		if i==3:
			kit.base=RELICS.new().beacon()
			kit.emblem=RELICS.new().heart()
			kit.guardian=RELICS.new().guardian()
		else:
			kit.base=RELICS.new().frame(i)
			kit.emblem=RELICS.new().seal(i)
			kit.outer=RELICS.new().dial(true)
			kit.inner=RELICS.new().dial(false)
		if ResourceSaver.save(kit,ROOT+"city-site-%d.res"%i,ResourceSaver.FLAG_COMPRESS)!=OK:
			quit(1)
			return
	quit()
