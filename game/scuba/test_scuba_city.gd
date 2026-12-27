extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const LOG:=preload("res://game/scuba/city_log.gd")
const BOUNDS:=preload("res://game/scuba/reef_bounds.gd")
var save:="user://city-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var reef: Node3D
var city: Node3D
var failures:=0
var shots:=OS.get_environment("SCUBA_SHOTS")
var record: RefCounted

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if ok: return
	push_error(label)
	failures+=1

func frames(count: int) -> void:
	for i in count: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("city-"+label+".png"))==OK,label)

func press(code: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		root.push_input(e,true)

func pad(code: JoyButton) -> void:
	for down in [true,false]:
		var e:=InputEventJoypadButton.new()
		e.device=0
		e.button_index=code
		e.pressed=down
		root.push_input(e,true)

func tap(button: Button) -> void:
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=3
		e.pressed=down
		e.position=button.get_global_rect().get_center()
		root.push_input(e,true)

func aim(at: Vector3) -> void:
	var offset: Vector3=at-reef.diver.position
	reef._yaw=atan2(-offset.x,-offset.z)
	reef._pitch=.34

func swim(to: Vector3) -> void:
	for i in maxi(380,ceili(reef.diver.position.distance_to(to)*14)):
		var d: Vector3=to-reef.diver.position
		if d.length()<.43: break
		if Vector2(d.x,d.z).length()>.12: aim(to)
		reef.diver.touch_motion=Vector2.UP*minf(1,Vector2(d.x,d.z).length()*.58)
		reef._rise_held=d.y>.25
		reef._sink_held=d.y<-.25
		await physics_frame
	reef.diver.touch_motion=Vector2.ZERO
	reef._rise_held=false
	reef._sink_held=false
	await frames(9)
	check(reef.diver.position.distance_to(to)<1.2,"Swim path %s to %s"%[reef.diver.position,to])

func enter() -> void:
	record=PROFILE.new(save)
	set_meta("willowbrook_profile",record)
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	city=reef.city
	await frames(9)

func _layout() -> void:
	var original:=root.size
	for dims in [Vector2i(360,640),Vector2i(640,360),Vector2i(820,540)]:
		root.size=dims
		await frames(3)
		reef._layout(true)
		await frames(2)
		var rect: Rect2=city.panel.get_global_rect()
		check(root.get_visible_rect().encloses(rect),"Chart fits "+str(dims))
		for btn: Control in [reef.rise,reef.sink,reef.back,city.outer,city.inner,reef.sonar_button,reef.canyon.ability]:
			if btn.visible: check(not btn.get_global_rect().intersects(rect),"Chart clear of "+btn.name+" "+str(dims))
		await snap(str(dims.x))
		if dims.x==640:
			tap(city.outer)
			await frames(18)
			check(city.record==1 and not reef.cargo.tracking,"Touch outer ring")
			tap(city.inner)
			await frames(18)
			check(city.record==9,"Touch inner ring")
	root.size=original
	await frames(3)

func visit(p: Vector3,pitch:=.24) -> void:
	reef.diver.position=p
	reef.diver.velocity=Vector3.ZERO
	reef._yaw=0
	reef._pitch=pitch
	reef.avatar.rotation.y=PI
	reef._update_camera(0)
	await frames(35)

func run() -> void:
	await enter()
	check(BOUNDS.inside(Vector3(-116,-12,-182)) and not BOUNDS.inside(Vector3(-62,-5,-77)),"West boundary")
	check(BOUNDS.limit(Vector3(-101,-15,-78),Vector3(-101,-15,-77)).z==-78,"No shortcut across the corner")
	check(LOG.advance(0,3,1)<0,"Beacon stays dark")
	press(KEY_R)
	await frames(6)
	await snap("sonar")
	press(KEY_R)
	await swim(city.RIDGE)
	await swim(city.CROSSING)
	await swim(Vector3(-84,-15,-89))
	reef._yaw=0
	reef._pitch=.23
	await frames(22)
	await snap("gate")
	check(city.inside and reef.caverns.stage==0,"Ridge route without mirrors")
	await swim(Vector3(-84,-20,-101))
	await snap("avenue")
	await swim(LOG.site(0)+Vector3.BACK*3.5)
	reef._pitch=.17
	await frames(24)
	await snap("sun")
	check(city.selected==0 and city.can_act(),"First carving")
	await _layout()
	pad(JOY_BUTTON_B)
	await frames(18)
	pad(JOY_BUTTON_X)
	await frames(18)
	check(city.record==18,"B and X rotate the rings")
	await enter()
	check(city.record==18 and record.snapshot().stars==0,"Unfinished rings persisted")
	for i in 3:
		await visit(LOG.site(i)+Vector3.BACK*3.7,.19)
		check(city.selected==i and city.can_act(),"Near carving "+str(i))
		await snap("dial"+str(i))
		for j in [1,4,4][i]:
			press(KEY_Q)
			await frames(16)
		for j in [2,2,3][i]:
			press(KEY_E)
			await frames(16)
		print("Seal ",i,": ",city.record," mask ",city.mask," at ",reef.diver.position)
		check(city.mask==((1<<(i+1))-1) and not city.can_act(),"Completed seal "+str(i))
		check(not LOG.save(record,city.record,i,1),"Cannot duplicate a seal")
		await frames(16)
		await snap("won"+str(i))
	await visit(LOG.site(3)+Vector3.BACK*4,.033)
	check(city.selected==3 and city.mask==7 and record.snapshot().stars==18,"Three unlocked seals")
	await snap("altar")
	press(KEY_E)
	await frames(65)
	await snap("waking")
	await frames(65)
	await snap("swirl")
	await frames(90)
	check(city.record==LOG.LIT and city.sites[3].shaft.visible and city.blocks[0].get_node("Windows").visible,"Guardian awake and windows lit")
	check(record.snapshot().stars==30,"Stars total")
	await visit(Vector3(-87,-17,-118),.2)
	await snap("plaza")
	await visit(LOG.site(3)+Vector3.BACK*4,.13)
	press(KEY_E)
	await frames(110)
	check(reef.diver.position.distance_to(reef.spawn_position)<1.5 and reef.swim_controls_active(),"Boat shortcut in same dive")
	check(city.sites[3]==null,"Released the guardian")
	await snap("boat")
	await enter()
	await visit(reef.caverns.EXIT)
	await swim(Vector3(-29,-14,-157))
	await swim(Vector3(-29,-14,-166))
	await swim(Vector3(-43,-21,-166))
	aim(city.SEA_GATE)
	reef._pitch=.19
	await frames(23)
	await snap("east")
	await swim(Vector3(-55,-21,-166))
	check(city.inside and city.mask==15 and record.snapshot().stars==30 and city.sites[3].shaft.visible,"Sea gate and reload")
	check(not LOG.save(record,city.record,3,1),"No duplicate beacon")
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	await frames(18)
	current_scene.room.open_prizes()
	var panel: Control=current_scene.room._gallery
	for i in 4: panel._switch.pressed.emit()
	await frames(12)
	check(panel._case.items.count(null)==0 and panel.wins==[1,1,1,1],"Three seals and a guardian")
	await snap("case")
	panel._inspect(3)
	await frames(10)
	await snap("manta-case")
	unload_current_scene()
	await frames(10)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS city gates, linked rings, touch, keyboard, pad, guardian, boat, prizes and reload")
	quit(failures)
