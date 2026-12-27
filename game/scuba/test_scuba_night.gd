extends SceneTree
const LOG:=preload("res://game/scuba/night_log.gd")
const PROFILE:=preload("res://game/progression/profile.gd")
var save:="user://night-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var record: RefCounted
var reef: Node3D
var failures:=0
var shots:=OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if not ok:
		push_error(label)
		failures+=1

func frames(n: int) -> void:
	for i in n: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("night-"+label+".png"))==OK,label)

func visit(p: Vector3,yaw:=0.0,pitch:=.23) -> void:
	reef.diver.position=p
	reef.diver.velocity=Vector3.ZERO
	reef._yaw=yaw
	reef._pitch=pitch
	reef.avatar.rotation.y=yaw+PI
	reef._update_camera(0)
	await frames(18)

func circle(i: int) -> void:
	var center:=LOG.site(i)
	await visit(center+Vector3.BACK*4.4)
	var bloom: Node3D=reef.night
	check(bloom.near==i and bloom.groups[i]!=null,"Jelly in reach "+str(i))
	await snap("start"+str(i))
	# Follow the orbit with the same movement vector as a touch stick.
	for j in 440:
		var d: Vector3=reef.diver.position-center
		var offset:=Vector2(d.x,d.z)
		var tangent:=offset.orthogonal().normalized()*(1 if i%2 else -1)
		reef.diver.touch_motion=(tangent*.82-offset.normalized()*(offset.length()-4.4)*.72).limit_length()
		if j==103: await snap("orbit"+str(i))
		await physics_frame
		if bloom.mask&(1<<i): break
	reef.diver.touch_motion=Vector2.ZERO
	await frames(35)
	check(bloom.mask&(1<<i)!=0,"Circle "+str(i)+" at "+str(reef.diver.position)+" arc "+str(bloom.arc))
	check(bloom.groups[i].get_child(9).visible,"School returns")
	if i==0 or i==3: await snap("bloom"+str(i))

func run() -> void:
	record=PROFILE.new(save)
	set_meta("willowbrook_profile",record)
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	var shop:=current_scene
	shop.player.position=Vector3(-1.5,.04,0)
	shop._interact()
	var original:=root.size if root.size.x>300 else Vector2i(960,600)
	var start: Button=shop.room._panel.find_child("NightDive",true,false)
	for size in [Vector2i(360,640),Vector2i(640,360),original]:
		root.size=size
		await frames(4)
		for button: Button in shop.room._panel.find_children("*","Button",true,false):
			check(root.get_visible_rect().encloses(button.get_global_rect()),button.text+" fits "+str(size))
	await snap("shop")
	start.pressed.emit()
	check(shop.room._trip.night,"Board for night dive")
	shop.room._trip.cancel()
	await frames(3)
	check(not has_meta("scuba_night"),"Cancel does not change the next trip")
	shop._interact()
	shop.room._panel.find_child("NightDive",true,false).pressed.emit()
	var trip: Control=shop.room._trip
	await frames(76)
	await snap("out")
	trip.request_skip()
	await scene_changed
	reef=current_scene
	await frames(64)
	check(reef.night_dive() and reef.art.night and not has_meta("scuba_night"),"Night carried through crossing")
	check(reef.art._sun.light_energy<.65 and reef.art._sea.get_shader_parameter("night"),"Moonlight")
	await snap("spawn")
	await visit(LOG.site(0)+Vector3.BACK*4.4)
	for i in 100:
		var a:=sin(i*.12)*1.35
		reef.diver.position=LOG.site(0)+Vector3(4.4*sin(a),0,4.4*cos(a))
		await physics_frame
	check(record.snapshot().night_log==0,"Do not count backtracking")
	await circle(0)
	await visit(Vector3(-1,-3.4,12),PI-.56,.08)
	await snap("boat")
	await visit(Vector3(-1,-.4,12),PI-.56,.18)
	await snap("surface")
	await visit(Vector3(0,-6,0),0,.31)
	reef._toggle_sonar()
	await frames(8)
	await snap("sonar")
	reef._toggle_sonar()
	await circle(2)
	check(reef.night.groups[0]==null,"Far jelly released")
	await circle(1)
	check(reef.night.nearest(reef.diver.position)==3,"Sonar tracks the last unlit jelly")
	check(reef.sonar._deep_entrance(reef.diver.position)==Vector3(66,-7,-70),"Starfall via the canyon")
	await visit(Vector3(-24,-9,-164))
	check(reef.sonar._deep_entrance(reef.diver.position)==Vector3(16,-10,-164),"Starfall via the western ruins")
	await circle(3)
	check(record.snapshot().night_log==15 and record.snapshot().stars==30,"Server equivalent totals")
	check(not LOG.save(record,15,3),"Cannot repeat an award")
	await visit(Vector3(0,-3.5,14))
	check(reef.night.groups[0].get_child(10).visible and reef.night.friend!=null and reef.night.friend.visible,"Reloaded school and companion")
	await frames(98)
	await snap("companion")
	await visit(reef.boarding.ladder.global_position+Vector3.FORWARD*.65)
	reef.boarding.offer()
	reef.boarding.confirm()
	check(reef.boarding.trip.night,"Moonlit ride home")
	await frames(36)
	await snap("home")
	reef.boarding.trip.request_skip()
	await scene_changed
	await frames(16)
	current_scene.room.open_prizes()
	var panel: Control=current_scene.room._gallery
	for i in 7: panel._switch.pressed.emit()
	await frames(12)
	check(panel.wins==[1,1,1,1] and panel._case.items.count(null)==0,"Four jellies in the case")
	await snap("case")
	record=PROFILE.new(save)
	set_meta("willowbrook_profile",record)
	set_meta("scuba_night",true)
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	await frames(14)
	check(current_scene.night.friend!=null and current_scene.night.friend.visible and current_scene.night.mask==15,"Night unlock survives restart")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	await frames(14)
	check(not current_scene.night_dive() and not current_scene.art.night and current_scene.art._sun.light_energy>.72,"Daylight remains the default")
	unload_current_scene()
	await frames(10)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS moonlight, crossings, touch circles, backtracking, streaming, four prizes, companion and daylight")
	quit(failures)
