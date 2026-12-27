extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const LOG:=preload("res://game/scuba/deep_log.gd")
const BOUNDS:=preload("res://game/scuba/reef_bounds.gd")
var save:="user://deep-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var reef: Node3D
var deep: Node3D
var record: RefCounted
var failures:=0
var shots:=OS.get_environment("SCUBA_SHOTS")

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool,label: String) -> void:
	if ok: return
	failures+=1
	push_error(label)

func frames(count: int) -> void:
	for i in count: await physics_frame

func snap(label: String) -> void:
	if shots.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(shots.path_join("deep-"+label+".png"))==OK,label)

func enter() -> void:
	record=PROFILE.new(save)
	set_meta("willowbrook_profile",record)
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	deep=reef.deep
	await frames(12)

func visit(at: Vector3,yaw:=0.0,pitch:=.23) -> void:
	reef.diver.position=at
	reef.diver.velocity=Vector3.ZERO
	reef.avatar.rotation.y=yaw+PI
	reef._yaw=yaw
	reef._pitch=pitch
	reef._update_camera(0)
	await frames(14)

func tap() -> void:
	check(deep.action.visible,"Touch action at "+str(deep.step))
	for down in [true,false]:
		var e:=InputEventScreenTouch.new()
		e.index=3
		e.pressed=down
		e.position=deep.action.get_global_rect().get_center()
		root.push_input(e,true)
	await frames(4)

func ride(i: int) -> void:
	await visit(LOG.vent(i,0),-1.5,.1)
	check(deep.thermal==i,"Entered the column")
	for f in 360:
		if deep.thermal<0: break
		var p: Vector3=reef.diver.position
		var d:=LOG.core(i,p.y+3)-p
		reef.diver.touch_motion=Vector2(d.x,d.z).rotated(reef._yaw).limit_length(5)/5
		await physics_frame
		if f==93: await snap("ride"+str(i))
	reef.diver.touch_motion=Vector2.ZERO
	await frames(12)
	check(deep.step==i+2,"Rise through thermal %d at %s"%[i,reef.diver.position])

func run() -> void:
	check(BOUNDS.inside(Vector3(88,-56,-172)) and not BOUNDS.inside(Vector3(115,-8,-217)),"Bounds")
	check(BOUNDS.limit(Vector3(-.08,-15,-168),Vector3(.08,-15,-168)).x>0,"West crossing")
	check(BOUNDS.limit(Vector3(62,-7,-107.9),Vector3(62,-7,-108.1)).z< -108,"East crossing")
	var edge:=BOUNDS.limit(Vector3(27,-15,-108.1),Vector3(27,-15,-107.9))
	check(BOUNDS.inside(edge) and BOUNDS.limit(edge,edge+Vector3.BACK*.1)==edge,"Slide along the southern lip")
	await enter()
	check(not reef.art.stream.active("InkGarden"),"Spawn residency")
	await visit(Vector3(22,-18,-139),0,.31)
	check(deep.inside and not reef.city.inside and not reef.canyon._inside,"West approach")
	await snap("bell")
	await visit(LOG.pocket(0)+Vector3.DOWN*4)
	reef._rise_held=true
	await frames(105)
	reef._rise_held=false
	await frames(34)
	check(deep.air==0 and deep.step==1 and reef._bubbles.volume_db< -30,"West air")
	await snap("air")
	await visit(Vector3(43,-43,-151),0,.62)
	check(reef._bubbles.volume_db> -20,"Return to water")
	await snap("vent")
	await visit(LOG.vent(0,2))
	check(deep.step==1,"Cannot skip a current")
	await visit(LOG.vent(0,0))
	await visit(LOG.vent(0,1)+Vector3.RIGHT*7)
	check(deep.thermal<0 and deep.step==1,"Lost current")
	await ride(0)
	await ride(1)
	await visit(LOG.pocket(1))
	await frames(46)
	check(deep.step==4 and not reef.canyon.patrol.danger,"East air")
	await visit(LOG.target(4)+Vector3.BACK*3.9,0,.17)
	await snap("inky")
	var size_before:=root.size
	for size in [Vector2i(360,640),Vector2i(640,360),Vector2i(820,540)]:
		root.size=size
		await frames(3)
		reef._layout(true)
		await frames(3)
		var button: Rect2=deep.action.get_global_rect()
		check(deep.action.visible and root.get_visible_rect().encloses(button),"Button fits "+str(size))
		for b in [reef.rise,reef.sink,reef.back,reef.sonar_button,reef.nursery.action]:
			if b.visible: check(not b.get_global_rect().intersects(button),"Touch overlap "+b.name)
	root.size=size_before
	await frames(6)
	await tap()
	check(deep.step==5,"Meet Inky")
	await frames(55)
	await snap("clue")
	await frames(182)
	check(deep.water.clouds[0].visible and deep.water.fans[2].visible,"Ink and lookalikes")
	await snap("ink")
	await visit(LOG.fan(0,2)+Vector3.BACK*3.4)
	await tap()
	check(deep.step==5 and record.snapshot().stars==20,"Decoy")
	await visit(Vector3(0,-2,18))
	check(deep.water==null and not reef.art.stream.active("Deep/basin"),"Unload trench")
	await enter()
	check(deep.step==5,"Resume clue after reload")
	for i in 3:
		await visit(LOG.target(5+i)+Vector3.BACK*3.8)
		await frames(146)
		if i==0: await snap("fan")
		await tap()
		check(deep.step==6+i,"Reach fan "+str(i))
	await frames(295)
	await visit(LOG.target(7)+Vector3(0,5,12))
	await snap("home")
	check(deep.step==8 and record.snapshot().stars==40 and deep.water.jellies[20].visible,"Garden and Stars")
	check(not LOG.save(record,8) and not LOG.save(record,3),"No duplicate prizes")
	await visit(Vector3(56,-67,-170))
	check(absf(reef.diver.position.y+59.1)<.1,"60 m seabed")
	await visit(Vector3(62,-7,-101))
	check(not deep.inside and reef.canyon._inside,"Safe return route")
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	await frames(18)
	current_scene.room.open_prizes()
	var panel: Control=current_scene.room._gallery
	for i in 6: panel._switch.pressed.emit()
	await frames(18)
	check(panel.wins==[1,1,1,1] and panel._case.items.count(null)==0,"Four Deep models")
	await snap("case")
	unload_current_scene()
	await frames(6)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS trench, air, current steering, missed current, touch, ink, reload, garden, prizes and exits")
	quit(failures)
