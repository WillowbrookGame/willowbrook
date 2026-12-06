extends SceneTree
const PROFILE := preload("res://game/progression/profile.gd")
const OAK := "res://game/park/green_art/park-bench.glb"
const QUEST := preload("res://game/skatepark/skate_quest.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func ck(ok: bool,message: String) -> void:
	if ok: return
	errors+=1
	push_error(message)

func frames(n:=8) -> void:
	for i in n: await physics_frame

func keyboard(world: Node3D) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_E
	event.pressed=true
	world._unhandled_input(event)

func pad(world: Node3D,bind: JoyButton) -> void:
	var event:=InputEventJoypadButton.new()
	event.button_index=bind
	event.device=0 if world._gamepad.device<0 else world._gamepad.device
	event.pressed=true
	world._route_pad(event)
	event.pressed=false
	world._route_pad(event)

func snap(world: Node3D,center: Vector3,forward: Vector3,file: String) -> void:
	if DisplayServer.get_name()=="headless": return
	var c:=Camera3D.new()
	c.fov=54
	world.add_child(c)
	c.global_position=center+forward*2.85+Vector3(1.75,1.27,0.64)
	c.look_at(center+Vector3.UP*.53)
	c.make_current()
	await RenderingServer.frame_post_draw
	var path:="user://"+file+".png"
	ck(root.get_texture().get_image().save_png(path)==OK,"Rendered bench evidence")
	print("OAK_BENCH_CAPTURE ",ProjectSettings.globalize_path(path))
	world.camera.make_current()
	c.queue_free()

func run() -> void:
	if not OS.get_user_data_dir().contains("Willowbrook-Gamewide-Benches-test-"):
		quit(2)
		return
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("willowbrook_profile",PROFILE.new(""))
	set_meta(QUEST.ENTER,true)
	change_scene_to_file("res://game/skatepark/skatepark_preview.tscn")
	await scene_changed
	await frames(15)
	var skate:=current_scene
	var all: Node3D=skate.public_benches
	if not is_instance_valid(all) or all.seats.size()!=5:
		push_error("Expected 3 main and 2 annex seating positions")
		quit(1)
		return
	var body: StaticBody3D=skate.get_node("SkateParkLayout/StreetAnnex/RestArea/RestBenches")
	ck(body.get_node("Collision").shape is ConcavePolygonShape3D,"Legacy geometry collider preserved")
	ck(all.front(all.seats[3]).dot(all.front(all.seats[4]))<-.99,"Annex retains both opposing sides")
	skate._build_touch_hud()
	for i in 5:
		var model: Node3D=all.seats[i]
		ck(model.scene_file_path==OAK,"Each Skate Park bench uses the oak scene")
		var front: Vector3=all.front(model)
		skate.player.global_position=model.global_position+front*1.18+Vector3.UP*.13
		await frames(21)
		var prior: Vector3=skate.player.global_position
		var before_cam: Camera3D=skate.get_viewport().get_camera_3d()
		ck(all.nearest()==model and all.prompt()==all.SIT,"Skate bench %d is accessible from the front" % i)
		match i:
			1: pad(skate,JOY_BUTTON_X)
			2: skate._touch_action.pressed.emit()
			_: keyboard(skate)
		await frames(6)
		ck(all.seated and all.active_bench==model and not skate.player.is_physics_processing(),"Skate bench %d can be used" % i)
		ck(skate.player.global_position.is_equal_approx(model.to_global(all.PERCH)) and skate.animator.current_animation=="sit","Sitting uses actual oak slats and seated animation")
		ck(skate.get_viewport().get_camera_3d()==before_cam and skate.avatar.global_basis.z.normalized().dot(front)>.98,"Bench faces correctly without camera swap")
		ck(skate.controls.text.contains("Stand up") and skate._touch_action.text=="Stand","Instructions retain seat exit")
		skate._jump_action()
		skate._set_skating(true)
		ck(all.seated and not skate.skating and skate.player.jump_buffer==0.0,"No mounting/skipping jump while seated")
		if i==0 or i==4: await snap(skate,model.global_position,front,"oak-spectator" if i==0 else "oak-annex")
		if i==0: keyboard(skate)
		elif i==1: pad(skate,JOY_BUTTON_X)
		elif i==2: skate._touch_action.pressed.emit()
		elif i==3: skate.player.touch_motion=Vector2(.7,0)
		else: skate._reset_preview()
		await frames(2)
		skate.player.touch_motion=Vector2.ZERO
		ck(not all.seated and skate.player.is_physics_processing(),"Standing restores Skate Park controls")
		if i<3: ck(skate.player.global_position.distance_to(prior)<.06,"Restores a safe original approach")
	# The authored workbench remains a workbench, and Town travel stays available.
	skate.player.global_position=skate.visit.bench.global_position+Vector3(0,0,1.45)
	await frames(12)
	ck(skate.visit._target()=="bench" and all.nearest()==null,"Riley workbench was not replaced or intercepted")
	skate.player.global_position=skate.visit.exit.global_position
	await frames(12)
	ck(skate.visit._target()=="exit" and all.nearest()==null,"Town exit remains unmodified")
	if errors==0: print("PASS Oak benches: all five Skate Park seats, shared model, annex clearance, keyboard/controller/touch action, safe exit, unchanged workbench and return.")
	quit(1 if errors else 0)
