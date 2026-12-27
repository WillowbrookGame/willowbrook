extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const PATH:=preload("res://game/scuba/prism_path.gd")
const BOUNDS:=preload("res://game/scuba/reef_bounds.gd")
var save:="user://mirror-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]
var reef: Node3D
var cave: Node3D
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
	check(root.get_texture().get_image().save_png(shots.path_join("prism-"+label+".png"))==OK,label)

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
	for i in 380:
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
	cave=reef.caverns
	await frames(9)

func _solver() -> void:
	for i in 3:
		var room: Dictionary=PATH.RULES.data.rooms[i]
		var solved:=0
		for n in (1<<(3*(i+1))):
			var path:=PATH.trace(room,n)
			if path.solved: solved+=1
			check(path.segments.size()<=48,"Ray loops terminate")
		check(solved>=1 and solved<=4 and not PATH.trace(room,0).solved and PATH.trace(room,0,true).solved,"Puzzle %d configurations %d"%[i,solved])
	check(BOUNDS.inside(Vector3(-29,-25,-154)) and not BOUNDS.inside(Vector3(1,-27,-98)),"New region only")
	check(BOUNDS.limit(Vector3(-.01,-22,-98),Vector3(.04,-22,-98))==Vector3(0,-22,-98),"No snapping to old northern edge")

func _layout() -> void:
	var original:=root.size
	for dims in [Vector2i(360,640),Vector2i(640,360),Vector2i(820,540)]:
		root.size=dims
		await frames(3)
		reef._layout(true)
		await frames(2)
		var rect: Rect2=cave.panel.get_global_rect()
		check(root.get_visible_rect().encloses(rect),"Chart fits "+str(dims))
		for btn: Control in [reef.rise,reef.sink,reef.back,cave.left,cave.right,reef.sonar_button,reef.canyon.ability]:
			if btn.visible: check(not btn.get_global_rect().intersects(rect),"Chart clear of "+btn.name+" "+str(dims))
		await snap(str(dims.x))
		if dims.x==640:
			tap(cave.right)
			await frames(18)
			check(cave.record==1 and not reef.cargo.tracking,"Touch clockwise")
			tap(cave.left)
			await frames(18)
			check(cave.record==0,"Touch reverse")
	root.size=original
	await frames(5)
	reef._layout()

func run() -> void:
	_solver()
	await enter()
	reef.diver.position=Vector3(-25,-23,-55)
	await swim(Vector3(-21,-25,-62))
	await swim(Vector3(-21,-25,-69))
	aim(PATH.HOME)
	await frames(23)
	await snap("mouth")
	await swim(PATH.HOME)
	await swim(Vector3(-21,-25,-83))
	await frames(14)
	await snap("hall")
	check(cave.current==0 and cave.panel.visible,"From old tunnel to Sunstone Hall")
	# Hit the locked stone slab through its central opening.
	await swim(Vector3(-24,-25,-100))
	aim(Vector3(-25,-25,-104))
	reef.diver.touch_motion=Vector2.UP
	await frames(69)
	reef.diver.touch_motion=Vector2.ZERO
	await frames(16)
	check(reef.diver.position.z> -104,"First gate blocks passage")
	for i in 3:
		var hall: Node3D=cave.halls[i]
		for k in hall.mirrors.size():
			var dest: Vector3=hall.mirrors[k].position+Vector3(1,0,2.1)
			await swim(dest)
			aim(hall.mirrors[k].position)
			await frames(24)
			check(cave.selected==k and cave.can_turn(),"Reached mirror %d / %d"%[i,k])
			if i==0:
				await snap("first")
				await _layout()
				pad(JOY_BUTTON_X)
				await frames(17)
				check(cave.record==1,"X right")
				pad(JOY_BUTTON_B)
				await frames(17)
				check(cave.record==0 and not reef.cargo.tracking,"B left")
			for j in 3:
				press(KEY_Q if (i==0 or (i==1 and k==1) or (i==2 and k==0)) else KEY_E)
				await frames(19)
			if i==1 and k==0:
				check(PROFILE.new(save).snapshot().prism_log==515,"Unfinished mirror position persists")
				var at: Vector3=reef.diver.position
				await enter()
				reef.diver.position=at
				hall=cave.halls[1]
				await frames(8)
				check(cave.stage==1 and hall.path.used.has(1) and not cave.halls[0].gate.collision_layer,"Reloaded with first door open")
			if i==2 and k==0: check(hall.path.hit.size()==1 and cave.stage==2,"One star cannot open the split gate")
		check(cave.stage==i+1,"Solved hall %d, state %d"%[i,cave.record])
		if cave.stage!=i+1: break
		aim(PATH.door(hall.room))
		await frames(62)
		await snap("open"+str(i))
		if i==1: await swim(Vector3(-30,-25,-123))
		await swim(PATH.door(hall.room))
		if i<2:
			await swim(PATH.door(hall.room)+Vector3.FORWARD*4.5)
			aim(PATH.at(cave.halls[i+1].room,Vector2.ZERO))
			await frames(18)
			await snap("room"+str(i+1))
	if cave.stage==3:
		check(cave._lamp.visible and record.snapshot().stars==20,"Prism Lantern plus 20 Stars")
		reef.diver.touch_motion=Vector2.UP
		reef._yaw=0
		await frames(31)
		reef.diver.touch_motion=Vector2.ZERO
		await frames(270)
		check(reef.diver.position.y> -1.2,"Surface vent outside the vault")
		await enter()
		check(cave.stage==3 and cave._lamp.visible and record.snapshot().stars==20,"Next dive keeps light and rewards")
		check(PATH.turn(record,0,0,1)<0 and record.snapshot().stars==20,"No double claims")
		await snap("lantern")
		set_meta("room_destination","dive_shop")
		change_scene_to_file("res://game/room.tscn")
		await scene_changed
		await frames(18)
		current_scene.room.open_prizes()
		var panel: Control=current_scene.room._gallery
		for i in 3: panel._switch.pressed.emit()
		await frames(12)
		check(panel._case.items.count(null)==0 and panel.wins==[1,1,1,1],"Three mementos and lantern")
		await snap("case")
		panel._inspect(3)
		await frames(10)
		await snap("lamp-case")
	unload_current_scene()
	await frames(10)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS prism paths, original tunnel, locked gates, inputs, split, lift, Stars, lantern and reload")
	quit(failures)
