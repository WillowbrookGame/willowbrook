extends SceneTree
const Gear = preload("res://game/scuba/dive_look.gd")
const Catalog = preload("res://game/avatars/catalog.gd")
var town
var body: CharacterBody3D
var coast
var folder: String
var failures := 0
var traces := {}
var recording := ""

func _initialize():
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--mainland-dir="): folder=arg.trim_prefix("--mainland-dir=")
	run.call_deferred()

func _physics_process(_dt: float) -> bool:
	if recording!="":
		var p := body.global_position
		traces[recording].append([p.x,p.y,p.z,body.is_on_floor(),coast.depth if coast.active else null])
	return false

func check(ok: bool, label: String):
	if not ok:
		push_error(label)
		failures += 1

func frames(n: int):
	for i in n: await physics_frame

func photo(label: String):
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder+"/"+label+".png")==OK,"Save frame")

func audit():
	var probes = JSON.parse_string(FileAccess.get_file_as_string(folder+"/probes.json"))
	var worst := 0.
	var missing := 0
	for row in probes:
		var at := Vector3(row[0],0,row[1])
		var bed: float = coast.bottom(at)
		if not is_finite(bed) or coast.jetty(at) or coast.SEA-bed>coast.LAST:
			if not missing: print("First missing ",row)
			missing+=1
			continue
		worst=maxf(worst,absf(bed-row[2]))
	print("Shelf circuit ",probes.size()," missing ",missing," worst metres ",worst)
	check(probes.size()>8700 and missing==0 and worst<.002,"Shelf parity")
	check(not is_finite(coast.bottom(Vector3(-777,0,-235))) and not is_finite(coast.bottom(Vector3(174,0,12))),"Ponds and river must stay separate")
	check(coast.jetty(Vector3(-4,0,62)),"Pier reserved")
	if FileAccess.file_exists(folder+"/packets.json"):
		var messages=JSON.parse_string(FileAccess.get_file_as_string(folder+"/packets.json"))
		for packet in messages: check(preload("res://game/network/browser/message_schema.gd").valid(packet),"Host snapshot")
		print("Decoded ",messages.size()," public snapshots")

func key(code: Key, pressed: bool):
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)

func hold(button: Button, pressed: bool):
	var mouse := InputEventMouseButton.new()
	mouse.position = button.get_global_rect().get_center()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = pressed
	root.push_input(mouse,true)

func kit():
	var id: String = town.arena_avatar.get_meta("avatar_id")
	var old=town.arena_avatar
	body.remove_child(old)
	town.arena_avatar=Gear.walker_model(old,Catalog,id)
	body.add_child(town.arena_avatar)
	town.arena_avatar.scale=Vector3.ONE*2.5
	Gear.dress(town.arena_avatar,"00000")
	town.arena_animation=Catalog.animator(town.arena_avatar)
	town.arena_animation.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL

func crossing(label: String, edge: Vector2, normal: Vector2, suit: bool, recover:=false):
	var axis := Vector3(normal.x,0,normal.y)
	var origin := Vector3(edge.x,0,edge.y)
	body.global_position=origin-axis*8.+Vector3.UP*1.2
	body.velocity=Vector3.ZERO
	town.restore_walking_camera(atan2(-normal.x,-normal.y))
	await frames(65)
	check(body.is_on_floor(),"Start "+label)
	traces[label]=[]
	recording=label
	body.touch_motion=Vector2.UP
	var enter := 0
	var transitions := 0
	var previous := false
	var peak := 0.
	for i in 660:
		var before := body.global_position
		await physics_frame
		peak=maxf(peak,before.distance_to(body.global_position))
		if coast.active!=previous:
			transitions+=1
			previous=coast.active
		if coast.active and not enter: enter=i
		if (body.global_position-origin).dot(axis)>15.: break
	body.touch_motion=Vector2.ZERO
	print(label," outward ",body.global_position," entry ",enter," bank ",coast.bank)
	check(enter>0 and transitions==1 and coast.active and coast.equipped==suit,"Single swim entry "+label)
	if not coast.active: return
	var buttons := label=="Repeat"
	check(coast.panel.get_global_rect().get_center().x>root.get_visible_rect().size.x*.4,"Centered controls "+label)
	if buttons: hold(coast.down,true)
	else: key(KEY_SHIFT,true)
	await frames(55)
	if buttons: hold(coast.down,false)
	else: key(KEY_SHIFT,false)
	var deepest: float = coast.depth
	check((deepest>1.2 if suit else deepest==0.) and body.global_position.y>=coast.bottom(body.global_position),"Depth "+label)
	await frames(20)
	if label in ["South","North","Bay"]: await photo(label)
	if buttons: hold(coast.up,true)
	else: key(KEY_SPACE,true)
	await frames(57)
	if buttons: hold(coast.up,false)
	else: key(KEY_SPACE,false)
	check(coast.active and coast.depth<.01,"Surface "+label)
	if recover:
		var goal: Vector3=coast.bank
		coast.rescue()
		await frames(16)
		check(not coast.active and body.is_on_floor() and body.global_position.distance_to(goal)<.2,"Recovery")
		recording=""
		print("Recovered ",body.global_position)
		return
	town.restore_walking_camera(atan2(normal.x,normal.y))
	body.touch_motion=Vector2.UP
	for i in 650:
		var before := body.global_position
		await physics_frame
		peak=maxf(peak,before.distance_to(body.global_position))
		if coast.active!=previous:
			transitions+=1
			previous=coast.active
		if (body.global_position-origin).dot(axis)< -4.: break
	body.touch_motion=Vector2.ZERO
	await frames(12)
	recording=""
	print(label," ashore ",body.global_position," transitions ",transitions," maximum 3D step ",peak," depth ",deepest)
	check(transitions==2 and not coast.active and body.is_on_floor() and (body.global_position-origin).dot(axis)< -3.9 and peak<.28,"Walk ashore "+label)
	if label=="North": await photo("return")

func run():
	town=load("res://game/town.tscn").instantiate()
	root.add_child(town)
	current_scene=town
	body=town.player
	await frames(25)
	coast=town.mainland.coast
	audit()
	await crossing("South",Vector2(-600,149.5),Vector2.DOWN,false)
	await crossing("West",Vector2(-2039.52,2.8),Vector2.LEFT,false)
	await crossing("Bay",Vector2(40,59.8),Vector2.DOWN,false)
	kit()
	await crossing("North",Vector2(-774,-1275.55),Vector2.UP,true)
	await crossing("East",Vector2(672.45,-56.5),Vector2.RIGHT,true)
	await crossing("Repeat",Vector2(-600,149.5),Vector2.DOWN,true)
	await crossing("Rescue",Vector2(-420,134),Vector2.DOWN,true,true)
	check(town.arena_avatar.get_meta("dive_look","")=="00000" and town.camera.current,"Gear and lens retained")
	var file := FileAccess.open(folder+"/traces.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(traces))
	file.close()
	print("Failures ",failures)
	town.queue_free()
	await frames(2)
	quit(mini(failures,1))
