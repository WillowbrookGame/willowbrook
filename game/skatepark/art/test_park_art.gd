extends SceneTree
## Run with --headless --fixed-fps 60 --script res://game/skatepark/art/test_park_art.gd
const PARK := preload("../skatepark_preview.tscn")
const SUMMER := preload("skatepark_summer.tscn")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var original := PARK.instantiate()
	var original_msaa := root.msaa_3d
	var preview := SUMMER.instantiate()
	root.add_child(preview)
	await _settle()
	var layout := preview.get_node("SkateParkLayout")
	var base := original.get_node("SkateParkLayout")
	var expected := base.find_children("*","CollisionShape3D",true,false)
	_check(expected.size() == layout.find_children("*","CollisionShape3D",true,false).size(), "Same collider count")
	for shape: CollisionShape3D in expected:
		var path := base.get_path_to(shape)
		var other := layout.get_node(path) as CollisionShape3D
		_check(other.shape == shape.shape and other.global_transform.is_equal_approx(_relative(shape,base)), str(path))
	_check(not layout.get_node("Arrival/ParkSign").visible and base.get_node("Arrival/ParkSign").visible,"Gate art is instance-local")
	_check(base.get_node("Warmup/WarmupPaving").material_override == null and base.get_node("Warmup/WarmupPaving").get_surface_override_material(0) == null, "Shared paving mesh is untouched")
	_check(preview.camera.global_position.z > 27.0,"Camera clears the invisible path end")
	_check_surfaces(layout)
	_check_entry(layout,base)
	_check_signs(layout)
	for key in [KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_1]:
		_key(preview,key)
		await _settle()
		_check(preview.player.is_on_floor() and not preview.skating, "Walkable stop %s" % key)
		_key(preview,KEY_E)
		await _settle()
		_check(preview.skating, "Can mount at %s" % key)
	_key(preview,KEY_F1)
	_check(not preview.get_node("PreviewHUD").visible, "Hide controls")
	_key(preview,KEY_F1)
	_check(preview.get_node("PreviewHUD").visible, "Restore controls")
	preview.queue_free()
	original.free()
	await process_frame
	_check(root.msaa_3d == original_msaa, "Viewport setting restored")
	if not failures: print("SUMMER_PREVIEW_PASSED")
	quit(1 if failures else 0)

func _check_surfaces(layout: Node) -> void:
	var plaza: ShaderMaterial = layout.get_node("Ground/MainSlab/Mesh").get_surface_override_material(0)
	var ramp: ShaderMaterial = layout.get_node("HalfPipeCourt/HalfPipeFlat/Mesh").material_override
	var basin: ShaderMaterial = layout.get_node("PoolCourt/DrainedPool/Basin/Mesh").material_override
	_check(plaza.shader == ramp.shader and plaza.shader == basin.shader, "Painted surfaces share one shader")
	_check(plaza.get_shader_parameter("surface") == 0 and ramp.get_shader_parameter("surface") == 1
		and basin.get_shader_parameter("surface") == 2, "Each surface selects its own pattern")
	_check(ramp.get_shader_parameter("flat_bottom") == true and plaza.get_shader_parameter("zone") == 0,
		"Ramp and court keep their own material parameters")

func _check_entry(layout: Node, base: Node) -> void:
	var plaza: MeshInstance3D = layout.get_node("Ground/MainSlab/Mesh")
	var path: MeshInstance3D = layout.get_node("Ground/EntrancePath/Mesh")
	var a := plaza.global_transform * plaza.get_aabb()
	var b := path.global_transform * path.get_aabb()
	_check(is_equal_approx(a.end.z,b.position.z) and is_equal_approx(a.end.y,b.end.y),"Pavement meets flush without overlapping")
	_check(path.mesh != base.get_node("Ground/EntrancePath/Mesh").mesh,"Path trim is local to the active instance")
	var direction := layout.find_child("TownDirection", true, false) as Label3D
	_check(direction != null and not direction.double_sided and direction.global_basis.z.z < 0.0,
		"Return direction faces into the park")
	var npc := layout.get_node("Arrival/GateNPC")
	_check(npc.get_node("Riley").get_meta("npc_role") == "riley" and npc.get_node("NameTag").text == "Riley","Riley is at the gate")
	_check(base.get_node("Arrival/GateNPC").get_child_count() == 0,"No extra Riley in the original layout")

func _check_signs(layout: Node) -> void:
	var signs := layout.find_children("Wayfinder","Node3D",true,false)
	_check(signs.size() == 5,"All five directions are mounted")
	for sign: Node3D in signs:
		for name in ["Front","Back"]:
			var label: Label3D = sign.get_node(name)
			var bounds := label.transform * label.get_aabb()
			_check(absf(bounds.get_center().x) + bounds.size.x*.5 < 1.09,"%s stays clear of the rivets" % label.text)
			_check(absf(bounds.get_center().x) - bounds.size.x*.5 > -.70,"%s stays clear of the sun" % label.text)
			_check(absf(label.position.z) > .07 and not label.double_sided,"%s faces outward" % label.text)
		var post := sign.get_parent().get_parent().get_node_or_null("WayfinderPost/Mesh") as MeshInstance3D
		if sign.get_parent().name == "PoolSignBoard":
			post = layout.get_node("PoolCourt/PoolSignPost/Mesh")
		if post:
			var top := post.to_global(post.get_aabb().end).y
			_check(top < sign.global_position.y - .285 and top > sign.global_position.y - .368,"Post ends inside the sleeve")

func _relative(shape: Node3D, layout: Node) -> Transform3D:
	var pose := shape.transform
	var node := shape.get_parent()
	while node != layout:
		pose = node.transform * pose
		node = node.get_parent()
	return pose

func _settle() -> void:
	for i in 20: await physics_frame

func _key(park: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	park._unhandled_input(event)

func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error(what)
		failures += 1
