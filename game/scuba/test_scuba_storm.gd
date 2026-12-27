extends SceneTree
const PROFILE:=preload("res://game/progression/profile.gd")
const ROTATION:=preload("res://game/scuba/reef_rotation.gd")
var reef: Node3D
var storm: Node3D
var failures:=0
var shots:=OS.get_environment("SCUBA_SHOTS")
var save:="user://salvage-%d-%d.cfg"%[OS.get_process_id(),Time.get_ticks_usec()]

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
	var prefix:="storm-night-" if OS.get_environment("STORM_NIGHT")=="1" else "storm-"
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

func press(side: int) -> void:
	if side: storm.meter.right.pressed.emit()
	else: storm.meter.left.pressed.emit()
	await frames(18)

func run() -> void:
	var profile:=PROFILE.new(save)
	set_meta("willowbrook_profile",profile)
	set_meta("willowbrook_save_override",save)
	set_meta("fishing_save_override","")
	if OS.get_environment("STORM_NIGHT")=="1": set_meta("scuba_night",true)
	change_scene_to_file("res://game/scuba/reef.tscn")
	await scene_changed
	reef=current_scene
	storm=reef.storm
	var rotation: RefCounted=reef.encounters
	rotation.begin("storm",0,0)
	rotation.current.lane=0
	await frames(20)
	var packet:={"type":"world","zone":"reef","players":[],"presence":[],"reefElapsedMs":20000,"reefEvent":rotation.current.duplicate(true)}
	var schema:=preload("res://game/network/browser/message_schema.gd")
	check(not schema.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Valid storm packet")
	packet.reefEvent.loads[1][0]=99
	check(schema.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Bad pressure rejected")
	check(storm.scene!=null and not reef.sub.inside,"Cargo only")
	var a:=Vector3(-22,0,-17)
	reef._toggle_sonar()
	await visit(Vector3(0,-3,14),4.)
	await snap("sonar")
	reef._toggle_sonar()
	await visit(a+Vector3(0,-.52,13),12.95,.075)
	await snap("ship")
	await visit(a+Vector3(0,-.62,8),14.42,.15)
	await snap("splash")
	await visit(a+Vector3(0,-4,6),19.6,.1)
	await snap("sink")
	await visit(a+Vector3(0,-7,3),21.7)
	check(storm.job==0 and storm.meter.visible,"Catch sinking load")
	key(KEY_Q)
	await frames(18)
	key(KEY_E)
	await frames(18)
	var row: Array=rotation.current.loads[0]
	check(row.slice(0,2)==[1,1] and row[3]==1,"Clipped both bags and intercepted")
	await press(0)
	await press(0)
	check(row[0]==1 and storm.meter.warning>0,"Pressure vents")
	await visit(a+Vector3(0,-9,2.8),24.7)
	await press(0)
	await press(1)
	await snap("bags")
	for i in 4: await press(i%2)
	check(row[2]>0 and profile.snapshot().stars==9,"Airborne bonus and single payout")
	await frames(35)
	await snap("lift")
	await visit(Vector3(153,-9,-40),45.)
	check(storm.scene==null,"Unload ship and cargo")
	await visit(Vector3(-2,-15,-13.8),56.,.32)
	check(storm.scene!=null and storm.job==1 and not storm.scene.boxes[0].visible and reef.art.storm==0,"Recovery after reloading")
	await snap("bed")
	for button in [JOY_BUTTON_B,JOY_BUTTON_X]:
		var input:=InputEventJoypadButton.new()
		input.button_index=button
		input.pressed=true
		reef._route_pad(input)
		await frames(18)
	check(rotation.current.loads[1].slice(0,2)==[1,1],"Controller clips")
	for i in 8: await press(i%2)
	check(profile.snapshot().stars==17,"Floor recovery")
	await visit(Vector3(18,-15,-13.8),80.,.32)
	check(storm.job==2,"Third container")
	root.size=Vector2i(360,640)
	await process_frame
	reef._layout(true)
	await frames(3)
	for button in [storm.meter.left,storm.meter.right]:
		var rect: Rect2=button.get_global_rect()
		for control in [reef.move_stick,reef.look_stick,reef.rise,reef.sink]:
			check(not control.get_global_rect().intersects(rect),"Bag %s %s clear of %s %s"%[button.text,rect,control.name,control.get_global_rect()])
		for down in [true,false]:
			var tap:=InputEventScreenTouch.new()
			tap.index=5
			tap.pressed=down
			tap.position=rect.get_center()
			root.push_input(tap,true)
		await frames(18)
	check(rotation.current.loads[2].slice(0,2)==[1,1],"Portrait touch clips")
	root.size=Vector2i(1080,664)
	await process_frame
	reef._layout(false)
	for i in 10: await press(i%2)
	check(profile.snapshot().stars==27 and storm.closest==-1,"All recovered")
	await visit(Vector3(0,-3,14),181.)
	check(reef.reef_event.id=="idle" and storm.scene==null and not storm.meter.visible,"Quiet interval")
	var next: float=rotation.current.next
	check(next>=300 and next<=600,"Variable delay")
	await visit(Vector3(0,-3,14),next+18)
	check(reef.reef_event.id in ["kestrel","gear"],"No immediate repeat")
	var again: float=rotation.current.next
	rotation.begin("storm",int(again),rotation.current.cycle+1)
	await visit(Vector3(0,-3,14),again+23)
	check(reef.reef_event.id=="storm" and rotation.current.loads[0]==[0,0,0,0,0],"Fresh load state")
	var data: Dictionary=PROFILE.new(save).snapshot()
	check(data.stars==27 and data.storm_log>0,"Reward persisted")
	data.storm_log=15
	profile.commit(data)
	set_meta("room_destination","dive_shop")
	change_scene_to_file("res://game/room.tscn")
	await scene_changed
	await frames(12)
	var shop: Node=current_scene.room
	check(shop._tank.finds.size()==4,"Tank displays finds")
	shop.open_prizes()
	var panel: Control=shop._gallery
	for i in 9: panel._switch.pressed.emit()
	await frames(8)
	check(panel.wins==[1,1,1,1] and panel._case.items.count(null)==0,"Salvage shelf")
	await snap("case")
	shop.open_aquarium()
	await frames(15)
	check(shop._panel.tank.finds.size()==4,"Aquarium closeup")
	await snap("aquarium")
	unload_current_scene()
	await frames(8)
	for suffix in ["",".bak"]:
		if FileAccess.file_exists(save+suffix): DirAccess.remove_absolute(save+suffix)
	if not failures: print("PASS storm, interception, vent, balanced bags, late recovery, rewards, case, aquarium and rotation")
	quit(failures)
