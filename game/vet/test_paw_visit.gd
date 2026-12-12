extends SceneTree
const TOWN:=preload("res://game/town_layout.gd")
const PAW:=preload("res://game/vet/paw_visit.gd")
const CARE:=preload("res://game/vet/puppy_visit.gd")
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,label: String) -> void:
	if not value:
		failures+=1
		push_error(label)

func frames(n: int) -> void:
	for i in n: await process_frame

func key(code: Key) -> void:
	var event:=InputEventKey.new()
	event.pressed=true
	event.physical_keycode=code
	root.push_input(event,true)

func mouse(point: Vector2, down: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.pressed=down
	event.position=point
	event.global_position=point
	root.push_input(event,true)

func click(point: Vector2) -> void:
	mouse(point,true)
	mouse(point,false)

func touch(point: Vector2, down: bool) -> void:
	var event:=InputEventScreenTouch.new()
	event.index=3
	event.position=point
	event.pressed=down
	root.push_input(event,true)

func drag(point: Vector2) -> void:
	var event:=InputEventScreenDrag.new()
	event.index=3
	event.position=point
	root.push_input(event,true)

func image_at(env: String) -> void:
	var output:=OS.get_environment(env)
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output)==OK,"Could not save the prototype frame")

func run() -> void:
	set_meta("vet_paw_playtest",true)
	set_meta("willowbrook_save_override","user://vet-paw-qa-%d.cfg" % Time.get_ticks_usec())
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/town.tscn")
	await scene_changed
	var town:=current_scene
	town.player.position=TOWN.BUSINESS_DOORS.vet+Vector3(0,.04,1.30)
	key(KEY_E)
	if not town.changing:
		push_error("Vet door did not open")
		quit(1)
		return
	await scene_changed
	await frames(5)
	var map:=current_scene
	var desk: Node3D=map.room
	var k: Node3D=desk._visit
	check(k.get_script()==PAW,"The local paw mode was selected")
	var initial: int=map.profile.get_stars()
	map.player.position=Vector3(0,.04,1.2)
	key(KEY_E)
	for button in desk.fields.find_children("*","Button",true,false):
		if button.text=="Start clinic shift": button.pressed.emit();break
	check(k.state==CARE.Visit.ARRIVING,"The owner and limping puppy enter the room")
	map.player.position=CARE.STOOL+Vector3.UP*.04
	key(KEY_E)
	for i in 800:
		if k.state==CARE.Visit.CARE: break
		await process_frame
	check(k.state==CARE.Visit.CARE and k.focused,"The puppy has arrived at the rug")
	check(is_instance_valid(k.affected) and is_instance_valid(k.other),"The model exposes both puppet paws")
	check(k.paw_world().y>k.paw_world(false).y+.06,"The sore paw is visibly lifted")
	await image_at("WB_PAW_LOOK_IMAGE")
	var good: Vector2=k.paw_screen()
	var other: Vector2=k.paw_screen(false)
	check(root.get_visible_rect().has_point(good),"The sore paw is inside the camera")
	check(good.distance_to(other)>20,"The camera separates the paws")
	click(other)
	check(k.case_step==PAW.Case.LOOK and k.hint.contains("looks fine"),"Healthy paw is a clue, not a penalty")
	click(good)
	await frames(2)
	check(k.case_step==PAW.Case.CHOOSE and k.prickly.is_visible_in_tree(),"Tap the lifted paw to examine a visible burr")
	await image_at("WB_PAW_EXAM_IMAGE")
	check(root.get_visible_rect().has_point(k.tool_screen(false)) and root.get_visible_rect().has_point(k.tool_screen(true)),"Both physical tray tools are inside the view")
	touch(k.tool_screen(false),true)
	touch(k.tool_screen(false),false)
	check(k.case_step==PAW.Case.CHOOSE and k.hint.contains("cannot"),"A wrong tool suggests what to try without a penalty")
	touch(k.tool_screen(true),true)
	check(k.case_step==PAW.Case.PULL,"Touching the physical tweezers picks them up")
	good=k.camera.unproject_position(k.burr_world())
	drag(good)
	check(k.tugging,"Dragging straight from the tray can grip the burr in one gesture")
	drag(good+Vector2(14,0))
	touch(good+Vector2(14,0),false)
	check(k.case_step==PAW.Case.PULL and not k.tugging,"A short pull resets, without harming or rushing the puppy")
	touch(good,true)
	await frames(7)
	check(k.jaw_gap<.1 and k.prickly.global_position.distance_to(k.pointer_tweezers.global_position)<.01,"The jaws close around the burr")
	drag(good+Vector2(25,-14))
	await frames(2)
	check(k.prickly.global_position.distance_to(k.pointer_tweezers.global_position)<.01,"The burr follows the tweezer tips during the pull")
	await image_at("WB_PAW_GRIP_IMAGE")
	drag(good+Vector2(106,0))
	touch(good+Vector2(106,0),false)
	await frames(8)
	check(k.prickly.is_visible_in_tree() and k.extraction>=0.0,"The burr stays visible in the tweezers after it pops free")
	await frames(35)
	check(k.case_step==PAW.Case.WELL and not k.prickly.is_visible_in_tree(),"Pulling the tool removes the burr")
	check(map.profile.get_stars()==initial,"No reward until the handoff")
	click(k._screen_center())
	await frames(80)
	check(map.profile.get_stars()==initial+2 and k.visits==1,"Returning the puppy pays 2 Stars once")
	click(k._screen_center())
	await frames(120)
	check(map.profile.get_stars()==initial+2,"Repeated taps do not pay twice")
	if failures==0: print("PASS sore paw: readable limp and paw pose, healthy-paw clue, exam, physical tool hits, animated jaw grip, burr follows tip, real touch pull, and two-Star handoff.")
	quit(1 if failures else 0)
