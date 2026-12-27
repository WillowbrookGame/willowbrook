extends SceneTree
## Drive the real course and verify the signed-in case. Optional LAN host and guest.
const PROFILE=preload("res://game/progression/profile.gd")
const SCHEMA=preload("res://game/network/browser/message_schema.gd")
const HEAT=preload("res://game/scuba/scooter_heat.gd")
var reef: Node3D
var valley: Node3D
var race: Node3D
var session: Node
var failures:=0
var shots:=OS.get_environment("SCUBA_SHOTS")
var path:="user://race-test-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var profile: RefCounted
var lan:=false
var host:=false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,what: String) -> void:
	if ok: return
	failures+=1
	push_error(what)

func frames(count: int) -> void:
	for i in count: await physics_frame

func until(test: Callable,count:=600) -> bool:
	for i in count:
		if test.call(): return true
		await physics_frame
	return false

func snap(title: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("race-"+title+".png"))==OK,title)

func press(code: Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.physical_keycode=code
		event.keycode=code
		event.pressed=down
		root.push_input(event,true)

func tap(control: Button) -> void:
	for down in [true,false]:
		var touch:=InputEventScreenTouch.new()
		touch.index=3
		touch.pressed=down
		touch.position=control.get_global_rect().get_center()
		root.push_input(touch,true)

func pad(index: JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.device=0
		event.pressed=down
		event.button_index=index
		root.push_input(event,true)

func mount() -> void:
	reef.diver.position=valley.docks[1].global_position
	reef.diver.velocity=Vector3.ZERO
	await frames(3)
	press(KEY_E)
	await frames(14)
	check(valley.riding and race.near(),"Borrow at course entrance")

func drive(speed: float) -> bool:
	if not await until(func(): return race.run.phase=="count"):
		check(false,"Countdown did not start "+str(race.run))
		return false
	await frames(14)
	check(reef.diver.position.distance_to(HEAT.grid(race.run.seat))<.1,"Grid staged")
	await snap("count")
	if not await until(func(): return race.run.phase=="run"):
		check(false,"Could not start "+str(race.run))
		return false
	reef.diver.touch_motion=Vector2.UP*speed
	var prior:=-1
	for i in 4700:
		if race.run.phase!="run": break
		var delta: Vector3=valley.gates[valley.goal].position-reef.diver.position
		if delta.length()>1.0 and race._turn<=0:
			reef._yaw=rotate_toward(reef._yaw,atan2(-delta.x,-delta.z),.036)
		if race.run.steps!=prior:
			prior=int(race.run.steps)
			if prior==4: await snap("out")
			if prior==11: await snap("back")
			if prior==10: check(race.run.split>0,"Lap split")
		await physics_frame
	reef.diver.touch_motion=Vector2.ZERO
	check(race.run.phase=="finish","Finish expected at %s got %s"%[reef.diver.position,race.run])
	if race.run.phase!="finish": return false
	await frames(5)
	await snap("finish")
	print("Finish ",race.run," award ",race.receipt)
	check(race.run.steps==19 and race.run.ms>race.run.split and race.run.split>0,"Two valid laps")
	var packet: Dictionary={"type":"world","zone":"reef","reefRace":race.run,"players":[],"presence":[]}
	check(not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Race packet")
	var broken:=packet.duplicate(true)
	broken.reefRace.steps=22
	check(SCHEMA.parse(JSON.stringify(broken).to_utf8_buffer()).is_empty(),"Bad checkpoint rejected")
	return true

func connect_lan(args: PackedStringArray) -> void:
	var file:=args[1]
	if host:
		check(session.host_session("Fin","127.0.0.1",int(args[2])),"Host")
		var invite:=FileAccess.open(file,FileAccess.WRITE)
		invite.store_string(session.invite_code())
		invite.close()
	else:
		check(await until(func(): return FileAccess.file_exists(file) and FileAccess.get_file_as_string(file).length()>=12),"Invite")
		check(session.join_session("Pip","127.0.0.1",FileAccess.get_file_as_string(file),int(args[2])),"Guest")
	check(await until(func(): return session.admitted and session.roster.size()==2),"Connected divers")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	lan=args.size()>=3
	host=lan and args[0]=="host"
	profile=PROFILE.new(path)
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override",path)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	session=root.get_node("WillowbrookSession")
	valley=reef.valley
	race=valley.race
	for i in valley.gates.size():
		check(valley.gates[i].transform.is_equal_approx(race.local.gates[i]),"Gate %d matches server"%i)
	if lan: await connect_lan(args)
	await mount()
	await snap("buoy")
	press(KEY_T)
	await frames(6)
	check(race.menu,"T at the buoy opens the board")
	await snap("menu")
	if lan:
		if not host: await until(func(): return race.run.open==1)
		race.board.second.pressed.emit()
		check(await until(func(): return race.run.phase=="lobby" and race.run.rows.size()==2),"Both in lobby")
		if host: race.board.first.pressed.emit()
	else:
		var size:=root.size
		root.size=Vector2i(360,640)
		await frames(3)
		reef._layout(true)
		await frames(3)
		await snap("portrait")
		check(root.get_visible_rect().encloses(race.board.cancel.get_global_rect()),"Portrait cancel")
		tap(race.board.cancel)
		await frames(4)
		tap(race.board.prompt)
		await frames(2)
		check(race.menu,"Touch reopens the race menu")
		root.size=Vector2i(640,360)
		await frames(4)
		reef._layout(true)
		check(not race.board.reward.get_global_rect().intersects(race.board.first.get_global_rect()),"Landscape header clears start button")
		root.size=size
		await frames(5)
		press(KEY_ESCAPE)
		check(not race.locked(),"Cancel before entry")
		pad(JOY_BUTTON_Y)
		check(race.menu,"Controller Y at the buoy")
		pad(JOY_BUTTON_B)
		check(not race.locked(),"Controller cancels")
		press(KEY_T)
		race.board.first.pressed.emit()
		await frames(10)
		press(KEY_ESCAPE)
		await frames(8)
		check(not race.active() and profile.get_stars()==0,"Cancel countdown, no payout")
		press(KEY_T)
		race.board.first.pressed.emit()
		await frames(195)
		check(race.run.phase=="run","Started for dismount test")
		press(KEY_E)
		await frames(4)
		check(not race.active() and not valley.riding and profile.get_stars()==0,"E abandons the race without leaving the dive")
		await mount()
		press(KEY_T)
		race.board.first.pressed.emit()
	var complete:=await drive((1.0 if host else .84) if lan else .91)
	if complete:
		check(profile.get_stars()==(8 if host else 5),"First Stars")
		if lan:
			check(race.run.rank==(1 if host else 2),"Correct rank")
			if host: check(await until(func(): return race.run.rows.size()==2 and race.run.rows[1].time>0,1000),"Both finishes")
		else:
			race.board.cancel.pressed.emit()
			await frames(3)
			check(race.near(),"The current does not auto-start another run")
			press(KEY_T)
			race.board.first.pressed.emit()
			if await drive(1.0):
				check(profile.get_stars()==8 and race.receipt.newCups==4,"PB and no duplicate awards")
		var saved: Dictionary=PROFILE.new(path).snapshot()
		check(saved.reef_race==profile.snapshot().reef_race and saved.stars==profile.get_stars(),"Records recover after reopening")
		await frames(18)
		check(profile.get_stars()==saved.stars,"Finish acknowledged once")
		race.board.cancel.pressed.emit()
		await frames(10)
		if not lan:
			set_meta("room_destination","dive_shop")
			change_scene_to_file("res://game/room.tscn")
			await scene_changed
			await frames(16)
			var shop: Node=current_scene.room
			check(shop._case.race_cups==7,"Trophies on physical shelf")
			shop.open_prizes()
			await frames(5)
			var panel: Control=shop._gallery
			panel._switch.pressed.emit()
			await frames(10)
			check(panel.wins==[1,1,1,0] and panel._case.items.count(null)==1,"Gallery from race data")
			await snap("cups")
			if panel.wins[2]: panel._inspect(2)
			await frames(25)
			await snap("watch")
			panel.go_back()
			panel._switch.pressed.emit()
			panel._switch.pressed.emit()
			panel._switch.pressed.emit()
			panel._switch.pressed.emit()
			panel._switch.pressed.emit()
			check(panel.wins==[0,0,0,0],"Original case intact")
			panel.go_back()
	if lan:
		await frames(30)
		session.leave_session()
	unload_current_scene()
	await frames(18)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	if failures==0: print("PASS scooter race, split, standings, Stars, records and trophies")
	quit(failures)
