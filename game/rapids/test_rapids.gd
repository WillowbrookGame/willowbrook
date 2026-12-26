extends SceneTree
const River := preload("res://game/rapids/river.gd")
const Fleet := preload("res://game/rapids/fleet.gd")
const Room := preload("res://game/rapids/room.gd")
const Book := preload("res://game/rapids/logbook.gd")
const Profile := preload("res://game/progression/profile.gd")
const EXPECTED := [[2173,1442729993,173,68,95,0],[1516,1903140835,120,0,0,0],[2077,-2018911030,165,70,0,0],[2172,657936821,173,0,0,0]]
var failures := 0
var packets := {}

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	call_deferred("_test")

func check(ok: bool,what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)

func replay(mode: int,count: int,cave: bool) -> Array:
	var r := River.new(mode,643497,count,cave)
	var checksum := 0
	for t in 8000:
		if r.done:break
		var cmd := (1 if t%32<9 else 2 if t%32<22 else 0)|(4 if t%13==0 else 0)|(8 if t%17==0 else 0)|(16 if t%27<6 else 0)|(32 if t%43==0 else 0)
		r.step([cmd,-1 if t>915 else cmd&60,4 if t%23==0 else 0,0].slice(0,count))
		for b in r.boats:checksum = (checksum*31+b.s+7*b.x+11*b.air+13*b.mask+17*b.hits+19*b.jet+23*b.gift+29*b.spins)%2147483647
	check(r.done,"Replay did not finish")
	return [r.tick,checksum]+r.contributions

func crews() -> void:
	var lobby := Room.new(func(id,p):packets[id]=p)
	var row := {"zone":"rapids","alias":"River"}
	for id in range(1,6):lobby.handle(id,row,"join",243)
	check(packets[5].action=="busy","Four seats")
	lobby.handle(2,row,"start",0)
	check(not lobby.game,"Only captain starts")
	lobby.leave(1)
	check(packets[2].slot==0,"New captain")
	lobby.handle(2,row,"start",0)
	lobby.leave(3)
	lobby.advance(4.)
	for id in [2,4]:lobby.handle(id,row,"drive",4)
	lobby.advance(.1)
	check(lobby.game.cave and lobby.game.boats[0].syncs>0,"Coordinated strokes")
	check(packets[2].inputs==[4,-1,4],"Stable seats")
	lobby.leave(2)
	lobby.leave(4)
	check(lobby.game==null and lobby.ids.is_empty(),"Empty rooms stop")

func reward() -> void:
	var data := Profile.new("")
	var book := Book.new()
	book.load_profile(data,root)
	var r := River.new(0,2)
	var b := r.boats[0]
	b.mask = 4095
	b.saved = 12
	book.complete(r,0)
	check(book.count()==0,"No reward before finish")
	r.done = true
	book.complete(r,0)
	check(book.count()==0,"No idle reward")
	r.contributions[0] = 3
	book.complete(r,0)
	check(book.count()==12 and book.earned==10,"Collected full book")
	var reload := Book.new()
	reload.load_profile(data,root)
	reload.complete(r,0)
	check(reload.count()==12 and reload.earned==0 and data.snapshot().stars==10,"Duplicate award")
	for i in 4:
		reload.cycle(i)
		check(reload.part(i)==1,"Unlock outfit")

func contact_and_rescues() -> void:
	var run := River.new(River.ENDLESS,44)
	var b := run.boats[0]
	run.tick = 50
	b.next = 15
	b.s = b.next*2500-305
	b.x = run.obstacle_x(b.next,51)
	b.v = 80
	run.step([0])
	check(b.s<15*2500 and b.hull==2 and b.contact==15,"Log touches the bow")
	for frame in 8:run.step([0])
	check(b.hull==2,"Single impact")
	run = River.new(River.EXPEDITION,32,2)
	run.tick = 50
	b = run.boats[0]
	b.next = 2
	b.s = 3900
	run.step([8,0])
	check(b.saved==1 and run.contributions==[1,0,0,0],"Thrower credit")
	for frame in 18:run.step([8,0])
	check(b.saved==1,"One ring per rescue")
	run = River.new(River.EXPEDITION,321,2)
	run.tick = 15
	b = run.boats[0]
	b.next = 2
	b.s = 3650
	b.v = 72
	run.step([8,0])
	for frame in 9:run.step([0,0])
	run.step([0,8])
	check(b.next==2 and b.saved==1 and b.jet==7,"A rescued float cannot award a second boost")
	check(run.contributions==[1,0,0,0],"No repeat credit for the same animal")
	run.step([4,0])
	b.launch(19)
	run.step([4,4])
	check(b.spin==18,"Crew can spin while a teammate holds paddle")
	run = River.new(River.RALLY,111,2)
	run.tick = 100
	run.boats[0].finish = 99
	for t in 30:run.step([4 if t%9==0 else 0,0])
	check(run.contributions[0]==0,"No extra credit after the finish line")

func paddle_strokes() -> void:
	for count in [1,4]:
		var raft := Fleet.new()
		root.add_child(raft)
		var crew := []
		for i in count:crew.append({"character":"female-b" if i%2 else "male-a","kit":3*(i%3)})
		raft.build(crew,0,-1)
		var hulls := []
		for i in 3:hulls.append(Fleet.parts["Raft%d"%i].generate_triangle_mesh())
		var dipped := false
		var rear_min := INF
		var front_max := -INF
		for frame in 37:
			# Release after the first frame. The blade still needs to enter
			# and leave the river before the rider returns to the ready pose.
			raft.crew_pose(frame/60.,[4,4,4,4] if not frame else [],sin(frame*.31))
			for i in count:
				var p := raft.paddlers[i]
				var handle := p.paddle.transform*(Vector3.UP*p.HANDLE)
				var tip := p.paddle.transform*(Vector3.UP*p.TIP)
				var axis := (tip-handle).normalized()
				if tip.y<-.15 and p.spray.visible:dipped = true
				if frame==36:check(tip.y>.16 and not p.spray.visible,"Lift blade after a tap")
				# Sweep the shaft centre and its outside edges against the
				# actual Blender meshes, including handles and raised trim.
				for mesh: TriangleMesh in hulls:
					for offset in [Vector3.ZERO,Vector3.DOWN*.06,Vector3.FORWARD*.06,Vector3.BACK*.06]:
						check(mesh.intersect_segment(handle+offset,tip+offset).is_empty(),"Paddle clears raft")
				for j in 2:
					var wrist := p.rig.get_bone_global_pose(p.arms[j][2])
					var palm := p.rig.to_global(wrist*Vector3(0,.018,0))
					var grip := handle if (1 if j==0 else -1)==p.side else handle+axis*p.LOWER_GRIP
					check(grip.distance_to(palm)<.035,"Both hands grip the shaft")
				if count==4:
					for v in p.paddle.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
						var z: float = (p.paddle.transform*v).z
						if i<2:rear_min = minf(rear_min,z)
						else:front_max = maxf(front_max,z)
		check(dipped,"Short tap completes a stroke")
		if count==4:check(rear_min>front_max+.04,"Out-of-phase paddles clear one another")
		raft.crew_pose(.7,[4,4,4,4],0.,false)
		raft.crew_pose(.9,[4,4,4,4],0.,false)
		check(not raft.paddlers[0].spray.visible and raft.paddlers[0].stroke_at==0.,"A spin does not start a paddle stroke")
		raft.free()

func tap(w: Node,name: String,index: int,down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = w.display.boxes[name].get_center()
	event.index = index
	event.pressed = down
	w._input(event)

func _test() -> void:
	var actual := [replay(0,4,true),replay(1,1,false),replay(2,2,true),replay(0,1,false)]
	check(actual==EXPECTED,"Browser parity: "+str(actual))
	crews()
	reward()
	contact_and_rescues()
	paddle_strokes()
	change_scene_to_file("res://game/rapids/lodge.tscn")
	await scene_changed
	var w := current_scene
	w._command("solo")
	check(w.display.mode=="run","Launch")
	w._command("pause")
	var tick: int = w.game.tick
	for i in 8:await physics_frame
	check(tick==w.game.tick,"Solo paused")
	w._command("pause")
	w._on_window_blur()
	w._on_window_blur()
	w._on_window_focus()
	for i in 8:await physics_frame
	check(w.display.paused and tick==w.game.tick,"Background solo play waits for explicit resume")
	w._command("pause")
	w.set_physics_process(false)
	var run: River = w.game
	for m in range(110,191):
		for side in [-1,0,1]:
			var center: Vector3 = w.water.stream(m,0.,side)
			for x in [-6.36,6.36]:
				var edge: Vector3 = w.water.point(m,x,side)
				check(absf(edge.x-center.x)+1.63<=8.*w.water.scale_lane(m),"Raft stays inside the branch")
	w.display.boxes = {"paddle":Rect2(0,0,80,80),"right":Rect2(90,0,80,80)}
	tap(w,"paddle",1,true)
	tap(w,"right",2,true)
	w._physics_process(.051)
	check(w._cmd==[6],"Steer while paddling")
	tap(w,"paddle",1,false)
	tap(w,"right",2,false)
	w._physics_process(.051)
	check(w._cmd==[0],"Release both controls")
	var b := run.boats[0]
	var regions := {}
	for t in 4500:
		if run.done:break
		w._step([run._cpu(b)])
		if t%22==0 and not run.done:
			w.water.present(.05,[4])
			regions[w.water.region] = true
			check(w.water.blocks.size()<=5,"Stream window")
			await process_frame
	check(w.display.mode=="results" and regions.size()==6,"Finish six districts")
	check(b.saved>=3 and w.book.earned>=5,"First Expedition Stars")
	w._command("walk")
	var i: int = w.book.next_friend()
	check(i>=0 and w.reserve.hosts[i]!=null,"Rescue moved in")
	if i>=0:
		w.player.position = w.reserve.places[i]
		w._interact()
		check(w.reserve.visits&(1<<i)!=0,"Visit friend")
	w._command("menu")
	w.display.selected = River.RALLY
	w._command("solo")
	check(w.water.fleet.size()==4,"New Rally grid")
	w._command("menu")
	check(w.water.blocks.is_empty() and not w.water.visible,"Return to lodge")
	w.display.selected = River.EXPEDITION
	w._begin([w._local(),w._local()],0,345,true,false)
	var raft: Node = w.water.fleet[0]
	w.game.tick = 1
	w._step([0,4])
	w._step([0,0])
	raft.crew_pose(1.,w._cmd,0.)
	check(raft.paddlers[0].stroke_at<0 and raft.paddlers[1].stroke_at==1.,"Short crew tap between draws reaches the correct seat")
	raft.crew_pose(1.2,[4,-1],0.)
	check(raft.paddlers[0].seat.visible and not raft.paddlers[1].seat.visible and not raft.paddlers[1].paddle.visible,"Departing paddler leaves the seat")
	w._on_window_blur()
	check(not w.display.paused,"Shared run continues on focus loss")
	w._on_window_focus()
	w._command("menu")
	w._command("exit")
	await scene_changed
	w = current_scene
	check(w.name=="FireflyWoods" and w.player.position.distance_to(Vector3(13,0,8.1))<.4,"Return to mill")
	w.player.position = Vector3(13,0,6)
	check(w._town_extra_prompt()=="Wildwater Rapids","Mill pier is reachable")
	if not failures:print("PASS Wildwater native, parity, crew, progression, six regions, raft rally and sanctuary.")
	unload_current_scene()
	# The dummy audio driver retires Woods ambience on a wall clock.
	var end := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<end:
		OS.delay_msec(10)
		await process_frame
	quit(int(failures>0))
