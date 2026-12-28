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
	for i in 24: await physics_frame
	_check(link.room==null,"Do not prepare a room at spawn")
	for key in link.NAMES:
		var frame = link.frames[key]
		walker.global_position = frame.to_global(Vector3(0,.06,1.45))
		town.restore_walking_camera(frame.rotation.y)
		for i in 30: await physics_frame
		if key=="cafe":
			_check(link.id==key and link.space==null and link._paths.is_empty(),"No Cafe work on approach")
			town._interact()
			for i in 5: await physics_frame
			_check(link.swing>0. and not frame.stop.disabled and not link.inner,"Latch before passable")
			walker.global_position = frame.to_global(Vector3(0,.06,4.))
			for i in 5: await physics_frame
			_check(not link.opening and link.swing==0. and link._assets.is_empty(),"Cancel partial preparation")
			walker.global_position = frame.to_global(Vector3(0,.06,1.45))
			for i in 5: await physics_frame
			town._interact()
			for i in 90: await physics_frame
			_check(link.inner!=null and link.swing==1. and frame.stop.disabled,"Cafe ready after retry")
			walker.touch_motion = Vector2.UP
			for i in 12: await physics_frame
			_check(link.inside,"Step through")
			walker.touch_motion = Vector2.DOWN
			for i in 32: await physics_frame
			walker.touch_motion = Vector2.ZERO
			for i in 24: await physics_frame
			_check(not link.inside and link.swing==0.,"Reverse through the open door")
			walker.global_position = frame.to_global(Vector3(0,.06,1.45))
			for i in 5: await physics_frame
		_check(link.id==key and link.inner!=null and not link.hud.visible,"Prepare "+key)
		if failures: break
		for enter in [true,false]:
			if not enter:
				walker.position = Vector3(0,.07,link.inner.position.z-1.65)
				town.restore_walking_camera(PI)
				for i in 5: await physics_frame
			_check(town._interaction_text().begins_with("Open"),"Prompt at "+key)
			town._interact()
			for i in (90 if key=="cafe" and enter else 30): await physics_frame
			_check(link.swing==1. and link._source().screen.visible,"Open view at "+key)
			walker.touch_motion = Vector2.UP
			for i in 32: await physics_frame
			walker.touch_motion = Vector2.ZERO
			for i in 26: await physics_frame
			_check(town.current_zone_id()==(key if enter else "town"),"Zone at "+key)
			_check(link.inside==enter and link.hud.visible==enter,"Room UI at "+key)
			_check(walker.get_parent()==(link.space if enter else outside),"Room coordinates at "+key)
			_check(walker==town.player and camera==town.camera and walker.is_on_floor(),"Continuity at "+key)
			_check(link.swing==0. and not frame.stop.disabled,"Close behind player at "+key)
			if failures: break
		print(key," checked")
		if failures: break
	walker.position = Vector3(0,.04,2)
	for i in 60: await physics_frame
	_check(link.room==null,"Unload after leaving")
	print("Town interiors failures: ",failures)
	quit(1 if failures else 0)
