extends SceneTree
const WORLD := preload("res://game/cafe/kitchen_world.gd")
const RECIPE := preload("res://game/cafe/kitchen_recipe.gd")
const TOWN := preload("res://game/town_layout.gd")
var failed:=0

func _initialize() -> void: run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		failed+=1
		push_error(why)

func event_key(code: Key) -> void:
	var ev:=InputEventKey.new()
	ev.physical_keycode=code
	ev.pressed=true
	root.push_input(ev,true)

func button(pos: Vector2, down: bool) -> void:
	var ev:=InputEventMouseButton.new()
	ev.button_index=MOUSE_BUTTON_LEFT
	ev.pressed=down
	ev.position=pos
	ev.global_position=pos
	root.push_input(ev,true)

func move(pos: Vector2) -> void:
	var ev:=InputEventMouseMotion.new()
	ev.position=pos
	ev.global_position=pos
	root.push_input(ev,true)

func drag(k: Node3D, src: String, dest: String) -> void:
	var start:Vector2=k.point_for(src)
	var finish:Vector2=k.point_for(dest)
	button(start,true)
	move(start.lerp(finish,.6))
	move(finish)
	button(finish,false)

func touch_drag(k: Node3D, src: String, dest: String) -> void:
	var press:=InputEventScreenTouch.new()
	press.index=6
	press.pressed=true
	press.position=k.point_for(src)
	root.push_input(press,true)
	var motion:=InputEventScreenDrag.new()
	motion.index=6
	motion.position=k.point_for(dest)
	root.push_input(motion,true)
	var release:=InputEventScreenTouch.new()
	release.index=6
	release.position=motion.position
	release.pressed=false
	root.push_input(release,true)

func frames(n: int) -> void:
	for i in n: await process_frame

func walk(player: CharacterBody3D, at: Vector3) -> bool:
	for i in 175:
		var gap:Vector3=(at-player.position).slide(Vector3.UP)
		if gap.length()<.07:
			player.touch_motion=Vector2.ZERO
			return true
		var local:Vector3=(gap*1.4).limit_length(.65).rotated(Vector3.UP,-player.rotation.y)
		player.touch_motion=Vector2(local.x,local.z)
		await physics_frame
	player.touch_motion=Vector2.ZERO
	push_error("Blocked on way to %s at %s" % [at,player.position])
	return false

func run() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town:=current_scene
	var door:Vector3=TOWN.BUSINESS_DOORS.cafe
	town.player.position=door+Vector3(0,.04,-1.3)
	event_key(KEY_E)
	if not town.changing: push_error("No Cafe entry"); quit(1); return
	await scene_changed
	await frames(6)
	var map:=current_scene
	var room:Node3D=map.room
	var player:CharacterBody3D=map.player
	player.position=Vector3(4.5,.04,-3.7)
	event_key(KEY_E)
	if room.active_panel!="cafe_shift": push_error("No shift at the barista"); quit(1); return
	room._start_shift_button.pressed.emit()
	var k:Node3D=room._world
	check(k.active and not map.zone_modal and k.patron.visible and k.walking==WORLD.Walk.ENTERING,
		"Clocking in leaves walking controls and spawns an arriving customer")
	check(not k.near_station(),"Can't open prep view from the public side")
	for at in [Vector3(4.5,0,-1.95),Vector3(-4.04,0,-1.9),Vector3(-4.04,0,-4.54),WORLD.WORK]:
		check(await walk(player,at),"Walkable route around real counter")
	check(room.interaction_prompt()==room.PREP_PROMPT,"The prep view can only be opened behind the counter")
	if not k.near_station(): quit(1); return
	event_key(KEY_E)
	await frames(7)
	check(k.focused and root.get_camera_3d()==k.camera and map.zone_modal and is_instance_valid(k.assets.PrepCounter),"Work position uses a camera in the same 3D room")
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty(): k.lost_focus=false
	for i in 500:
		if k.walking==WORLD.Walk.ORDERING: break
		await frames(1)
	check(k.walking==WORLD.Walk.ORDERING and k.order.text.contains("Grilled cheese") and k.patron.position.distance_to(WORLD.TRAVEL.back())<.03,"Customer walks to the counter and orders in the scene")
	for id in ["board","skillet","plate","serve","butter","cheese","lid","spatula"]:
		check(root.get_visible_rect().has_point(k.point_for(id)),"Camera covers the real "+id+" asset")
	drag(k,"cheese","board")
	check(not k.model.cheese,"Wrong first ingredient won't advance the recipe")
	var original:Vector3=k.assets.Butter.global_position
	button(k.point_for("butter"),true)
	move(k.point_for("board"))
	check(k.carried==k.assets.Butter and original.distance_to(k.assets.Butter.global_position)>.3,
		"Dragging changes the real Blender mesh transform")
	button(k.point_for("board"),false)
	touch_drag(k,"cheese","board")
	drag(k,"lid","board")
	check(k.model.stage==RECIPE.RAW,"Butter, cheese and top slice assemble the sandwich")
	drag(k,"sandwich","skillet")
	drag(k,"spatula","skillet")
	check(k.model.stage==RECIPE.SIDE_ONE,"A spatula cannot flip it before golden")
	k.model.tick(RECIPE.SIDE_ONE_TIME)
	k._props()
	touch_drag(k,"spatula","skillet")
	check(k.model.stage==RECIPE.SIDE_TWO and k.flip>.0,"Touch drag flips the 3D sandwich")
	k.model.tick(RECIPE.SIDE_TWO_TIME)
	k._props()
	drag(k,"sandwich","plate")
	check(k.model.stage==RECIPE.PLATED,"Cooked sandwich lands on the actual plate")
	var plated:Vector2=k.point_for("plated")
	var pass_at:Vector2=k.point_for("serve")
	button(plated,true)
	move(plated.lerp(pass_at,.55))
	if not args.is_empty() and DisplayServer.get_name()!="headless":
		await frames(4)
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(args[0])==OK,"Rendered 3D kitchen capture")
	move(pass_at)
	button(pass_at,false)
	check(k.model.served==1 and k.order.text=="Thanks!" and k.handoff>0,"The customer receives a plated sandwich")
	var standing:=player.position
	event_key(KEY_ESCAPE)
	await frames(7)
	check(not k.focused and root.get_camera_3d()==map.camera and not map.zone_modal and player.position.distance_to(standing)<.12,
		"Step away restores walking without teleporting the cook")
	var first:Node3D=k.patron
	for i in 1000:
		if k.walking==WORLD.Walk.ORDERING and k.patron!=first: break
		await frames(1)
	check(k.patron!=first and k.walking==WORLD.Walk.ORDERING,"First customer leaves and a second walks in")
	if failed==0: print("PASS world Cafe: barista clock-in, physical aisle, NPC arrival/order, 3D dragging, serving, next customer and walking camera return.")
	quit(failed)
