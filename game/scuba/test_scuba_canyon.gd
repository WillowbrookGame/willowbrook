extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const LOG:=preload("res://game/scuba/canyon_log.gd")
const BOUNDS:=preload("res://game/scuba/reef_bounds.gd")
var path:="user://canyon-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var reef: Node3D
var canyon: Node3D
var failures:=0
var shots:=OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if ok: return
	failures+=1
	push_error(label)

func frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("canyon-"+label+".png"))==OK,label)

func press(key: Key) -> void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=key
		e.physical_keycode=key
		e.pressed=down
		root.push_input(e,true)

func pad(code: JoyButton) -> void:
	for down in [true,false]:
		var event:=InputEventJoypadButton.new()
		event.device=0
		event.button_index=code
		event.pressed=down
		root.push_input(event,true)

func tap(button: Button) -> void:
	for down in [true,false]:
		var event:=InputEventScreenTouch.new()
		event.index=2
		event.position=button.get_global_rect().get_center()
		event.pressed=down
		root.push_input(event,true)

func face(at: Vector3) -> void:
	var delta: Vector3=at-reef.diver.position
	reef._yaw=atan2(-delta.x,-delta.z)
	reef._pitch=clampf(-delta.normalized().y+.22,-.45,.91)

func place(at: Vector3,aim: Vector3) -> void:
	reef.diver.position=at
	reef.diver.velocity=Vector3.ZERO
	face(aim)
	reef._update_camera(0)
	await frames(4)

func swim(to: Vector3) -> bool:
	for i in 550:
		var d: Vector3=to-reef.diver.position
		if d.length()<=1.28: break
		if Vector2(d.x,d.z).length()>.56: face(to)
		reef.diver.touch_motion=Vector2.UP*minf(1.0,Vector2(d.x,d.z).length()*.47)
		reef._rise_held=d.y>.41
		reef._sink_held=d.y<-.41
		if canyon.patrol.threat>.25 and canyon.patrol.cool<=0 and not canyon.ride.riding: press(KEY_G)
		await physics_frame
		if canyon.ride.finale>0: break
	reef._rise_held=false
	reef._sink_held=false
	reef.diver.touch_motion=Vector2.ZERO
	if canyon.ride.finale<=0: await frames(10)
	var good: bool=canyon.ride.finale>0 or reef.diver.position.distance_to(to)<2.65
	check(good,"Route blocked at %s heading to %s"%[reef.diver.position,to])
	return good

func setup() -> void:
	set_meta("willowbrook_profile",PROFILE.new(path))
	set_meta("willowbrook_save_override",path)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	canyon=reef.canyon
	await frames(12)

func run() -> void:
	await setup()
	var patrol: Node3D=canyon.patrol
	check(BOUNDS.inside(Vector3(71,-9,-108)) and not BOUNDS.inside(Vector3(40,-9,-82)),"North extension")
	check(BOUNDS.limit(Vector3(58,-9,-96),Vector3(57,-9,-96))==Vector3(58,-9,-96),"Slide along west cliff")
	await place(Vector3(71,-7,-48),canyon.ENTRY)
	await snap("entry")
	await swim(Vector3(71,-7,-60))
	var original:=root.size
	for window in [Vector2i(360,640),Vector2i(640,360),Vector2i(768,432)]:
		root.size=window
		await frames(4)
		reef._layout(true)
		var rect: Rect2=canyon.ability.get_global_rect()
		check(root.get_visible_rect().encloses(rect),"Touch controls in bounds")
		check(not rect.intersects(canyon.meter.get_global_rect()),"Bubbles clear of timing strip")
		check(not rect.intersects(reef.rise.get_global_rect()),"Bubbles clear of Up")
		if window.x==640:
			check(canyon.ability.visible and not canyon.ability.disabled,"Bubbles ready at sheltered entry")
			tap(canyon.ability)
			await frames(4)
			check(patrol.lure>0,"Touch bubble decoy")
	root.size=original
	await frames(4)
	reef._layout(false)
	await swim(Vector3(71,-7,-67))
	await swim(Vector3(69,-8,-97))
	check(not patrol.danger and patrol.grace==0,"Sheltered passage without a scooter")
	await swim(Vector3(70,-7,-62))
	await place(Vector3(86,-22,-74),LOG.point(0))
	check(patrol.hidden,"Kelp protects swimmer")
	await place(Vector3(90,-17,-74),LOG.point(0))
	patrol.sharks[0].position=reef.diver.position+Vector3.RIGHT
	patrol.heat[0]=1
	await frames(3)
	check(patrol.grace>0 and patrol.push.length()>0 and canyon.step==0,"Bump gives grace without losing the dive")
	await frames(164)
	await place(Vector3(91.4,-15,-71),LOG.point(0))
	await snap("rescue")
	for site in 4:
		var point:=LOG.point(site)
		if not await swim(point): await place(point+Vector3.BACK,point)
		await frames(10)
		if site==0:
			press(KEY_G)
			await frames(3)
			check(patrol.lure>0 and patrol.plume.visible,"Bubble diversion")
			canyon.cycle=.08
			press(KEY_E)
			check(canyon.beats==0 and canyon.step==0,"Early tap misses")
		if site==3:
			pad(JOY_BUTTON_X)
		else:
			for t in 420:
				if canyon.step>site: break
				if patrol.threat>.17 and patrol.cool<=0: press(KEY_G)
				if canyon.cycle>.435 and canyon.cycle<.52:
					if site==1 and canyon.beats==0: await snap("cut")
					press(KEY_E)
				await physics_frame
		check(canyon.step==site+1,"Site %d saved, got %d"%[site,canyon.step])
		if failures>3: break
		if site==2:
			await setup()
			patrol=canyon.patrol
			check(canyon.step==3 and not canyon.lines[1].visible,"Resume after cutting both lines")
			await place(Vector3(90,-17,-74),LOG.point(0))
	if canyon.step==4:
		await frames(25)
		await snap("free")
		for i in range(4,7):
			await swim(LOG.point(i))
			await frames(6)
			check(canyon.step==i+1,"Escort through arch "+str(i))
		await frames(66)
		check(canyon.ride.riding and reef.diver.position.y>1 and canyon.ride.finale>0,"Pod leap above surface")
		await snap("leap")
		await frames(181)
		check(reef._profile.snapshot().stars==15 and reef.diver.position.y<0,"Rescue Stars and splashdown")
		press(KEY_E)
		await frames(3)
		check(not canyon.ride.riding,"Dismount keeps diver at reef")
		await setup()
		pad(JOY_BUTTON_LEFT_STICK)
		await frames(8)
		check(canyon.ride.riding and reef.avatar.has_node("Echo"),"Controller call on a later dive")
		reef.diver.touch_motion=Vector2.UP
		reef._rise_held=true
		await frames(53)
		check(canyon.ride.jump>0 and reef.diver.position.y>1,"Player controlled leap")
		reef.diver.touch_motion=Vector2.ZERO
		reef._rise_held=false
		await frames(190)
		press(KEY_G)
		check(canyon.patrol.grace>0 and canyon.ride.pulse>4,"Pulse scatters sharks")
		await snap("ride")
		for i in [8,7,9]:
			var p:=LOG.point(i)
			await place(p+Vector3.BACK*1.4,p)
			press(KEY_E)
			await frames(4)
			check(not canyon.finds[i-7].visible and canyon.ride.riding,"Relic "+str(i))
		check(canyon.record==63 and reef._profile.snapshot().stars==35,"Full set bonus")
		check(reef.avatar.get_node("Echo").royal,"Golden fins")
		check(LOG.save(reef._profile,9)==63 and reef._profile.snapshot().stars==35,"No repeat rewards")
		await place(Vector3(81,-13,-71),LOG.point(0))
		await snap("gold")
		set_meta("room_destination","dive_shop")
		change_scene_to_file("res://game/room.tscn")
		await scene_changed
		await frames(15)
		current_scene.room.open_prizes()
		var panel: Control=current_scene.room._gallery
		panel._switch.pressed.emit()
		panel._switch.pressed.emit()
		await frames(18)
		check(panel._case.items.count(null)==0 and panel._page==panel.Shelf.CANYON,"Four inspectable prizes")
		await snap("case")
		panel._inspect(0)
		await frames(14)
		await snap("echo")
	else: check(false,"No escort")
	unload_current_scene()
	await frames(10)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(path+suffix): DirAccess.remove_absolute(path+suffix)
	if failures==0: print("PASS canyon traversal, cover, chase, calls, cuts, escort, reunion, persistence and case")
	quit(1 if failures else 0)
