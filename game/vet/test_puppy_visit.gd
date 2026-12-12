extends SceneTree

const TOWN:=preload("res://game/town_layout.gd")
const CARE:=preload("res://game/vet/puppy_visit.gd")
var failures:=0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool,text: String) -> void:
	if not value:
		failures+=1
		push_error(text)

func frames(n: int) -> void:
	for i in n: await process_frame

func key(code: Key) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.pressed=true
	root.push_input(e,true)

func press(at: Vector2,down: bool) -> void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.global_position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	root.push_input(e,true)

func move(at: Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.global_position=at
	root.push_input(e,true)

func finger(at: Vector2,down: bool) -> void:
	var e:=InputEventScreenTouch.new()
	e.index=4
	e.pressed=down
	e.position=at
	root.push_input(e,true)

func drag_finger(at: Vector2) -> void:
	var e:=InputEventScreenDrag.new()
	e.index=4
	e.position=at
	root.push_input(e,true)

func pad_button(code: JoyButton,down: bool) -> void:
	var e:=InputEventJoypadButton.new()
	e.button_index=code
	e.pressed=down
	root.push_input(e,true)

func pad_x(v: float) -> void:
	var e:=InputEventJoypadMotion.new()
	e.axis=JOY_AXIS_LEFT_X
	e.axis_value=v
	root.push_input(e,true)

func route_to_care(k: Node3D) -> bool:
	for i in 900:
		if k.state==CARE.Visit.CARE: return true
		await process_frame
	return false

func run() -> void:
	set_meta("willowbrook_save_override","user://vet-test-%d-%d.cfg" % [OS.get_process_id(),Time.get_ticks_usec()])
	set_meta("fishing_save_override","")
	set_meta("vet_wash_fixture",true)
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
	var k: Node3D=map.room._visit
	var start_stars: int=map.profile.get_stars()
	map.player.position=Vector3(0,.04,1.2)
	key(KEY_E)
	var begin: Button=null
	for button: Node in map.room.fields.find_children("*","Button",true,false):
		if button.text=="Start clinic shift": begin=button
	if begin==null:
		push_error("No clinic shift at the vet")
		quit(1)
		return
	begin.pressed.emit()
	check(k.state==CARE.Visit.ARRIVING,"Owner and puppy enter from the door")
	map.player.position=CARE.STOOL+Vector3.UP*.04
	key(KEY_E)
	check(k.focused and k.camera.current,"Use the actual puppy rug to enter treatment")
	if not await route_to_care(k):
		push_error("Customer did not reach the rug")
		quit(1)
		return
	pad_button(JOY_BUTTON_B,true)
	map.player.position=Vector3(4.62,.04,1.90)
	check(k.near_station(),"The rug works well outside the old stool-sized area")
	map.camera.position=Vector3(5.5,1.8,3.8)
	map.camera.look_at(k.pup.global_position+Vector3.UP*.4)
	var puppy_on_screen: Vector2=map.camera.unproject_position(k.pup.global_position+Vector3.UP*.4)
	press(puppy_on_screen,true)
	check(k.focused and k.camera.current,"Clicking the puppy starts care from the side of the rug")
	await frames(23)
	var opening_drag:=puppy_on_screen+Vector2(float(k._band().x),0)
	move(opening_drag)
	press(opening_drag,false)
	check(k.step==1,"The opening click can continue into the first gentle stroke")
	var output := OS.get_environment("WB_VET_IMAGE")
	if not output.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output)==OK,"Could not capture the physical clinic")
	var center: Vector2=k._screen_center()
	var distance: float=k._band().x
	var left:=center-Vector2(distance,0)
	var right:=center+Vector2(distance,0)
	check(root.get_visible_rect().has_point(left) and root.get_visible_rect().has_point(right),"Puppy strokes stay on screen")
	press(left,true)
	move(right)
	press(right,false)
	check(k.step==1 and k.reaction>0,"A rushed stroke only makes the puppy wiggle")
	await frames(36)
	press(center,true)
	await frames(23)
	move(right)
	press(right,false)
	check(k.step==CARE.CALM,"Slow mouse strokes settle a nervous puppy")
	await frames(1)
	check(k.sponge.is_visible_in_tree() and not k.cloth.is_visible_in_tree() and k.tool.position.is_equal_approx(CARE.TOOL_REST),"Sponge is already visible as washing starts, before any drag")
	var wash_image:=OS.get_environment("WB_VET_WASH_IMAGE")
	if not wash_image.is_empty() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(wash_image)==OK,"Could not capture the parked sponge")

	finger(left,true)
	await frames(2)
	check(k.sponge.is_visible_in_tree() and k.tool.position.y>.90,"Sponge is visible above the coat on the first touch")
	for i in 5:
		await frames(23)
		drag_finger(right if i%2==0 else left)
	finger(right,false)
	check(k.step==CARE.CLEAN and not k.spots[0].visible,"Touch washes the five sets of mud away")
	await frames(1)
	check(k.cloth.is_visible_in_tree() and not k.sponge.is_visible_in_tree(),"Towel replaces the sponge as soon as drying starts")

	pad_button(JOY_BUTTON_B,true)
	check(not k.focused and map.camera.current,"Step away returns the walking camera")
	await frames(210)
	check(k.step==CARE.CLEAN and k.state==CARE.Visit.CARE,"No countdown or lost progress while away")
	map.camera.position=Vector3(5.5,1.8,3.8)
	map.camera.look_at(k.pup.global_position+Vector3.UP*.4)
	puppy_on_screen=map.camera.unproject_position(k.pup.global_position+Vector3.UP*.4)
	finger(puppy_on_screen,true)
	finger(puppy_on_screen,false)
	check(k.focused,"Tapping the puppy reopens care without finding a prompt")
	k.cursor=left
	pad_button(JOY_BUTTON_A,true)
	for i in 4:
		pad_x(1.0 if i%2==0 else -1.0)
		await frames(maxi(24,ceili(distance*2/k._pad_speed()*60.0)))
		pad_x(0.0)
	pad_button(JOY_BUTTON_A,false)
	check(k.step==CARE.DONE,"Controller strokes towel dry the puppy")
	check(map.profile.get_stars()==start_stars,"No Stars before the owner receives the puppy")
	press(center,true)
	press(center,false)
	check(k.state==CARE.Visit.HANDOFF,"Tapping a clean puppy starts the physical handoff")
	await frames(90)
	check(k.state==CARE.Visit.LEAVING and k.visits==1 and k.paid==2,"Owner leaves holding the puppy after exactly one payout")
	check(map.profile.get_stars()==start_stars+2,"The supported desktop wallet saved two Stars")
	press(center,true)
	press(center,false)
	await frames(100)
	check(map.profile.get_stars()==start_stars+2,"Repeated tap does not pay twice")
	check(await route_to_care(k),"Another owner and puppy arrive in the same shift")
	check(k.step==0 and k.visits==1,"Fresh visits do not share cleaning progress")
	if failures==0: print("PASS vet visit: physical clinic, owner and puppy, wide rug, direct click and tap, gentle wash, towel, rest, handoff, repeat visits, and exactly two Stars.")
	quit(1 if failures else 0)
