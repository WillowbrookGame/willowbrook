extends SceneTree
const Route:=preload("res://game/mail_dash/route.gd")
const Dash:=preload("res://game/mail_dash/dash.gd")
const Schema:=preload("res://game/network/browser/message_schema.gd")
var failures:=0

func _initialize() -> void:
	_test.call_deferred()

func check(ok: bool,reason: String) -> void:
	if not ok:
		failures+=1
		push_error(reason)

func check_pose(scene:Dash) -> void:
	check(scene.rider.visible and not scene.avatar.visible,"Only the skate rig should ride")
	var rig:=scene.rider.skeleton
	for side in ["left","right"]:
		var index:=rig.find_bone("ankle-"+side)
		var point:=rig.to_global(rig.get_bone_global_pose(index).origin)
		var deck:=scene.rider.to_local(point)
		var forward:float=-deck.z if side=="left" else deck.z
		check(forward>.15 and forward<.27,"One foot per end of the board")
		check(absf(deck.x)<.14 and absf(deck.y-.285)<.035,"Shoes planted on the deck")

func check_flight(scene:Dash) -> void:
	var street:=scene.street
	for i in 36:
		var t:=TAU*i/36.0
		street._fly(t-.001)
		var before:=street.airship.position
		street._fly(t+.001)
		var direction:=(street.airship.position-before).normalized()
		street._fly(t)
		var nose:=street.airship.basis.z.normalized()
		check(nose.dot(direction)>.999,"Propeller must lead at every point in the flight")

func _test() -> void:
	for seed_value in [1,12980,928375,999999]:
		var r:=Route.new(seed_value)
		var visited:={}
		while r.row<850 and not r.crashed:
			visited[r.district()]=true
			if r.sub in [3,12] and r.lane!=r.upcoming.lane:
				r.move("r" if r.lane<r.upcoming.lane else "l")
			if r.period-r.sub==20:
				match r.upcoming.blocks[r.lane]:
					"hop":r.move("u")
					"duck":r.move("d")
			r.advance()
		check(r.hits==0 and r.drops==53 and r.row==850,"10 km route failed")
		check(visited.size()==8 and r.period==42,"All districts and peak speed")
	var idle:=Route.new()
	for i in 300: idle.advance()
	check(idle.crashed and idle.drops==0,"An idle runner must crash before collecting a parcel")
	var boarded:=Route.new()
	boarded.move("b")
	for i in 151: boarded.advance()
	check(boarded.hits==1 and boarded.rescue and not boarded.board,"Spend the board before rescue")
	boarded.move("u")
	boarded.move("r")
	boarded.move("d")
	check(boarded.lane==2 and boarded.slide>0 and boarded.jump==0,"Mid-air turn and fast landing")
	check(not Schema.valid({"type":"mailDash","ok":true,"stars":12,"daily":15}),"Incomplete receipt")
	var scene:=Dash.new()
	root.add_child(scene)
	await process_frame
	check_pose(scene)
	check_flight(scene)
	scene.press("go")
	scene.wait_left=0
	await physics_frame
	await physics_frame
	check(scene.state=="playing","Start")
	check(scene.avatar.visible and not scene.rider.visible,"Back on foot after countdown")
	scene.muted=true
	scene.press("b")
	for i in 8: scene._render(.04)
	check_pose(scene)
	scene._pause()
	var now:=scene.run.tick
	await physics_frame
	check(scene.run.tick==now and scene.state=="paused","Pause stops route time")
	for i in 8:
		scene.run.row=i*32
		scene.run.upcoming=scene.run.pattern(scene.run.row+1)
		scene._render(.016)
		check(scene.street.rows.size()<=10 and scene.street.theme==i,"Route pool and theme")
	scene.press("menu")
	for i in 4:
		scene.press("go")
		scene._pause()
		scene.press("menu")
		await process_frame
		check(scene.street.rows.size()<=10,"Repeated start")
	scene.queue_free()
	await process_frame
	if failures==0: print("PASS Dash 4 x 10.2 km, rescue, air turn, pause, 8 districts, board stance, flight heading and repeated entry")
	quit(1 if failures else 0)
