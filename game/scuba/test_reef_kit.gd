extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	await physics_frame
	await physics_frame
	var world := current_scene
	var layout: Node3D = world.art.get_node("ReefLayout")
	for path in ["Seabed/Slope/Model","ReefGardensArt","Gate/CoralArch/Model","Wreck/Cockpit/Model","BluewaterArt"]:
		var prop := layout.get_node(path)
		if prop.find_children("*","MeshInstance3D",true,false).size() != 1:
			push_error("Reef batch should be one mesh: " + path)
			quit(1)
			return
	var space: PhysicsDirectSpaceState3D = world.diver.get_world_3d().direct_space_state
	var below := PhysicsRayQueryParameters3D.create(Vector3(-21.65,-15.55,-21),Vector3(-21.65,-15.55,-24.6),1)
	var roof := PhysicsRayQueryParameters3D.create(Vector3(-21.65,-15.8,-23.22),Vector3(-21.65,-11.8,-23.22),1)
	if not space.intersect_ray(below).is_empty() or space.intersect_ray(roof).get("collider") != layout.get_node("OverhangShelfBody"):
		push_error("Bluewater shelf must be solid above the clear swim-through.")
		quit(1)
		return
	for side in ["Left","Right"]:
		var fin: Node3D = world.avatar.find_child(side+"DiveFin",true,false)
		if not is_instance_valid(fin) or not fin.scene_file_path.ends_with("/molded-dive-fin.glb"):
			push_error("Diver must wear the approved shop fin geometry.")
			quit(1)
			return
	print("PASS: Reef terrain, landmarks and wearable art; Bluewater overhang is solid with open swim-through.")
	quit(0)
