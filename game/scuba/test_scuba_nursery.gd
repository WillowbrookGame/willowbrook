extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const LOG:=preload("res://game/scuba/nursery_log.gd")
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
	check(root.get_texture().get_image().save_png(shots.path_join("nursery-"+label+".png"))==OK,label)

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
	if record.snapshot().city_log==0:
		var data: Dictionary=record.snapshot()
		data.city_log=262144
		check(record.commit(data),"Lit city fixture")
	set_meta("willowbrook_profile",record)
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	city=reef.nursery
	await frames(9)

func visit(p: Vector3,pitch:=.24) -> void:
	reef.diver.position=p
	reef.diver.velocity=Vector3.ZERO
	reef._yaw=0
	reef._pitch=pitch
	reef.avatar.rotation.y=PI
	reef._update_camera(0)
	await frames(35)

func approach(i: int) -> void:
	var to:=LOG.point("arch",i)+Vector3.BACK*2.75
	await swim(to)
	reef._yaw=0
	reef._pitch=.16
	reef._update_camera(0)
	await frames(19)
	check(city.can_act() and city._close_command()==0,"Ready at arch "+str(i))

func touch_layout() -> void:
	var original:=root.size
	for dims in [Vector2i(360,640),Vector2i(640,360),Vector2i(820,540)]:
		root.size=dims
		await frames(3)
		reef._layout(true)
		await frames(2)
		var chart: Rect2=city.panel.get_global_rect()
		check(city.panel.visible and city.action.visible and root.get_visible_rect().encloses(chart),"Tide chart fits "+str(dims))
		for btn: Control in [reef.rise,reef.sink,reef.back,city.action,reef.sonar_button,reef.canyon.ability]:
			if btn.visible: check(not btn.get_global_rect().intersects(chart),"No tide chart overlap with "+btn.name+" "+str(dims))
		await snap("touch-"+str(dims.x))
	root.size=original
	await frames(3)

func align(ms: int) -> void:
	for i in 400:
		if absf(fposmod(city._now(),6000)-ms)<93: return
		await physics_frame
	check(false,"Tide clock")

func ride_to(target: Vector3) -> void:
	for i in 520:
		var d: Vector3=target-reef.diver.position
		if d.length()<2.05: break
		var angle:=angle_difference(reef._yaw,atan2(-d.x,-d.z))
		reef.diver.touch_motion=Vector2(clampf(-angle*2,-1,1),-clampf(1-absf(angle)*.72,0,1))
		reef._rise_held=d.y>.5
		reef._sink_held=d.y<-.5
		await physics_frame
	reef._rise_held=false
	reef._sink_held=false
	reef.diver.touch_motion=Vector2.ZERO
	check(reef.diver.position.distance_to(target)<3.1,"Manta gate %s, got %s"%[target,reef.diver.position])

func run() -> void:
	check(BOUNDS.inside(Vector3(-116,-21,-234)) and not BOUNDS.inside(Vector3(-77,-9,-235)),"Nursery bounds")
	var configs:=0
	for i in 16:
		var open:=false
		for k in 60:
			if LOG.blocked_vent(3+i*16,k*100.0)<0: open=true
		if open: configs+=1
	check(configs==1,"One coherent sluice configuration")
	await enter()
	await visit(Vector3(-86.42,-22,-146))
	await swim(Vector3(-86.42,-22,-176))
	await swim(Vector3(-89,-20,-187))
	await frames(20)
	await snap("vista")
	await approach(0)
	await snap("greet")
	press(KEY_E)
	await frames(18)
	check(city.step==1 and record.snapshot().stars==0,"Meet the pup")
	await approach(1)
	await align(4060)
	press(KEY_E)
	await frames(83)
	await snap("miss")
	await frames(140)
	check(city.step==1 and city._leg==0 and record.snapshot().stars==0,"A miss costs no progress")
	await align(1400)
	press(KEY_E)
	await frames(117)
	await snap("swimming")
	await frames(132)
	check(city.step==2 and record.snapshot().stars==4,"First shelter")
	await approach(2)
	await align(1200)
	await snap("twin")
	pad(JOY_BUTTON_X)
	await frames(250)
	check(city.step==3 and record.snapshot().stars==10,"Twin crossing")
	await swim(LOG.point("valves",0)+Vector3.BACK*2.7)
	reef._yaw=0
	reef._pitch=.17
	await frames(25)
	await snap("wheel")
	await touch_layout()
	for i in 3:
		press(KEY_E)
		await frames(21)
	check(city.record==51,"West wheel persisted")
	await enter()
	check(city.record==51 and record.snapshot().stars==10,"Reload midway through the sluices")
	await visit(LOG.point("valves",1)+Vector3.BACK*3.3)
	reef._layout(true)
	await frames(5)
	for i in 2:
		tap(city.action)
		await frames(24)
	check(city.record==179 and city._tuned(),"Touch controls synchronize the vents")
	await approach(3)
	await snap("aligned")
	await align(1060)
	press(KEY_E)
	await frames(120)
	await snap("crossing")
	await frames(189)
	await snap("reunion")
	await frames(240)
	check(city.step==4 and record.snapshot().stars==25 and not city.water.bars.visible,"Restored nursery")
	check(city.water.shoal.visible and city.water.garden.visible,"Living garden")
	await snap("restored")
	press(KEY_E)
	await frames(50)
	check(city.riding and reef.network_scooter()=="manta" and reef.avatar.has_node("Manta"),"Ride the guardian")
	await snap("riding")
	for i in 4:
		if not city.riding: break
		await ride_to(LOG.point("flight",i))
		check(city.step==5+i,"Sky gate "+str(i))
		if i==1: await snap("glide")
	await frames(38)
	pad(JOY_BUTTON_X)
	await frames(36)
	check(not city.riding and reef.network_scooter()=="","Dismount")
	await visit(reef.spawn_position)
	check(city.water==null,"Nursery released")
	await enter()
	await visit(LOG.point("arch",3)+Vector3.BACK*3.6)
	check(city.step==8 and record.snapshot().stars==35 and city.water.garden.visible,"Gates and rewards after reload")
	check(not LOG.save(record,8,0,0),"No duplicate completion")
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	await frames(18)
	current_scene.room.open_prizes()
	var panel: Control=current_scene.room._gallery
	for i in 5: panel._switch.pressed.emit()
	await frames(16)
	check(panel.wins==[1,1,1,1] and panel._case.items.count(null)==0,"Four nursery models")
	await snap("case")
	unload_current_scene()
	await frames(10)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS nursery, missed call, linked sluices, tablet touch, reunion, manta flight, shelf and reload")
	quit(failures)
