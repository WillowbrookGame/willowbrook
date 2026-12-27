extends "res://game/scuba/aquarium.gd"
## A physical tank and an independent preview share the same animated models.
const BOOK:=preload("res://game/home/aquarium_collection.gd")
const OTTER:=preload("res://game/scuba/pockets.gd")
const CARGO:=preload("res://game/scuba/storm_art.gd")
var layout: Dictionary={}
var ornaments: Array[Node3D]=[null,null,null,null,null]

func arrange(next: Dictionary) -> void:
	if not BOOK.valid(next) or next==layout: return
	backdrop.set_shader_parameter("lamp",int(next.light))
	if layout.get("fish")!=next.fish:
		var school: Array=[]
		for age in 3:
			for i in 5:
				if next.fish[i]>age: school.append(i+age*5)
		_school(school)
	for i in 5:
		if not layout.is_empty() and layout.decor[i]==next.decor[i]: continue
		if ornaments[i]!=null: ornaments[i].free()
		var id:=int(next.decor[i])
		ornaments[i]=null if id<0 else _ornament(id,Vector3((i-2)*.69,.715,.27))
	layout=next.duplicate(true)

func _ornament(id: int,at: Vector3) -> Node3D:
	if id<3: return _part(ART.new().starter(id),at)
	if id<8: return _part(ART.new().salvage(5,id-3),at)
	if id<12:
		var cargo:=_part(CARGO.new().prize(id-8),at)
		cargo.scale=Vector3.ONE*.34
		return cargo
	var prize:=id-12
	if prize==BOOK.GEAR.TROPHY:
		var statue:=OTTER.new()
		add_child(statue)
		statue.build(true)
		statue.scale=Vector3.ONE*.212
		statue.position=at+Vector3.UP*.239
		return statue
	var gear:=_part(OTTER.ART.new().gear(prize),at)
	gear.scale=Vector3.ONE*.52
	gear.rotation=Vector3(.05,-.26,-.14)
	gear.position.y-=gear.mesh.get_aabb().position.y*.52-.012
	return gear
