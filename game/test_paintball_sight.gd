extends SceneTree
const AVATARS = preload("res://game/avatars/catalog.gd")
const PROP = preload("res://game/arena_marker.gd")
const SIGHT = preload("res://game/paintball_sight.gd")

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok:
		push_error(message)
		quit(1)
	return ok

func _run() -> void:
	var body := CharacterBody3D.new()
	root.add_child(body)
	for id in ["male-a","male-c","male-e","female-a","female-b","female-d","Pip","Scout","Sunny","legacy"]:
		var avatar := AVATARS.instantiate_player(id)
		if id in ["Pip","Scout","Sunny","legacy"]:
			avatar.free()
			avatar = AVATARS.instantiate("male-a") if id == "legacy" else AVATARS.instantiate_teammate(id,"male-a")
		body.add_child(avatar)
		avatar.rotation.y = PI
		avatar.scale = Vector3.ONE * 2.9
		var anim := AVATARS.animator(avatar)
		var prop := PROP.new()
		body.add_child(prop)
		prop.setup(avatar,anim,body)
		if not check((prop.wrist >= 0) == (id != "legacy"),"Missing wrist rig on "+id): return
		for clip in ["idle","walk","sprint","jump"]:
			if not anim.has_animation(clip): continue
			anim.play(clip)
			for tilt in [-0.7, 0.0, 0.45]:
				body.rotation.y += 0.45
				anim.advance(0.17)
				prop.recoil = 1.0 if tilt > 0 else 0.0
				prop.update_hand(tilt,true)
				var palm := prop.palm_position()
				if not check(palm.distance_to(prop.marker.to_global(prop.HANDLE)) < 0.001,"Detached prop on "+id): return
				var hand := body.to_local(palm)
				if not check(hand.x > 0.25 and hand.z < -0.14 and hand.y > 0.25,"Folded arm on %s %s %s" % [id,clip,hand]): return
		avatar.free()
		prop.free()
	body.free()

	change_scene_to_file("res://game/arena.tscn")
	await scene_changed
	var map := current_scene
	var local: CharacterBody3D = map.player
	local.set_physics_process(false)
	local.position = Vector3.ZERO
	map.look_yaw = 0.0
	map.look_pitch = -0.045
	map.yard.get_node("YardCollision").collision_layer = 0
	var target := CharacterBody3D.new()
	target.collision_layer = 4
	map.add_child(target)
	var collision := CollisionShape3D.new()
	collision.shape = CapsuleShape3D.new()
	collision.shape.radius = 0.31
	collision.shape.height = 1.55
	collision.position.y = 0.79
	target.add_child(collision)
	target.position = Vector3(SIGHT.SHOULDER,0,-8)
	for i in 4: await physics_frame
	var preview: Node3D = map.marker_preview
	if not check(SIGHT.actor(preview.aim.hit)==target and map.reticle.state=="target","Clear sight missed"): return
	var before: Vector3 = preview.aim.end
	map.ZONE_GEOMETRY.box(map,"Rear",Vector3(0,1.5,1),Vector3(3,3,0.2),Color.WHITE,true)
	for i in 4: await physics_frame
	if not check(map.camera_tight and before.distance_to(preview.aim.end)<0.01,"Camera retraction moved the tag"): return
	map.ZONE_GEOMETRY.box(map,"Corner",Vector3(0,1,-1),Vector3(0.75,2,0.3),Color.WHITE,true)
	for i in 4: await physics_frame
	if not check(SIGHT.actor(preview.aim.hit)==null and map.reticle.state=="blocked","Corner gave a false green ring"): return
	map.camera_thumbstick.show()
	map.touch_fire_button.show()
	var down := InputEventScreenTouch.new()
	down.index = 8
	down.position = map.touch_fire_button.get_global_rect().get_center()
	down.pressed = true
	map._input(down)
	var drag := InputEventScreenDrag.new()
	# Separate Web touch events can report a delta from the other thumb.
	var sensitivity := 3.4 / map.get_viewport().get_visible_rect().size.x
	var yaw: float = map.look_yaw
	var pitch: float = map.look_pitch
	drag.index = 3
	drag.position = down.position - Vector2(769, 0)
	map._input(drag)
	drag.index = 8
	drag.position = down.position + Vector2.RIGHT
	drag.relative = Vector2(770, 0)
	map._input(drag)
	if not check(is_equal_approx(map.look_yaw, yaw - sensitivity), "Paint drag used the other thumb's position"): return
	drag.position = down.position + Vector2(65, 12)
	drag.relative = Vector2(64, 12)
	map._input(drag)
	if not check(is_equal_approx(map.look_yaw, yaw - 65 * sensitivity) and is_equal_approx(map.look_pitch, pitch - 12 * sensitivity), "Paint drag lost its previous position"): return
	for i in 22: await physics_frame
	if not check(preview.shot_count >= 2 and absf(map.look_yaw)>0.1,"Touch hold or steering lost"): return
	down.pressed = false
	down.canceled = true
	map._input(down)
	var total: int = preview.shot_count
	for i in 15: await physics_frame
	if not check(total==preview.shot_count and not preview.holding_fire,"Cancelled finger kept painting"): return
	# Reusing a touch ID after cancellation starts from the new press.
	down.pressed = true
	down.canceled = false
	down.position += Vector2(3, 0)
	map._input(down)
	yaw = map.look_yaw
	drag.position = down.position
	map._input(drag)
	down.pressed = false
	map._input(down)
	if not check(map.look_yaw == yaw and not map._consume_zone_input(drag), "Paint retained an old or released drag"): return
	print("PASS: six looks, three bots and fallback grip, cover, retraction, drag, hold and cancel")
	quit()
