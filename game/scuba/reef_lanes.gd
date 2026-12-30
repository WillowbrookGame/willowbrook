extends Node3D
## Ambient wildlife shared by the standalone Reef and the Town chart.
## All lane positions are in Reef metres. Only resident lanes own rigs.
var stream:=preload("res://game/scuba/reef_stream.gd").new()
var _swimming: Array[Dictionary]=[]
const FISH:="res://game/fish_art/"
var _fish: Array[Dictionary]=[]
var _visitors: Array[Dictionary]=[]
var _elapsed:=0.0
var _fish_tick := 0.0
# The rig faces local +Z, along the tangent of its swimming lane.
const BW:=.76

func _register_lanes(layout: Node3D) -> void:
	# Lane centers and sizes are authored; the schools and visitors still swim at runtime.
	for marker: Marker3D in layout.get_node("Activities/WildlifeLanes").find_children("*", "Marker3D", false, false):
		# The shared layout is still off-tree. Keep the authored transforms
		# without ever activating the standalone camera or environment.
		var origin := marker.position
		var parent := marker.get_parent() as Node3D
		while parent != layout:
			origin = parent.transform * origin
			parent = parent.get_parent() as Node3D
		origin = layout.transform * origin
		var radius := float(marker.get_meta("radius"))
		var ratio := float(marker.get_meta("scale"))
		var rate := float(marker.get_meta("rate"))
		var species:=str(marker.get_meta("species",marker.name))
		var visitor:=not marker.has_meta("count")
		var lane: Array[Dictionary]=[]
		var count:=int(marker.get_meta("count",1))
		for i in count:
			var item:={"node":null,"species":species,"origin":origin,"radius":radius,"rate":rate,
				"size":ratio if visitor else ratio*(.94+.05*float(i%3)),"visitor":visitor,
				"phase":float(marker.get_meta("phase",0)) if visitor else float(i)*TAU/count}
			lane.append(item)
			if visitor: _visitors.append(item)
			else: _fish.append(item)
		var area:=Rect2(Vector2(origin.x,origin.z),Vector2.ZERO).grow(radius)
		stream.add("Fish/"+marker.name,area,_enter_lane.bind(lane),FISH+species+".glb",stream.LIFE,_exit_lane.bind(lane))

func _register_shelf_school() -> void:
	# Reuse the Reef's swimming animation, lifecycle and material. Keep
	# this little shoal local and separate from the mission fish roster.
	var lane: Array[Dictionary]=[]
	for i in 3:
		lane.append({"node":null,"species":"BlueTang","origin":Vector3(-83,-6.2,62),
			"radius":3.6,"rate":.38,"size":.85,"visitor":false,"phase":TAU*i/3.})
	stream.add("ShelfFish",Rect2(-87,58,8,8),_enter_lane.bind(lane),
		FISH+"BlueTang.glb",Vector3(28,33,42),_exit_lane.bind(lane))

func _disable_shadows(node: Node3D) -> void:
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _asset(path: String, at: Vector3, size: float, phase: float) -> Node3D:
	return _spawn(load(path) as PackedScene,at,size,phase)

func _spawn(packed: PackedScene, at: Vector3, size: float, phase: float) -> Node3D:
	var node:=packed.instantiate() as Node3D
	if node==null:return null
	node.position=at
	node.set_meta("art_source",packed.resource_path.get_file())
	node.scale=Vector3.ONE*size
	_disable_shadows(node)
	for mesh: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		mesh.visibility_range_begin = 1.4
	add_child(node)
	# Stagger strokes even when the school turns as a group.
	var animator := node.get_node("AnimationPlayer") as AnimationPlayer
	animator.speed_scale = 1.0 + .08 * sin(phase)
	animator.play(&"Swim")
	animator.seek(phase / TAU * animator.current_animation_length, true)
	return node

func _enter_lane(model: PackedScene,lane: Array[Dictionary]) -> Node3D:
	for item in lane:
		var fish:=_spawn(model,item.origin,item.size,item.phase)
		item.node=fish
		if item.visitor: fish.set_meta("reef_visitor",item.species)
		else: fish.set_meta("reef_fish",true)
		_swimming.append(item)
		_place_fish(item)
	return null

func _exit_lane(lane: Array[Dictionary]) -> void:
	for item in lane:
		_swimming.erase(item)
		item.node.queue_free()
		item.node=null

func _place_fish(a: Dictionary) -> void:
	var n: Node3D=a.node
	var theta: float=_elapsed*a.rate+a.phase
	var baseline: Vector3=a.origin
	var tangent:=Vector3(-sin(theta),0,cos(theta)*BW)
	var beat: float=(theta if a.visitor else theta*2.0)+a.phase
	var height:=.35 if a.visitor else .21
	n.position=baseline+Vector3(cos(theta)*a.radius,height*sin(beat),sin(theta)*a.radius*BW)
	n.rotation=Vector3((-.05 if a.visitor else -.11)*cos(beat),atan2(tangent.x,tangent.z),.045 if a.visitor else .09)

func _advance_lanes(delta: float) -> void:
	_elapsed += delta
	_fish_tick += delta
	if _fish_tick >= 1.0/30.0:
		_fish_tick = fmod(_fish_tick, 1.0/30.0)
		for fish in _swimming: _place_fish(fish)
