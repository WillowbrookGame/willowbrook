extends SceneTree
## Covers the Christmas branch's art-only evergreen substitutions.
const SPECIES := ["res://game/trees/silver-spruce.glb","res://game/trees/ridge-cedar.glb"]
var failures := 0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok:
		failures += 1
		push_error(note)

func check_grove(node: Node3D, total: int) -> void:
	var seen := {SPECIES[0]:0,SPECIES[1]:0}
	for item: Node3D in node.find_children("*","Node3D",true,false):
		var source := item.scene_file_path
		if not item.name.begins_with("Pine") or source.is_empty(): continue
		check(seen.has(source),"Legacy evergreen remains: "+source)
		if not seen.has(source): continue
		seen[source] += 1
		var models := item.find_children("*","MeshInstance3D",true,false)
		if item is MeshInstance3D: models.push_front(item)
		check(models.size()==1,"%s should stay one mesh" % item.name)
		check(item.find_children("*","CollisionShape3D",true,false).is_empty(),"%s must not add a flight collider" % item.name)
		if models.size()==1:
			var mesh := models[0] as MeshInstance3D
			var mat := mesh.mesh.surface_get_material(0) as StandardMaterial3D
			check(mat != null and mat.vertex_color_use_as_albedo,"%s should show the authored colors" % item.name)
	check(seen[SPECIES[0]]+seen[SPECIES[1]]==total and seen[SPECIES[0]]>0 and seen[SPECIES[1]]>0,"Expected %d spruce and cedar anchors; got %s" % [total,seen])

func run() -> void:
	change_scene_to_file("res://game/skyhill/skyhill.tscn")
	await scene_changed
	for i in 6: await physics_frame
	var world := current_scene as Node3D
	var section := world.get_node("Scenery") as Node3D
	check_grove(section,50)
	var anchor := section.get_node("Pine0") as Node3D
	check(anchor.position.is_equal_approx(Vector3(-32,.02,-89)),"Valley pine anchor kept")
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		var camera := Camera3D.new()
		world.add_child(camera)
		camera.fov=60.0
		camera.position=Vector3(-22,5,-92)
		camera.look_at(Vector3(-43,5,-119))
		camera.make_current()
		for hud: CanvasLayer in world.find_children("*","CanvasLayer",true,false): hud.hide()
		await RenderingServer.frame_post_draw
		var p := "user://willowbrook-skyhill-evergreens.png"
		check(root.get_texture().get_image().save_png(p)==OK,"Skyhill render could not be saved")
		print("TREE_CAPTURE ",ProjectSettings.globalize_path(p))
	var trail := preload("res://game/skyhill/town_trailhead.tscn").instantiate() as Node3D
	root.add_child(trail)
	check_grove(trail,9)
	trail.queue_free()
	if failures==0: print("PASS Skyhill evergreen scenery: 44 valley, six East Basin, nine Town trailhead; palettes and no new colliders.")
	quit(1 if failures else 0)
