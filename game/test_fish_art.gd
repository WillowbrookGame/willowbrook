extends SceneTree
## Run after a clean Godot import. Verify real skin poses and all book/catch mappings.
const FISHING := preload("res://game/fishing_game.gd")
const LANDING := preload("res://game/fishing_landing.gd")
const PHOTOS := preload("res://game/scuba/reef_photos.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, detail: String) -> void:
	if not ok:
		push_error(detail)
		failures += 1


func _run() -> void:
	var paths := {}
	_check(FISHING.CATALOG.size() == 35 and PHOTOS.CATALOG.size() == 8, "Catalog sizes")
	for item: Dictionary in FISHING.CATALOG:
		var id := String(item.id)
		_check(item.model.get_file().get_basename().to_lower() == id, id + " model name")
		_check(not paths.has(id), id + " duplicate species")
		paths[id] = item.model
		var thumb := load(PHOTOS.THUMB_PATH + id + ".png") as Texture2D
		_check(thumb != null and thumb.get_size() == Vector2(192, 128), id + " portrait")
		var catch := LANDING.new()
		root.add_child(catch)
		if not catch.setup(item, Vector3(3, 0, -5)):
			_check(false, id + " cannot land")
			catch.free()
			continue
		var player := catch.model.get_node("AnimationPlayer") as AnimationPlayer
		var rig := catch.model.get_node("Skeleton3D") as Skeleton3D
		var mesh := rig.get_child(0) as MeshInstance3D
		_check(mesh.skin != null and mesh.mesh.get_surface_count() == 1, id + " skin")
		var bounds := mesh.get_aabb()
		_check(bounds.get_center().length() < .001, id + " neutral pose centered")
		_check(absf(bounds.size[bounds.size.max_axis_index()] - 1.) < .001, id + " neutral size")
		var material := mesh.mesh.surface_get_material(0) as StandardMaterial3D
		_check(material.vertex_color_use_as_albedo and material.albedo_texture != null, id + " paint")
		_check(player.current_animation == &"Catch", id + " landing clip")
		var joints := [&"Spine", &"Peduncle", &"Tail", &"TailTip", &"PectoralL", &"PectoralR", &"Dorsal", &"Mouth"]
		if id == "anglerfish":
			joints.append(&"Lantern")
		for clip in [&"Catch", &"Swim"]:
			if not player.has_animation(clip):
				_check(false, "%s missing %s" % [id, clip])
				continue
			_check(player.get_animation(clip).loop_mode == Animation.LOOP_LINEAR, id + " loop")
			player.play(clip)
			player.seek(0, true)
			var mouth := catch.mouth()
			for bone in joints:
				var index := rig.find_bone(bone)
				if index < 0:
					_check(false, id + " missing " + bone)
					continue
				player.seek(0, true)
				var before := rig.get_bone_pose_rotation(index)
				player.seek(player.current_animation_length * .23, true)
				_check(not before.is_equal_approx(rig.get_bone_pose_rotation(index)),
						"%s %s motion in %s" % [id, bone, clip])
			_check(mouth.distance_to(catch.mouth()) > .001, id + " line follows the jaw")
			_check(catch.to_local(mouth).z > 0, id + " snout faces forward")
		catch.free()

	_check_portrait_landing()

	# Run the real wildlife lanes without starting diver controls, saves or audio.
	var reef := preload("res://game/scuba/reef.tscn").instantiate()
	var art := reef.get_node("ReefArt")
	reef.remove_child(art)
	reef.free()
	root.add_child(art)
	var seen := {}
	for fish in art._fish + art._visitors:
		var entry := PHOTOS.entry_for_id(fish.species)
		if entry.is_empty():
			_check(false, "Missing Reef Photo " + fish.species)
			continue
		seen[entry.id] = true
		_check(fish.node.scene_file_path == paths[entry.id], entry.name + " reef model")
		var swimmer := fish.node.get_node("AnimationPlayer") as AnimationPlayer
		_check(swimmer.is_playing() and swimmer.current_animation == &"Swim", entry.name + " swims")
	_check(seen.size() == PHOTOS.CATALOG.size(), "All Reef Photos have living subjects")
	art.free()
	if failures == 0:
		print("PASS 35 rigged catches, animated mouth anchors, matching portraits and 8 reef species")
	quit(failures)


func _check_portrait_landing() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(360, 640)
	root.add_child(view)
	var camera := Camera3D.new()
	camera.fov = 62.0
	view.add_child(camera)
	var body := CharacterBody3D.new()
	view.add_child(body)
	# Check both shoulders and first person with the longest catch.
	for shoulder in [-1, 0, 1]:
		var first_person: bool = shoulder == 0
		camera.position = Vector3(0, 1.59, -.12) if first_person else Vector3(.7*shoulder, 1.78, 3.85)
		var landed := LANDING.new()
		view.add_child(landed)
		if landed.setup(FISHING.CATALOG.back(), Vector3(5, 0, -11)):
			landed.advance(1.7, body, camera, first_person)
			for end in [Vector3.FORWARD, Vector3.BACK]:
				var point := camera.unproject_position(landed.model.to_global(end * .5))
				_check(view.get_visible_rect().has_point(point), "Portrait catch clipped at %s" % point)
		else:
			_check(false, "Could not load the largest catch")
		landed.free()
	view.free()
