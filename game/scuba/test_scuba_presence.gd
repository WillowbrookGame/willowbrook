extends SceneTree
## Run alone for HUD/schema checks, or as two processes with -- host|guest <invite-file> <port>.
const SCHEMA = preload("res://game/network/browser/message_schema.gd")
const SWIM = preload("res://game/scuba/animation/swim_animation.gd")
const ACCOUNT = preload("res://game/network/browser/account_session.gd")
const PHOTOS = preload("res://game/scuba/reef_photos.gd")
const REEF = "res://game/scuba/reef.tscn"
var failures := 0
var reef: Node3D
var session: Node


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	set_meta("willowbrook_save_override","")
	var args := OS.get_cmdline_user_args()
	await _enter()
	session = root.get_node("WillowbrookSession")
	_check(session.zone=="reef" and session._bound==reef,"Native Reef binds the actual scene and body")
	if args.size() >= 3:
		await _lan(args)
	else:
		await _layout_and_schema()
	# Give the audio mixer time to release the reef loop before the test exits.
	if session.admitted: session.leave_session()
	unload_current_scene()
	for i in 15: await physics_frame
	if failures==0: print("PASS Reef "+("native LAN "+args[0] if args.size()>=3 else "schema and real HUD layout"))
	quit(failures)


func _enter() -> void:
	if change_scene_to_file(REEF)!=OK:
		_check(false,"Reef scene did not load")
		quit(1)
		return
	await scene_changed
	await process_frame
	reef=current_scene


func _layout_and_schema() -> void:
	var pose := {"id":2,"alias":"Diver","zone":"reef","x":20,"y":-28.4,"z":-61,"yaw":1,"moving":true,"grounded":false}
	var packet := {"type":"world","zone":"reef","players":[pose],"presence":[{"alias":"Diver","place":"At the reef"}]}
	_check(not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Full Reef world packet accepts a deep pose")
	pose.seaScooter="boost"
	pose.x=109
	pose.z=0
	_check(not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Boosting in Current Valley")
	pose.seaScooter="manta"
	pose.x=-91
	pose.z=-225
	_check(not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Manta ride beyond the temple")
	pose.seaScooter="impossible"
	_check(SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Unknown scooter state rejected")
	pose.erase("seaScooter")
	pose.y=-31
	_check(SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Below seabed rejected")
	pose.x=60
	pose.z=-174
	pose.y=-59
	_check(not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Inside The Deep")
	pose.y=-61
	_check(SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Below The Deep rejected")
	packet.zone="town"
	pose.zone="town"
	pose.y=-15.0
	_check(SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Town still rejects a deep pose")
	await _check_hud(null)
	reef.open_photo_book()
	_check(reef.is_book_open() and not session._zone_menu_button.visible,"Book hides native Multiplayer launcher")
	reef.close_photo_book()
	_check(session._zone_menu_button.visible,"Closing Book restores native Multiplayer launcher")
	# Replace only the test HUD session widgets; never start a second real game connection.
	for n: Node in reef.hud.get_children():
		if (n is Button and n.text=="Multiplayer (M)") or n==session._panel:
			n.queue_free()
	var account := ACCOUNT.new()
	root.add_child(account)
	account.bind_zone("reef",reef,reef.diver,reef.hud)
	_check(account._hunt_view==null,"Reef does not mount Town scavenger HUD")
	await _check_hud(account._star_badge)
	account.set_zone_book_open(reef,true)
	_check(not account._zone_menu_button.visible and not account._star_badge.visible,"Browser Book hides Account and Stars")
	account.set_zone_book_open(reef,false)
	_check(account._zone_menu_button.visible and account._star_badge.visible,"Closing Book restores Account and Stars")
	account.suspend_zone_for(reef)
	account.queue_free()


func _check_hud(stars: Control) -> void:
	for size in [Vector2i(320,568),Vector2i(360,640),Vector2i(640,360),Vector2i(1024,768),Vector2i(1600,2170),Vector2i(2560,1210)]:
		root.size=size
		await process_frame
		var hint: Label = reef.hud.get_node("SwimHint")
		if hint.visible:
			_check(root.get_visible_rect().encloses(hint.get_global_rect()), "Swim controls clipped at %s" % size)
		reef._layout(true)
		await process_frame
		var box := root.get_visible_rect()
		var scale: float = reef.sonar.factor
		var bounds: Rect2 = reef.sonar.tag_bounds(box.size / scale)
		var labels := Rect2(bounds.position * scale, bounds.size * scale).grow_individual(59*scale,14*scale,59*scale,14*scale)
		_check(box.encloses(labels),"Sonar labels stay on screen at %s" % size)
		for pad: Control in [reef.move_stick,reef.look_stick,reef.rise,reef.sink]:
			_check(not labels.intersects(pad.get_global_rect()),"Sonar overlaps %s at %s" % [pad.name,size])
		var controls: Array[Control]=[reef.photo_button,reef.book_button,reef.sonar_button,reef.depth,reef.activity_counts,reef.hud.get_node("SwimHint"),reef.back,reef.rise,reef.sink,reef.move_stick,reef.look_stick]
		if stars!=null: controls.append(stars)
		for node in reef.hud.get_children():
			if node is Button and node.text in ["Multiplayer (M)","Account"]: controls.append(node)
		for action: Control in [reef.photo_button,reef.book_button,reef.sonar_button]:
			var rect:=action.get_global_rect()
			_check(box.encloses(rect),"%s stays on-screen at %s: %s" % [action.text,size,rect])
			for other: Control in controls:
				if other!=action and other.visible:
					_check(not rect.intersects(other.get_global_rect()),"%s overlaps %s at %s" % [action.name,other.name,size])


func _lan(args: PackedStringArray) -> void:
	var port := int(args[2])
	var path := args[1]
	if args[0]=="host":
		_check(session.host_session("Reef host","127.0.0.1",port),"Host LAN on loopback")
		reef.diver.position=Vector3(-23,-16,-21)
		var file:=FileAccess.open(path,FileAccess.WRITE)
		file.store_string(session.invite_code())
		file.close()
		_check(await _until(func(): return _remote_at(-28)),"Host sees guest at 28 m in Shipwreck Bay")
		_check(await _until(_wildlife_in_sync),"Host starts the shared patrol clock")
		_check(await _until(func(): return reef.cargo.state.get("ping",{}).get("y")==-28),"Host sees the deep ping")
		_check(await _until(func(): return _remote_gear()),"Host sees animated diver wearing tank and both fins")
		var treasure: Dictionary=reef.treasures.items.filter(func(item): return not item.found)[0]
		reef.treasures.check_diver(treasure.base)
		var unpassed: Dictionary=reef.rings.rings.filter(func(item): return not item.passed)[0]
		var hoop: Node3D=unpassed.node
		reef.rings.check_diver(hoop.to_global(Vector3(0,0,-.6)))
		reef.rings.check_diver(hoop.to_global(Vector3(0,0,.6)))
		PHOTOS.record_photo("shark",reef._profile)
		var before: Vector3 = reef.diver.position
		reef.diver.position = reef.rescue.points[0]
		reef.rescue.interact()
		_check(reef.rescue.working and reef.rescue.step==0,"Host starts calming Pebble while connected")
		reef.diver.position = before
		_check(treasure.found and unpassed.passed and PHOTOS.load_discovered(reef._profile).has("shark"),"Host can complete local activities while connected")
		_check(await _until(func():
			if session._ghosts.is_empty(): return false
			var remote: Dictionary=session._ghosts.values()[0]
			return remote.node.position.x>70 and remote.animation.current_animation==SWIM.RIDE and remote.model.has_node("SeaScooter")
		),"Host sees the guest riding through Current Valley")
		_check(await _until(func():
			if session._ghosts.is_empty(): return false
			var ghost: Dictionary=session._ghosts.values()[0]
			return ghost.node.position.z< -181 and ghost.model.has_node("Manta") and ghost.model.get_node("Manta").visible
		),"Host sees a guest mounted beyond the temple")
		_check(await _until(func(): return _remote_at(-55)),"Host sees guest inside The Deep")
		_check(await _until(func(): return _remote_moving(),7.0),"Vertical-only guest swim animates; last rows %s" % str(session.rows))
		_check(await _until(func(): return reef.rescue.inlet.shielded(Vector3(24,-3,42),reef.diver.position)),"A second diver can shield Pebble from upstream")
		_check(await _until(func(): return reef.rescue.inlet.lure==0),"Friend activates the distraction in Shark Pass")
		_check(not reef.rescue.working,"Leaving Pebble releases the rescue controls")
		reef.diver.position = Vector3(-20,-3.6,23.65)
		reef.kingdom.interact()
		_check(reef.kingdom.school.active,"Host starts herding at the edge of the school")
		_check(await _until(func(): return reef.kingdom.school.center.z>31.2),"A nearby guest can move the host's school")
		reef.diver.position = before
		_check(await _until(func(): return session.rows.is_empty() and session._ghosts.is_empty()),"Guest leaving Reef removes their diver")
		_check(await _until(func(): return _remote_at(-16.0)),"Guest re-enters without stale ghost")
		_check(await _until(func(): return session.rows.is_empty() and session.roster.size()==1,15.0),"Disconnect removes guest from host roster")
	else:
		_check(await _until(func(): return FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).length()>=12),"Invite available")
		reef.diver.position=Vector3(30,-28,-63)
		_check(session.join_session("Reef guest","127.0.0.1",FileAccess.get_file_as_string(path),port),"Join LAN reef")
		_check(await _until(func(): return _remote_at(-16.0) and _remote_gear()),"Guest sees host diving at depth")
		_check(await _until(func(): return reef.cargo.signal_button.visible),"Reef ping available")
		reef.cargo.signal_button.pressed.emit()
		var initial_treasures: int=reef.treasures.found_count
		var initial_rings: int=reef.rings.passed_count
		await create_timer(.7).timeout
		_check(reef.rescue.step==0,"A friend's rescue stays independent")
		_check(reef.treasures.found_count==initial_treasures and reef.rings.passed_count==initial_rings and PHOTOS.load_discovered(reef._profile).is_empty(),"Host's discoveries do not change the guest's collection")
		reef.diver.position=reef.valley.docks[0].global_position
		reef.valley.interact()
		_check(reef.valley.riding,"Borrow while the host dives")
		reef.diver.position=Vector3(83,-7,-20)
		await create_timer(.85).timeout
		reef.valley.interact()
		var done: Dictionary=reef._profile.snapshot()
		done.city_log=262144
		done.nursery_log=4
		_check(reef._profile.commit(done),"Seed guardian ride")
		reef.city._sync(false)
		reef.nursery._refresh()
		reef.diver.position=Vector3(-22,-17,-199)
		await create_timer(.3).timeout
		reef.nursery.interact()
		_check(reef.nursery.riding,"Guest rides guardian")
		await create_timer(.93).timeout
		reef.diver.position=Vector3(64,-55,-173)
		await create_timer(.93).timeout
		reef.nursery.interact()
		reef.diver.position=Vector3(23,-13,-21)
		reef.rise.button_down.emit()
		await create_timer(1.5).timeout
		reef.rise.button_up.emit()
		_check(reef.diver.position.y > -12.0,"Local guest rises without horizontal motion")
		reef.diver.position = Vector3(24,-3,39.2)
		await create_timer(.9).timeout
		reef.diver.position = reef.rescue.inlet.VENTS[0]
		await create_timer(.75).timeout
		reef.diver.position = Vector3(-20,-3.6,26.8)
		await create_timer(1.2).timeout
		_check(not reef.kingdom.school.active and reef.kingdom.flags==0,"Helping leaves the guest's school independent")
		reef.diver.position = reef.boarding.ladder.global_position
		reef.boarding.offer()
		_check(reef.boarding.visible,"Guest can board while the host dives")
		reef.boarding.confirm()
		reef.boarding.trip.request_skip()
		await scene_changed
		_check(session.zone!="reef" and session._ghosts.is_empty(),"Returning to shop clears old Reef binding")
		await create_timer(.7).timeout
		await _enter()
		reef.diver.position=Vector3(23,-16,-21)
		_check(await _until(func(): return _remote_at(-16.0)),"Guest sees host again after re-entry")
		_check(await _until(func(): return _wildlife_in_sync() and reef.wildlife.clock>4),"Re-entry catches up to the ongoing whale crossing and patrol")
		await create_timer(.7).timeout
		session.leave_session()


func _wildlife_in_sync() -> bool:
	var stamp: float = session.reef_seconds()
	return stamp>=0 and absf(reef.wildlife.clock-stamp)<.16

func _remote_at(y: float) -> bool:
	if session.rows.size()!=1: return false
	var row: Dictionary=session.rows.values()[0]
	return absf(row.position.y-y)<.08 and session.roster.any(func(r): return r.place=="At the reef")


func _remote_gear() -> bool:
	if session._ghosts.size()!=1: return false
	var ghost: Dictionary=session._ghosts.values()[0]
	var tag:=ghost.node.get_node("VisitorName") as Label3D
	if tag.visibility_range_begin<=0.: return false
	var left: Node = ghost.model.find_child("LeftDiveFin",true,false)
	var right: Node = ghost.model.find_child("RightDiveFin",true,false)
	return ghost.model.find_child("DiveTanks",true,false)!=null \
		and left!=null and left.get_parent().bone_name=="ankle-left" \
		and right!=null and right.get_parent().bone_name=="ankle-right" \
		and ghost.animation!=null and ghost.animation.has_animation(SWIM.STROKE) \
		and ghost.companion==null


func _remote_moving() -> bool:
	return _remote_gear() and session._ghosts.values()[0].animation.current_animation==SWIM.STROKE 		and session.rows.values()[0].moving


func _until(predicate: Callable, seconds:=5.0) -> bool:
	var end:=Time.get_ticks_msec()+int(seconds*1000)
	while Time.get_ticks_msec()<end:
		if predicate.call(): return true
		await process_frame
	return false


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures+=1
		push_error(detail)
