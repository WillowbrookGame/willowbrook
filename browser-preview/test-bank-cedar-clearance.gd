extends SceneTree
## Keep the full canopy and trunk out of the elevator approach, shaft and exterior camera space.
const SCENERY := preload("res://game/town_scenery.tscn")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var scenery := SCENERY.instantiate() as Node3D
	root.add_child(scenery)
	var bank := scenery.get_node("ShopsAndLots/WillowBank") as Node3D
	var cedar := scenery.get_node("Trees/Tree_12") as Node3D
	var origin := bank.global_position
	var corridor := AABB(origin+Vector3(3.65,-.2,-1.45),Vector3(9.5,16.0,5.75))
	var canopy := AABB()
	var first := true
	for mesh: MeshInstance3D in cedar.find_children("*","MeshInstance3D",true,false):
		var box := mesh.global_transform*mesh.get_aabb()
		canopy = box if first else canopy.merge(box)
		first = false
	var trunk := cedar.get_node("SolidBody/CollisionShape3D1") as CollisionShape3D
	var trunk_box := trunk.shape as BoxShape3D
	var trunk_bounds := trunk.global_transform*AABB(-trunk_box.size*.5,trunk_box.size)
	var crown := cedar.get_node_or_null("Art/TreeCrown") as Node3D
	var ok := not first and crown != null and crown.scene_file_path.ends_with("/ridge-cedar.glb") \
		and not canopy.intersects(corridor) and not trunk_bounds.intersects(corridor) \
		and canopy.end.z < corridor.position.z-1.0
	if ok:
		print("PASS Bank cedar: full canopy and trunk clear the elevator corridor; rear clearance %.2f m." % (corridor.position.z-canopy.end.z))
	else:
		push_error("Bank cedar overlaps the planned lift approach or the wrong tree was loaded. Cedar %s, corridor %s" % [canopy,corridor])
	scenery.free()
	quit(0 if ok else 1)
