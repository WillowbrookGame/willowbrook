extends SceneTree
## Run with --headless --fixed-fps 60 --script res://game/airfield/test_link.gd
## -- --airfield-stream --town-stream --woods-full --ferry-stream
const TEST = preload("res://game/airfield/test_airfield.gd")
var failures := 0


func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _run() -> void:
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town = current_scene
	var link = town.air_link
	var walker = town.player
	var camera = town.camera
	_check(link.field==null,"No field at boot")
	walker.position = Vector3(-37.8,.1,-22)
	await process_frame
	var gate: Vector3 = town.get_node("AirMail").global_position
	var held: Vector3 = link.constrain(gate+Vector3.BACK,gate+Vector3.FORWARD,walker.world_bounds)
	_check(held.z>gate.z and not link.inside,"Never enter missing ground during preparation")
	for i in 55: await process_frame
	_check(link._ready_to_walk and not link.inside,"Prepared outside the gate")
	walker.held.up = true
	for i in 780:
		await physics_frame
		if town._interaction_text()=="Choose flight": break
	walker.held.clear()
	_check(link.inside and walker.is_on_floor() and walker==town.player and town.camera==camera,"Seamless walk to plane")
	town._interact()
	var field = link.field
	_check(field.display.board,"Ticket board")
	field._board(false)
	_check(not walker.movement_locked,"Cancel unlocks walking")
	for letter in field.get_node("LostMail").get_children():
		walker.global_position = letter.global_position
		field._tick_mail()
	_check(field.display.letters==5,"Five letters")
	walker.global_position = field.get_node("Field/Plane").global_position+Vector3(0,.05,4)
	for route in 3:
		town._interact()
		_check(field.display.board and field.display.selected==route,"Next ticket")
		field._launch()
		for i in 5700:
			walker.gamepad_motion = TEST.pilot(field.flight)
			field._physics_process(1./60)
			if not field.airborne(): break
		_check(field.display.passed==route+1,"Earn one stamp per course")
	for i in 180: field._physics_process(1./60)
	_check(not field._award.active and field.display.selected==3,"Pilot license")
	town._interact()
	field._launch()
	for i in 400:
		walker.gamepad_motion = Vector2.UP
		field._physics_process(1./60)
	field._land()
	for i in 490:
		if not field.airborne(): break
		field._physics_process(1./60)
	_check(not field.airborne() and field.display.passed==3 and town.camera==camera,"Free flight return")
	walker.gamepad_motion = Vector2.ZERO
	walker.held.down = true
	for i in 690:
		await physics_frame
		if walker.position.z>-41.: break
	walker.held.clear()
	_check(not link.inside and walker.position.z>-42.,"Walk back")
	walker.position = Vector3(0,.1,0)
	for i in 12: await process_frame
	_check(link.field==null and not walker.trail_boundary.is_valid(),"Reclaimed field")
	walker.position = gate+Vector3(0,.1,2.25)
	link._fail()
	_check(town._interaction_text()=="To the airfield","Original travel after preparation failure")
	_check(town.get_node("DashDepot").visible,"Dash stays available on failure")
	town.queue_free()
	for i in 6: await process_frame
	if not failures: print("AIRFIELD_LINK_PASSED")
	quit(1 if failures else 0)
