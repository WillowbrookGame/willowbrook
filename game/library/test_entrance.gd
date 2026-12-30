extends SceneTree
## Exercise the connected Library with a disposable in-memory player.
var failures := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town = current_scene
	var link = town.library_link
	var walker = town.player
	var camera = town.camera
	if not link:
		push_error("Run with -- --town-stream --library-stream")
		quit(1)
		return
	_check(not link.room and not link.failed, "The Library should start empty")
	walker.position = Vector3(-16,.1,-17)
	town.restore_walking_camera(0.)
	for i in 30: await physics_frame
	_check(link.pieces.is_empty() and not link.room and not link._preparing,"No Library work on approach")
	town._interact()
	for i in 4: await physics_frame
	_check(link.swing>0. and not link.gate.disabled,"Library latch while loading")
	walker.position = Vector3(-16,.1,-14)
	for i in 4: await physics_frame
	_check(link.swing==0. and not link.opening and not link._preparing and link.pieces.is_empty(),"Cancel Library load")
	walker.position = Vector3(-16,.1,-17)
	for i in 6: await physics_frame
	link.set_process(false)
	town._interact()
	walker.held.up = true
	for i in 35: await physics_frame
	_check(link.opening and not link.gate.disabled and walker.position.z > -19.1, "Wait at a solid gate")
	link.set_process(true)
	for i in 100:
		await physics_frame
		_check(town.arena_avatar.visible,"Stay in third person entering Library")
		if walker.position.z < -23.5: break
	walker.held.clear()
	for i in 38: await physics_frame
	_check(link.inside and town.current_zone_id()=="library" and walker.is_on_floor(),"Enter from Town")
	_check(town._interaction_text()=="Talk to the librarian" and link.hud.visible,"Librarian and room HUD")
	_check(link.swing == 0. and not link.gate.disabled,"Latch behind player")
	walker.held.down = true
	for i in 100:
		await physics_frame
		if town._interaction_text()=="Open door": town._interact()
		if walker.position.z > -15.: break
	walker.held.clear()
	for i in 30: await physics_frame
	_check(town.current_zone_id()=="town" and link.swing==0. and not link.hud.visible,"Leave on foot")
	_check(not link.room.visible and not link.room.can_process(),"Closed Library is dormant")
	_check(town.player==walker and town.camera==camera and not town.changing,"Preserve the walker and camera")
	walker.position = Vector3(-16,.1,9)
	var old = weakref(link.room)
	for i in 5: await process_frame
	_check(not link.room and not old.get_ref() and link.pieces.is_empty(),"Unload the room and HUD")
	walker.position = Vector3(-16,.1,-17)
	link.failed = true
	for i in 6: await physics_frame
	_check(town._interaction_text()=="Enter Willowbrook Library" and not link.gate.disabled,"Offer normal travel after load failure")
	town._interact()
	_check(town.changing,"Fallback routes to the original room")
	if failures == 0: print("PASS: delayed door, walk both ways, HUD, release and fallback")
	quit(1 if failures else 0)
