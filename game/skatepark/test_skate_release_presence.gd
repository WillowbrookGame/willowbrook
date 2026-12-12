extends SceneTree

const PROFILE := preload("res://game/progression/profile.gd")
const PARK := preload("res://game/skatepark/skatepark_preview.tscn")
const QUEST := preload("res://game/skatepark/skate_quest.gd")
const SKATE := preload("res://game/skatepark/skate_presence.gd")
const SCHEMA := preload("res://game/network/browser/message_schema.gd")
const RIDER := preload("res://game/skatepark/skate_rider.gd")
const AVATARS := preload("res://game/avatars/catalog.gd")
const AIR := preload("res://game/skatepark/skate_air_tricks.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	var profile := PROFILE.new("user://test_skate_presence_%d.cfg" % OS.get_process_id())
	_check(profile.commit({"character":"female-b"}), "save the local rider selection")
	set_meta("willowbrook_profile", profile)
	set_meta(QUEST.ENTER,true)
	var park := PARK.instantiate()
	root.add_child(park)
	current_scene = park
	park._build_touch_hud()
	park.set_physics_process(false)
	_check(park.avatar.get_meta("avatar_id") == "female-b" and park.rider.model.get_meta("avatar_id") == "female-b",
		"park walking avatar and articulate rider both keep the selected skin")
	for id: String in AVATARS.MODELS:
		var rider := RIDER.new()
		rider.avatar_id = id
		root.add_child(rider)
		_check(rider.model.get_meta("avatar_id") == id, "skate preset exists for " + id)
		_check(rider.model.scene_file_path == "res://game/avatars/trail/%s-skate.glb" % AVATARS.player_look(id).to_lower(), "mapped skate preset for " + id)
		for limb in ["elbow","wrist","knee","ankle"]:
			for side in ["left","right"]:
				_check(rider.skeleton.find_bone(limb + "-" + side) >= 0, "%s preserves %s-%s" % [id,limb,side])
		rider.present(0.1,0.0,Vector3.UP,0.0,1.0,0.15,false,true)
		rider.free()
	var session := root.get_node("WillowbrookSession")
	_check(session.zone == "skatepark","entered park binds shared presence")
	var notice: Label = park.visit.checklist_notice
	park.visit._show_checklist(PackedStringArray(["Pop Shove-it", "Kickflip", "Heelflip", "180 Spin"]), 9)
	park.visit._checklist_notice_time = 90.0
	park.trick_notice.text = "180 + Kickflip + Heelflip LANDED!"
	park.trick_notice.show()
	park._grind_meter.show()
	var buttons: Array = [park._touch_action,park._touch_jump,park._touch_invert,park._touch_grind]
	buttons.append_array(park._touch_tricks)
	for button: Button in buttons:
		button.show()
	for size in [Vector2i(640,360),Vector2i(360,640),Vector2i(768,1024),Vector2i(800,480),Vector2i(568,320),Vector2i(640,360)]:
		root.size = size
		await process_frame
		await process_frame
		var viewport := root.get_visible_rect()
		var rider_lane := Rect2(viewport.size * Vector2(.37,.30), viewport.size * Vector2(.26,.55))
		_check(notice.text.contains("Talk to Riley"), "final reminder survives %s" % str(size))
		_check(notice.get_combined_minimum_size().y <= notice.size.y, "checklist text fits in its notice")
		for button: Button in buttons:
			_check(not rider_lane.intersects(button.get_global_rect()), "%s stays out of the rider view at %s" % [button.text,size])
			_check(viewport.encloses(button.get_global_rect()), "%s stays on screen at %s" % [button.text,size])
			for other: Button in buttons:
				if button != other:
					_check(not button.get_global_rect().intersects(other.get_global_rect()),
						"%s overlaps %s at %s" % [button.text,other.text,size])
			for other: Control in [park._touch_stick,park._look_stick,session.zone_menu_button()]:
				_check(not button.get_global_rect().intersects(other.get_global_rect()),
					"%s overlaps %s at %s" % [button.text,other.name,size])
		for feedback: Control in [notice,park.trick_notice,park._grind_meter]:
			_check(viewport.encloses(feedback.get_global_rect()),"notice stays on screen at %s" % str(size))
			for input: Control in buttons:
				# Full-width notices above the buttons may be wide, but may not
				# obscure a button on either side of the playfield.
				_check(not feedback.get_global_rect().intersects(input.get_global_rect()),
					"%s overlaps %s at %s" % [feedback.name,input.text,size])
	_check(park._touches._button_at(session.zone_menu_button().get_global_rect().get_center()) == session.zone_menu_button(),
		"touch router reaches Multiplayer")
	await _tap(session.zone_menu_button().get_global_rect().get_center())
	_check(park.zone_modal and park.player.movement_locked,"tapping Multiplayer locks park movement")
	session._toggle_menu(false)
	_check(not park.zone_modal and not park.player.movement_locked,"closing Multiplayer releases movement")
	park.skating = true
	park._touch_grind.disabled = false
	var touch := InputEventScreenTouch.new()
	touch.index = 1
	touch.position = park._touch_grind.get_global_rect().get_center()
	touch.pressed = true
	Input.parse_input_event(touch)
	await process_frame
	_check(park.skate.grind.buffer > 0.0, "touch Grind queues on contact, before release or an ollie")
	park.skate.grind.buffer = 0.0
	touch.pressed = false
	Input.parse_input_event(touch)
	await process_frame
	_check(park.skate.grind.buffer == 0.0, "releasing Grind does not queue it a second time")
	park.skate.trick_air = true
	await _tap(park._touch_tricks[0].get_global_rect().get_center())
	_check(park.skate.air_tricks.active == AIR.Trick.KICKFLIP,"a real touch reaches the trick button with the checklist still visible")
	park.skate.air_tricks.step(0.15)
	park.rider._board.rotation.z = 1.14
	var ride: Dictionary = park.network_skate_pose()
	_check(SKATE.valid(ride) and ride.trick == 1,"real park adapter captures a trick")
	var at: Vector3 = park.player.global_position
	var row := {"id":2,"alias":"Other skater","zone":"skatepark","position":at,"yaw":0.0,
		"moving":true,"grounded":false,"skate":ride,"character":"robot"}
	var web := {"id":2,"alias":"Other skater","zone":"skatepark","x":at.x,"y":at.y,"z":at.z,"yaw":0.0,"moving":true,"grounded":false,"skate":ride}
	_check(SCHEMA._pose(web),"browser schema accepts the same ride snapshot")
	_check(not SCHEMA._pose(web.merged({"zone":"reef"},true)),"browser schema scopes skate cosmetics to skating areas")
	session._receive_local([row],[])
	session._draw_ghosts(0.1)
	var ghost: Dictionary = session._ghosts[2]
	_check(ghost.get("skateRider") != null and not ghost.model.visible,"receiving peer renders upgraded skate rider")
	_check(ghost.skateRider.model.get_meta("avatar_id") == "robot","peer rides with the same character it walks with")
	_check(ghost.model.get_meta("player_look") == "Kai" and ghost.skateRider.model.get_meta("player_look") == "Kai", "Robot account uses Kai on foot and on the board")
	_check(is_equal_approx(ghost.skateRider._board.rotation.z,1.14),"receiving peer renders deck flip")
	park._drop_board()
	var drop: Dictionary = park.network_skate_pose()
	_check(SKATE.valid(drop) and drop.mode == "dropped","real park adapter captures the loose board")
	row.skate = drop
	session._receive_local([row],[])
	session._draw_ghosts(0.1)
	var replica: Node3D = ghost.get("skateDrop")
	_check(is_instance_valid(replica) and not replica.has_method("try_pick_up") and not replica is CollisionObject3D,
		"peer's board is visual only and cannot be picked up")
	_check(ghost.model.visible and not ghost.skateRider.visible,"ordinary avatar returns on dismount")
	row.erase("skate")
	session._receive_local([row],[])
	session._draw_ghosts(0.1)
	_check(replica.is_queued_for_deletion() and not ghost.has("skateDrop"),"owner recovery removes the loose board replica")
	session._receive_local([],[])
	session._draw_ghosts(0.1)
	_check(session._ghosts.is_empty(),"peer leaving removes rider and dropped visuals")
	park.queue_free()
	await process_frame
	await process_frame
	_check(session.zone.is_empty(),"leaving park suspends its presence")
	if failures == 0:
		print("PASS skate HUD portrait/landscape, menu, trick snapshots, and passive board lifecycle")
	quit(failures)

func _tap(at: Vector2) -> void:
	for pressed in [true, false]:
		var touch := InputEventScreenTouch.new()
		touch.index = 0
		touch.position = at
		touch.pressed = pressed
		Input.parse_input_event(touch)
		await process_frame

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)
