extends SceneTree
## Use an empty profile and an optional screenshot folder as in test_woods.gd.
const SCENE = preload("res://game/firefly/woods.tscn")
const SCHEMA = preload("res://game/network/browser/message_schema.gd")
var world: Node
var errors := 0

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	_run.call_deferred()


func check(ok: bool, title: String) -> void:
	if ok: return
	push_error(title)
	errors+=1


func frames(n: int) -> void:
	for i in n: await physics_frame


func photo(label: String) -> void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty(): return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0]+"/"+label+".png")


func key(id: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode=id
	ev.pressed=true
	root.push_input(ev,true)
	ev.pressed=false
	root.push_input(ev,true)


func place(x: float,z: float) -> void:
	world.player.position=Vector3(x,.05,z)
	world.player.velocity=Vector3.ZERO
	world.look_yaw=0.
	world.look_pitch=-.1
	await frames(6)


# Flood from the gate on the flat banks. Only cross water on the bridge.
# Sweep the real avatar shape along each edge, allowing for the 9 cm deck.
func reachable(space: PhysicsDirectSpaceState3D, query: PhysicsShapeQueryParameters3D) -> Dictionary:
	var start := Vector2i(roundi(world.get_node("Spawn").position.x),roundi(world.get_node("Spawn").position.z))
	var visited := {start:true}
	var queue: Array[Vector2i]=[start]
	while not queue.is_empty():
		var at: Vector2i=queue.pop_back()
		for direction: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var dest := at+direction
			if visited.has(dest) or absi(dest.x)>30 or absi(dest.y)>25: continue
			if absi(dest.y)<=4 and dest.x!=-3: continue
			var y := .92 if mini(absi(at.y),absi(dest.y))<=5 else .82
			query.transform=Transform3D(Basis.IDENTITY,Vector3(at.x,y,at.y))
			query.motion=Vector3(direction.x,0,direction.y)
			if space.cast_motion(query)[0]<1.: continue
			visited[dest]=true
			queue.append(dest)
	query.motion=Vector3.ZERO
	return visited


func _run() -> void:
	world=SCENE.instantiate()
	root.add_child(world)
	current_scene=world
	await frames(15)
	var camp: RefCounted=world.camp
	await place(-19,17.7)
	world.badge.say("")
	await photo("camp")
	var pad := InputEventJoypadButton.new()
	pad.button_index=JOY_BUTTON_Y
	pad.pressed=true
	root.push_input(pad,true)
	check(camp._layer.visible,"Gamepad opens Camp")
	pad.button_index=JOY_BUTTON_DPAD_RIGHT
	root.push_input(pad,true)
	check(camp._focus==1,"Gamepad selects sleeping bag")
	pad.button_index=JOY_BUTTON_B
	root.push_input(pad,true)
	check(not camp._layer.visible,"Gamepad closes Camp")
	key(KEY_F)
	await frames(5)
	check(camp._layer.visible and world.zone_modal,"Open the camping menu")
	await photo("menu")
	camp._use("color",2)
	await frames(4)
	camp.act("sit")
	await frames(20)
	check(camp.pose()=="sit","Sit")
	check(camp.mine()[3]==2,"Keep selected camp color")
	key(KEY_E)
	await frames(220)
	check(camp.mine()[5]==2,"Marshmallow toasts")
	await photo("toast")
	camp.primary()
	await frames(3)
	check(camp.mine()[6]==1,"Turn")
	key(KEY_E)
	check(camp.mine()[5]==0,"Eat")
	camp.act("stand")
	await place(-23,11.3)
	camp.act("sleep")
	await frames(25)
	check(camp.pose()=="sleep","Tuck in")
	await photo("sleep")
	await frames(585)
	for i in 520:
		if camp.state.fox[3]=="sleep": break
		await physics_frame
	await frames(121)
	check(camp.state.fox[3]=="sleep","Maple settles for a nap")
	await photo("morning")
	var fox: Node3D=world.forest.foxes[0]
	print("Maple at ",fox.position," during ",camp.state.fox[3])
	world.set_physics_process(false)
	world.camera.look_at_from_position(fox.position+Vector3(1.34,1.1,2.37),fox.position+Vector3.UP*.47)
	await photo("maple")
	world.set_physics_process(true)
	key(KEY_E)
	await frames(5)
	check(camp.pose()=="","Wake")
	await place(-19,17.3)
	camp.act("start")
	var packet := {"type":"world","zone":"woods","wheel":{"self":1,"slots":[0,0,0,0]},"players":[],"presence":[],"camp":camp.state}
	check(not SCHEMA.parse(JSON.stringify(packet).to_utf8_buffer()).is_empty(),"Valid camp state")
	var bad := packet.duplicate(true)
	bad.camp.spots[0]=999
	check(not SCHEMA.valid(bad),"Out of bounds spot rejected")
	bad=packet.duplicate(true)
	bad.camp.cue=[1,"reply",1,4]
	check(not SCHEMA.valid(bad),"Invalid reply tone rejected")
	bad=packet.duplicate(true)
	bad.camp.calls[0][0]=9
	check(not SCHEMA.valid(bad),"Invalid pitch rejected")
	bad=packet.duplicate(true)
	bad.camp.ownOrder=[2]
	check(not SCHEMA.valid(bad),"Unanswered swarm in personal order rejected")
	for i in 3:
		var s: Dictionary=camp.view.sites.spots[int(camp.state.spots[i])]
		await place(s.x,s.z)
		if i==0:
			world.look_pitch=-.27
			await frames(4)
			await photo("swarm")
		check(world._interaction_text().begins_with("Answer"),"Answer at "+s.hint)
		key(KEY_E)
		await frames(3)
		check(camp.echo.visible and world.zone_modal,"Swarm opens an echo")
		check(not (int(camp.state.mask)&(1<<i)),"No instant credit")
		if i==0:
			key(KEY_ESCAPE)
			check(not world.zone_modal,"Back out safely")
			key(KEY_E)
			await frames(55)
			await photo("call")
		await frames(202)
		var sequence: Array=camp.state.calls[i]
		for j in sequence.size():
			var tone := int(sequence[j])
			if j==1:
				key([KEY_1,KEY_2,KEY_3][(tone+1)%3])
				check(camp.echo.played.size()==1,"Wrong tone keeps earlier notes")
				if i==1: await photo("echo")
			if i==1:
				pad.button_index=[JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP,JOY_BUTTON_DPAD_RIGHT][tone]
				root.push_input(pad,true)
			elif i==2:
				var tap := InputEventScreenTouch.new()
				tap.position=camp.echo.size*.5+camp.echo.CENTERS[tone]*camp.echo._unit
				tap.pressed=true
				root.push_input(tap,true)
				tap.pressed=false
				root.push_input(tap,true)
			else: key([KEY_1,KEY_2,KEY_3][tone])
			await frames(7)
		check(camp.echo.played.size()==sequence.size(),"Echo completed")
		check(bool(int(camp.state.mask)&(1<<i)),"Last matching note submits the reply")
		if i==0: await photo("matched")
		await frames(32)
		check(not camp.echo.visible,"Completed echo closes without another input")
	check(camp.state.mask==7 and not camp.state.open,"Chorus finishes")
	check(camp.state.ownOrder==[0,1,2],"Own discovery order recorded")
	check(camp.concert.visible,"Shared sky show")
	var pictures: Array=camp.concert._shapes.duplicate()
	pictures.sort()
	check(pictures==[0,1,2],"Three distinct sky pictures")
	check(camp.concert._melodies==camp.state.calls,"Concert plays only the echoed notes")
	await frames(66)
	await photo("sky-first")
	await frames(152)
	await photo("sky-second")
	await frames(153)
	await photo("sky-third")
	await frames(199)
	await photo("sky-wings")
	await frames(62)
	await photo("sky-wings2")
	await frames(235)
	check(not world.zone_modal,"Sky show releases movement")
	camp._queue_show(false)
	await frames(32)
	key(KEY_ESCAPE)
	check(not world.zone_modal,"Skip replay")
	await frames(3)
	var last: Array=camp.state.spots.duplicate()
	await place(-19,17.3)
	camp.act("start")
	for i in camp.state.spots: check(not last.has(i),"Fresh route")
	camp.act("leave")
	var body: CharacterBody3D=world.player
	var shape: Shape3D=body.get_child(0).shape
	var space := body.get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.exclude=[body.get_rid()]
	var reached := reachable(space,query)
	var idx := 0
	for s in camp.view.sites.spots:
		var pos := Vector3(s.x,0,s.z)
		query.transform=Transform3D(Basis.IDENTITY,pos+Vector3.UP*.82)
		check(space.intersect_shape(query,1).is_empty(),"Blocked spot %d: %s"%[idx,s.hint])
		check(reached.has(Vector2i(s.x,s.z)),"No path from gate %d: %s"%[idx,s.hint])
		body.position=pos
		check(world._interaction_text().is_empty(),"Existing prompt %d: %s %s"%[idx,s.hint,world._interaction_text()])
		idx+=1
	var mat := BoxShape3D.new()
	mat.size=Vector3(1.07,.75,2.44)
	query.shape=mat
	for bed: Array in camp.view.sites.beds:
		query.transform=Transform3D(Basis.IDENTITY,camp.view.point(bed,.43))
		check(space.intersect_shape(query,1).is_empty(),"Blocked bedding "+str(bed))
	var fox_shape := SphereShape3D.new()
	fox_shape.radius=.27
	query.shape=fox_shape
	for edge: Array in camp.view.sites.links:
		var start := Vector3(camp.view.point(camp.view.sites.fox[int(edge[0])],.34))
		query.transform=Transform3D(Basis.IDENTITY,start)
		query.motion=camp.view.point(camp.view.sites.fox[int(edge[1])],.34)-start
		check(space.cast_motion(query)[0]>=1.,"Blocked Maple route "+str(edge))
	print("Checked ",idx," points, ",camp.view.sites.beds.size()," bags and ",camp.view.sites.links.size()," fox paths against the generated Woods")
	unload_current_scene()
	# Allow audio streams to retire in wall time even with --fixed-fps.
	var end := Time.get_ticks_msec()+240
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	if not errors: print("PASS camping, rest, marshmallows, chorus, packet and trail checks")
	quit(1 if errors else 0)
