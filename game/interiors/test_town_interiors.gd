extends SceneTree
## --headless --fixed-fps 60 --script res://game/interiors/test_town_interiors.gd
## -- --interiors-stream --town-stream --library-stream --airfield-stream --woods-full --ferry-stream
var failures := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _run() -> void:
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town = current_scene
	var link = town.interiors
	var walker = town.player
	var camera = town.camera
	var outside = walker.get_parent()
	var previous_room: WeakRef
	var previous_space: WeakRef
	for i in 24: await physics_frame
	_check(link.room==null,"Do not prepare a room at spawn")
	for key in link.NAMES:
		var frame = link.frames[key]
		walker.global_position = frame.to_global(Vector3(0,.06,1.45))
		town.restore_walking_camera(frame.rotation.y)
		for i in 30: await physics_frame
		if previous_room:
			_check(not previous_room.get_ref() and not previous_space.get_ref(),"Retire previous room and collision before "+key)
		_check(link.id==key and link.space==null and link._paths.is_empty(),"No work on approach to "+key)
		if key=="museum":
			_check(ResourceLoader.has_cached("res://game/firefly/bugs/lobby.gd"),"Shared lobby script prepared")
			_check(not ResourceLoader.has_cached("res://game/firefly/bugs/atrium.glb"),"Keep atrium behind the door")
		if key in ["cafe","vet","bank","museum"]:
			town._interact()
			# The Museum can finish in four steps with the Woods scripts resident.
			for i in (2 if key=="museum" else 5): await physics_frame
			_check(link.swing>0. and not frame.stop.disabled and not link.inner,"Latch before passable at "+key)
			walker.global_position = frame.to_global(Vector3(0,.06,4.))
			for i in 5: await physics_frame
			_check(not link.opening and link.swing==0. and link._assets.is_empty() and link.space==null,"Cancel partial preparation at "+key)
			walker.global_position = frame.to_global(Vector3(0,.06,1.45))
			for i in 5: await physics_frame
		if key=="cafe":
			town._interact()
			for i in 90: await physics_frame
			_check(link.inner!=null and link.swing==1. and frame.stop.disabled,"Cafe ready after retry")
			walker.touch_motion = Vector2.UP
			for i in 12: await physics_frame
			_check(link.inside,"Step through")
			_check(link.camera_across and frame.screen.visible,"Follow through live Cafe door")
			walker.touch_motion = Vector2.DOWN
			for i in 32: await physics_frame
			walker.touch_motion = Vector2.ZERO
			for i in 24: await physics_frame
			_check(not link.inside and link.swing==0. and not link.camera_across,"Reverse through the open door")
			# A manually selected first-person camera stays with the player.
			town.first_person = true
			walker.global_position = frame.to_global(Vector3(0,.06,1.45))
			for i in 5: await physics_frame
			town._interact()
			for i in 60: await physics_frame
			walker.touch_motion = Vector2.UP
			for i in 12: await physics_frame
			_check(link.inside and not link.camera_across and not town.arena_avatar.visible and town.camera_distance==0.,"Keep first person through Cafe")
			walker.touch_motion = Vector2.DOWN
			for i in 32: await physics_frame
			walker.touch_motion = Vector2.ZERO
			for i in 24: await physics_frame
			town.first_person = false
			walker.global_position = frame.to_global(Vector3(0,.06,1.45))
			town.restore_walking_camera(frame.rotation.y)
			for i in 5: await physics_frame
		if failures: break
		for enter in [true,false]:
			if not enter:
				walker.position = Vector3(0,.07,link.inner.position.z-1.65)
				town.restore_walking_camera(PI)
				for i in 5: await physics_frame
			_check(town._interaction_text().begins_with("Open"),"Prompt at "+key)
			var before: Vector3 = camera.global_position
			town._interact()
			if enter:
				for i in 6: await physics_frame
				_check(link.swing>0. and not frame.stop.disabled,"Latch holds at "+key)
			for i in (90 if enter else 30): await physics_frame
			_check(link.swing==1. and link._source().screen.visible,"Open view at "+key)
			var view : WeakRef = weakref(link._view)
			var window : WeakRef = weakref(link._window)
			_check(link._window.world_3d==town.get_world_3d() and link._window.render_target_update_mode==SubViewport.UPDATE_WHEN_VISIBLE,"Only project visible door in shared world "+key)
			_check(root.get_camera_3d()==camera,"Retain main lens "+key)
			if town.shared_world:
				_check(town.shared_world.stream_eye().is_equal_approx(camera.global_position),"Preview cannot steer stream "+key)
			_check(camera.global_position.distance_to(before)<.08 and town.arena_avatar.visible,"Hold view while opening "+key)
			walker.touch_motion = Vector2.UP
			for i in 32:
				await physics_frame
				_check(town.arena_avatar.visible,"Keep shoulder view through "+key)
			walker.touch_motion = Vector2.ZERO
			for i in 26: await physics_frame
			_check(town.current_zone_id()==(key if enter else "town"),"Zone at "+key)
			_check(not link.camera_across and town.arena_avatar.visible and camera.global_position.distance_to(walker.global_position)<6.,"Camera followed into "+town.current_zone_id())
			_check(link.inside==enter and link.hud.visible==enter,"Room UI at "+key)
			_check(walker.get_parent()==(link.space if enter else outside),"Room coordinates at "+key)
			_check(walker==town.player and camera==town.camera and walker.is_on_floor(),"Continuity at "+key)
			_check(not link._window and not link._glass and not window.get_ref() and not view.get_ref(),"Release viewport and lens at "+key)
			_check(not frame.screen.material_override and not link.inner.screen.material_override and not frame.screen.visible and not link.inner.screen.visible,"No stale doorway texture at "+key)
			_check(link.space.visible==enter,"No closed room drawn from outside "+key)
			_check(link.swing==0. and not frame.stop.disabled,"Close behind player at "+key)
			if failures: break
		previous_room = weakref(link.room)
		previous_space = weakref(link.space)
		print(key," checked")
		if failures: break
	walker.position = Vector3(0,.04,2)
	for i in 60: await physics_frame
	_check(link.room==null,"Unload after leaving")
	print("Town interiors failures: ",failures)
	quit(1 if failures else 0)
