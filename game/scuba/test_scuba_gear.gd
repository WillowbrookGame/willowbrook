extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const GAME:=preload("res://game/scuba/otter_game.gd")
var reef: Node3D
var theft: Node3D
var failures:=0
var shots:=OS.get_environment("SCUBA_SHOTS")
var save:="user://pockets-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,title: String) -> void:
	if ok: return
	failures+=1
	push_error(title)

func frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var prefix:="theft-night-" if OS.get_environment("GEAR_NIGHT")=="1" else "theft-"
	root.get_texture().get_image().save_png(shots.path_join(prefix+label+".png"))

func visit(p: Vector3,time: float,pitch:=.16) -> void:
	reef.wildlife.pose(time)
	reef.diver.position=p
	reef.diver.velocity=Vector3.ZERO
	reef._yaw=0.
	reef._pitch=pitch
	reef.avatar.rotation.y=PI
	reef._update_camera(0.)
	await frames(10)

func key(code: int) -> void:
	var input:=InputEventKey.new()
	input.keycode=code
	input.pressed=true
	reef._unhandled_input(input)

func press(side: int,method: int) -> void:
	match method:
		0: key(KEY_Q if side==0 else KEY_E)
		1:
			# Simulate focus for controller input when the test window runs in the background.
			if reef._pad_blurred: root.focus_entered.emit()
			var input:=InputEventJoypadButton.new()
			input.button_index=JOY_BUTTON_B if side==0 else JOY_BUTTON_X
			input.pressed=true
			reef._route_pad(input)
			input.pressed=false
			reef._route_pad(input)
		2:
			var button: Button=theft.meter.buttons[side]
			var rect:=button.get_global_rect()
			check(button.is_visible_in_tree() and root.get_visible_rect().encloses(rect),"Gear touch target on screen")
			for control in [reef.move_stick,reef.look_stick,reef.rise,reef.sink]:
				check(not control.get_global_rect().intersects(rect),"Clear of "+control.name)
			for down in [true,false]:
				var tap:=InputEventScreenTouch.new()
				tap.index=4
				tap.pressed=down
				tap.position=rect.get_center()
				root.push_input(tap,true)
	await frames(17)

func near(t: float) -> void:
	await visit(GAME.position_at(12,t)+Vector3(1.7,.13,3.2),t,.11)

func chase() -> bool:
	for i in 530:
		if not theft.state.flying: break
		var delta: Vector3=theft.state.point-reef.diver.position
		if i==120: await snap("chase")
		if theft._catchable():
			reef.diver.touch_motion=Vector2.ZERO
			return true
		if theft.state.age>.85:
			var yaw:=atan2(-delta.x,-delta.z)
			reef._yaw=yaw
			reef.diver.touch_motion=Vector2.UP if delta.length()>1.9 else Vector2.ZERO
		await physics_frame
	reef.diver.touch_motion=Vector2.ZERO
	return false

func run() -> void:
	var profile:=PROFILE.new(save)
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	if OS.get_environment("GEAR_NIGHT")=="1": set_meta("scuba_night",true)
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	theft=reef.theft
	var rotation: RefCounted=reef.encounters
	rotation.begin("gear",0,0)
	rotation.current.gear.seed=12
	rotation.current.gear.items=[4,11,15]
	await frames(14)
	var schema:=preload("res://game/network/browser/message_schema.gd")
	var packet:={"type":"world","zone":"reef","players":[],"presence":[],"reefElapsedMs":1000,"reefEvent":rotation.current.duplicate(true)}
	check(not schema.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Otter snapshot accepted")
	check(schema._gear_log(15) and schema._gear_log(65535) and not schema._gear_log(8) and not schema._gear_log(7),"Trophy follows distinct gear count")
	for roll in 80:
		var trio:=GAME.draw_items()
		check(trio.size()==3 and trio.all(func(id): return GAME.is_gear(id) and trio.count(id)==1),"Three unique gear draws")
	for bad in [{"items":[1,2,3]},{"items":[4,4,5]},{"items":[1,2,16]},{"items":[0]},{"seed":120},{"step":4},{"found":-1},{"found":4},{"drop":1000}]:
		var invalid:=packet.duplicate(true)
		invalid.reefEvent.gear.merge(bad,true)
		check(schema.parse(JSON.stringify(invalid).to_utf8_buffer()).is_empty(),"Reject malformed gear progress")
	reef._toggle_sonar()
	await visit(Vector3(0,-3,14),2.4)
	await snap("sonar")
	reef._toggle_sonar()
	await near(3.6)
	check(theft.active,"In reach")
	await press(1-int(theft.state.pattern[0]),0)
	check(theft.miss==0 and theft.state.step==0,"Wrong answer")
	await snap("miss")
	await near(9.38)
	await snap("watch")
	await near(11.4)
	for side in theft.state.pattern: await press(int(side),0)
	check(theft.state.flying,"Complete first pattern")
	await visit(Vector3(150,-10,-46),16.)
	check(theft.pockets==null,"Release distant otter")
	await near(25.)
	check(theft.found==0 and theft.state.waiting and profile.snapshot().stars==0,"Uncaught gear returns")
	for i in 3:
		if i==2:
			root.size=Vector2i(360,640)
			await process_frame
			reef._layout(true)
		var t:=27.+i*18.
		await near(t+.78)
		check(theft.meter.visible and theft.state.listen,"Watch paws")
		check(GAME.item(theft.event.gear)==[4,11,15][i] and theft.pieces.size()==3 and theft.pieces[i].visible,"Only the three chosen models stream in")
		check(theft.meter.rare==(i==2),"Rare gear cue")
		await snap("call"+str(i))
		await near(t+3.6)
		check(theft.active and theft._answerable(),"Echo ready "+str(i))
		for side in theft.state.pattern:
			await press(int(side),i)
			if theft.state.step==1: await snap("echo"+str(i))
		check(theft.state.flying,"Bubble %d, step %d, distance %.2f"%[i,theft.state.step,theft.distance])
		if i==0:
			check(await chase(),"Catch by swimming after the bubble")
		else:
			var at: Vector3=GAME.state(rotation.current.gear,theft.event.time+3.1).point
			await visit(at+Vector3(1,0,1.45),theft.event.time+3.)
		check(theft._catchable() and theft.active,"Catch prompt "+str(i))
		await snap("catch"+str(i))
		await press(1,i)
		check(theft.found==i+1,"Return item "+str(i))
		if theft.found!=i+1: break
		await snap("win"+str(i))
	root.size=Vector2i(1080,664)
	await process_frame
	reef._layout(false)
	check(not theft.active and theft.target().is_empty(),"Finish dismisses inputs")
	var data: Dictionary=PROFILE.new(save).snapshot()
	check(data.stars==26 and data.gear_log==(8|16|2048|32768),"Three finds plus Pockets trophy %d / %d"%[data.stars,data.gear_log])
	await visit(Vector3(0,-3,14),210.4)
	check(reef.reef_event.id=="idle" and theft.pockets==null,"Clean timeout")
	await visit(Vector3(0,-3,14),rotation.current.next+2)
	check(reef.reef_event.id in ["storm","kestrel"],"Rotate away from gear")
	check(theft.recovered_gear,"Earned gear on this trip")
	reef.return_to_shop()
	await scene_changed
	await frames(10)
	var shop: Node=current_scene.room
	check(shop._case._page==shop.CASE.Shelf.GEAR and shop._case.items.count(null)==12 and shop._case.items[3]!=null,"Pockets on physical display")
	current_scene.player.position=shop._case.to_global(Vector3(-.54,.04,1.91))
	current_scene.look_yaw=1.12
	current_scene.look_pitch=-.22
	current_scene._update_camera()
	await frames(10)
	await snap("floor")
	shop.open_prizes()
	var panel: Control=shop._gallery
	await frames(12)
	check(panel._page==panel.Shelf.GEAR and panel.wins.size()==16 and panel._case.items.count(null)==12 and panel._case.items[15]!=null,"Equipment opens first")
	await snap("case")
	panel._slots[3].pressed.emit()
	await frames(5)
	check(panel._selected==3 and panel._title.text=="Pockets","Inspect Pockets")
	await snap("pockets")
	if panel._selected==3: panel.go_back()
	panel._switch.pressed.emit()
	check(panel.wins==[0,0,0,0] and panel._case.items.count(null)==4,"Do not copy Gear onto Coral")
	panel.go_back()
	await frames(2)
	shop._gear_return=false
	var legacy:=profile.snapshot()
	legacy.gear_log=15
	check(profile.commit(legacy),"Preserve original gear and trophy")
	check(GAME.award(profile,6,0) and profile.snapshot().gear_log==15,"Repeat catches award Stars without duplicating the model")
	shop.open_prizes()
	check(shop._gallery._page==shop.CASE.Shelf.GEAR and shop._gallery._case.items[3]!=null,"Gear-only save opens on Pockets")
	panel=shop._gallery
	check(panel.wins.slice(0,4)==[1,1,1,1] and panel._case.items.count(null)==12,"Original collection intact")
	for id in GAME.TITLES.size():
		if GAME.is_gear(id): check(GAME.award(profile,6,id),"Collect "+GAME.TITLES[id])
	check(PROFILE.new(save).snapshot().gear_log==GAME.FULL,"All fifteen and trophy persisted")
	panel.go_back()
	await frames(3)
	shop.open_prizes()
	panel=shop._gallery
	check(panel._case.items.count(null)==0 and panel._caption.text.begins_with("15 of 15"),"Full gear collection")
	for window in [Vector2i(1080,664),Vector2i(360,640),Vector2i(768,432)]:
		root.size=window
		await frames(6)
		await snap("all"+str(window.x))
		for i in 16:
			var slot: Button=panel._slots[i]
			check(slot.visible and panel._stage.get_rect().encloses(slot.get_rect()),"Button in view "+str(i))
			if window.x==360:
				for down in [true,false]:
					var tap:=InputEventScreenTouch.new()
					tap.position=slot.get_global_rect().get_center()
					tap.pressed=down
					root.push_input(tap,true)
			else: slot.pressed.emit()
			check(panel._selected==i and panel._title.text==GAME.TITLES[i],"Inspect "+GAME.TITLES[i])
			if window.x==1080 and GAME.rare(i): await snap("rare"+str(i))
			if panel._selected>=0: panel.go_back()
	panel.go_back()
	await frames(3)
	root.size=Vector2i(1080,664)
	await frames(5)
	await snap("full-floor")
	unload_current_scene()
	await frames(10)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS gear calls, swimming chase, misses, streaming, all controls, saves, trophy and rotation")
	quit(failures)
