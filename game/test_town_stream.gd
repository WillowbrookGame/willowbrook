extends SceneTree
## Run with --headless --script res://game/test_town_stream.gd -- --town-stream
const LAYOUT := preload("res://game/town_layout.gd")
const STREAM := preload("res://game/town_stream.gd")
var failures := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override", "")
	set_meta("fishing_save_override", "")
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func run() -> void:
	var layout := LAYOUT.new()
	root.add_child(layout)
	var stream := layout.get_node_or_null("TownStream") as STREAM
	if not stream:
		push_error("Missing TownStream. Pass -- --town-stream and check the roof and distance caches.")
		quit(1)
		return
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	stream.set_process(false)
	await process_frame
	await process_frame
	var physics := layout.find_children("*","CollisionObject3D",true,false)
	var visited := {}
	var first_count := -1
	for lap in 2:
		for target in stream.sites:
			camera.position = target.center
			for step in stream.sites.size()+1:
				var before := stream.loads
				stream._process(0)
				check(stream.loads-before <= 1, "Too many loads in a frame")
				if stream.previous == camera.position: break
			await process_frame
			check(target.detailed, "Missing detail at " + str(target.center))
			if target.near:
				visited[target.slot] = true
				check(target.near.scene_file_path == target.slot.model_path, "Wrong model")
				var bounds := target.far.global_transform * target.far.get_aabb()
				for part: MeshInstance3D in target.near.find_children("*","MeshInstance3D",true,false):
					var tolerance := bounds.grow(.05)
					for point in part.global_transform * part.mesh.get_faces():
						if not tolerance.has_point(point):
							check(false, "Silhouette mismatch " + target.slot.model_path)
							break
			for site in stream.sites:
				check(site.far.visible != site.detailed, "Expected exactly one view")
				if site.slot:
					check(is_instance_valid(site.near) == site.detailed, "Orphaned model")
				for piece in site.pieces:
					check(piece.visible == site.detailed, "Trim visibility")
		camera.position = Vector3(0, 20, 200)
		for step in stream.sites.size()+1: stream._process(0)
		await process_frame
		await process_frame
		check(stream.loads == stream.releases, "Unbalanced releases")
		check(layout.find_children("*","CollisionObject3D",true,false) == physics, "Physics changed")
		var count := layout.find_children("*","MeshInstance3D",true,false).size()
		if lap == 0: first_count = count
		check(count == first_count, "Growing mesh count")
	check(visited.size() == 52, "Check all 52 visual placements")
	if not failures: print("PASS Town stream sites ", stream.sites.size(), " loads ", stream.loads, " releases ", stream.releases)
	layout.free()
	camera.free()
	quit(failures)
