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

func truck_run(block:String, period:=75) -> Route:
	var r:=Route.new()
	r.row=4
	r.period=period
	r.upcoming=r.pattern(5)
	r.upcoming.blocks[1]=block
	r.rescue=false
	return r

func check_trucks(scene:Dash) -> void:
	var shapes:=scene.street.shapes
	for mesh in [shapes.Van,shapes.Cart]:
		check(roundi(mesh.get_aabb().end.z*100)==Route.BUMPER_CM,"Collision plane follows imported bumper")
	check(roundi(shapes.Roof.get_aabb().end.z*100)+Route.ROOF_OFFSET_CM==Route.DOORS_CM,"Roof door alignment")
	for block in ["van","cart"]:
		for period in range(42,76,3):
			var r:=truck_run(block,period)
			var speed:=1.38 if block=="cart" else 1.0
			while r.row==4 and not r.crashed:
				var before:=(60.0-r.distance())*speed
				r.advance()
				if not r.crashed: continue
				check(before>2.26 and (60.0-r.distance())*speed<=2.26,"First tick intersecting the vehicle")
				check(is_equal_approx((60.0-r.stop_distance)*speed,2.26),"Render at contact, even at top speed")
			check(r.crashed and r.row==4 and r.hits==1,"Crash before the vehicle centre")
	var save:=truck_run("van")
	save.rescue=true
	save.move("b")
	for i in 59: save.advance()
	check(save.hits==1 and not save.board and save.rescue,"Board nose takes the hit first")
	for i in 16: save.advance()
	check(save.hits==1 and save.row==5,"Never hit the same van twice")
	var dodge:=truck_run("van")
	dodge.sub=57
	dodge.move("l")
	for i in 18: dodge.advance()
	check(dodge.row==5 and not dodge.hits,"Finished dodge")
	var late:=truck_run("van")
	late.sub=60
	late.move("l")
	late.advance()
	check(late.crashed,"A swipe cannot teleport through the bumper")
	var side:=truck_run("van")
	side.lane=0
	side.sub=62
	side.move("r")
	for i in 4: side.advance()
	check(side.crashed and side.stop_lane<.5,"Entering from the side")
	for on_ramp in [false,true]:
		var r:=truck_run("roof")
		if on_ramp: r.roof=1
		for i in 75: r.advance()
		check(r.crashed!=on_ramp,"Only an elevated runner can ride the roof")
	# Inspect the final rendered frame as well as the logical crossing.
	# The last visible pose must not keep sliding into the van on game over.
	var original:=scene.run
	for n in [5,47]:
		var impact:=Route.new(1)
		impact.row=n-1
		impact.upcoming=impact.pattern(n)
		var kind:="van" if n==5 else "cart"
		impact.lane=impact.upcoming.blocks.find(kind)
		check(impact.lane>=0,"Known collision course")
		if impact.lane<0: continue
		impact.rescue=false
		scene.run=impact
		scene.street.reset()
		for tick in 75: impact.advance()
		scene.state="over"
		for frame in 3: scene._render(.025)
		var matched:=false
		for truck in scene.street.rows[n].trucks:
			if truck.kind!=kind: continue
			var body:MeshInstance3D=truck.body
			var z:=body.global_position.z+body.mesh.get_aabb().end.z
			matched=body.visible and absf(z+Route.RUNNER_CM*.01)<.001
		check(matched,"Visible bumper stays at the player's leading edge")
	scene.run=original
	scene.state="ready"
	scene.street.reset()
	# Rows beyond the shore must be dry even while the runner is over water.
	for lap in [0,1]:
		scene.street._terrain((127+256*lap)*12.0)
		var boundary:float=scene.street.verge.get_shader_parameter("boundary")
		var shore:float=scene.street.verge.get_shader_parameter("shore")
		check(boundary*shore>2.3 and (boundary+12.0)*shore<0,"Beach and Airfield coexist across the shoreline")

class Recorder:
	extends Node
	var packets:=[]
	func send_dash(packet:Dictionary) -> bool:
		packets.append(packet.duplicate(true))
		return true

func check_edges(scene:Dash) -> void:
	var original:=scene.session
	var recorder:=Recorder.new()
	scene.session=recorder
	scene.web=true
	scene.ticket=1
	scene.muted=true
	scene._start(1)
	scene.state="playing"
	for i in 12: scene.run.advance()
	scene.press("r")
	scene._pause()
	check(recorder.packets[0]["keys"].size()==0 and scene.keys==[[12,"r"]],"Pause preserves unsimulated inputs")
	scene.press("go")
	scene.run.advance()
	scene._flush()
	check(recorder.packets[1].from==12 and recorder.packets[1]["keys"]==[[12,"r"]] and scene.keys.is_empty(),"Resume sends the edge once")
	scene.web=false
	scene.session=original
	recorder.free()
	scene.state="ready"
	scene.wait_left=0
	for i in range(1,8):
		var r:=Route.new(1)
		r.row=13
		r.upcoming=r.pattern(14)
		r.upcoming.lane=2
		r.parcel=true
		r.sub=r.period-i
		r.move("r")
		for j in i: r.advance()
		check(r.drops==int(i>=4),"Gate uses the occupied lane")
	for period in range(42,76,3):
		for timing in range(1,period+1):
			var r:=truck_run("van",period)
			for t in period-timing: r.advance()
			r.power=1
			r.boost=360
			r.move("u")
			while r.row==4 and not r.crashed: r.advance()
			check(not r.crashed or is_equal_approx(r.stop_distance,57.74),"Spring jump never ends inside the cab")
		var flight:=truck_run("van",period)
		flight.power=2
		flight.boost=period-2
		for i in period: flight.advance()
		check(flight.row==5 and not flight.crashed,"Landing safely as flight expires")

# Mirror the seed and input schedule in test_mail_dash.mjs. Exercises
# every alternate path, including long slides, air pickups and gold forks.
func check_challenges() -> void:
	var r:=Route.new(2)
	var seen:={}
	while r.row<850 and not r.crashed:
		var q:=r.upcoming
		seen[q.feature]=true
		var dest:int=q.alt if q.alt>=0 else q.lane
		if r.sub>=2 and not r.shift and r.lane!=dest: r.move("l" if r.lane>dest else "r")
		if r.period-r.sub==20 and not r.balloon:
			if q.blocks[r.lane]=="hop": r.move("u")
			if q.blocks[r.lane]=="duck": r.move("d")
		r.advance()
	for feature in ["garage","traffic","harvest","woods","pier","runway","ice","lift","sky","orbit","seal"]:
		check(seen.has(feature),"Missing challenge "+feature)
	check(r.hits==0 and r.drops==53 and r.gold_deliveries==13,"Every branch can be reached")
	check(r.bonus==858210 and r.letters==2354,"Host replay fixture")
	var close:=truck_run("van")
	close.sub=55
	close.move("r")
	for j in 10: close.advance()
	check(close.near_misses==1 and not close.crashed,"One close call for an evasive swipe")

func check_bales(scene:Dash) -> void:
	var shapes:=scene.street.shapes
	var bale:AABB=shapes.Bale.get_aabb()
	check(bale.end.y<.9 and bale.size.x<2.3,"Bale fits a single lane and a normal jump")
	check(shapes.Hay.get_aabb().end.y>1.64,"The stacked hay stays off the course")
	var original:=scene.run
	scene.state="inspect"
	for board in [false,true]:
		for lead in [4,20,37]:
			var r:=Route.new(2)
			r.row=33
			r.period=69
			r.sub=r.period-lead
			r.upcoming=r.pattern(34)
			if board: r.move("b")
			scene.run=r
			scene.street.reset()
			r.move("u")
			while r.row<34 or r.sub<7:
				r.advance()
				scene._render(.016)
				if absf(r.distance()-408.0)<=1.1:
					check(scene.player.position.y>bale.end.y+.12,"Bale clears both shoes and board")
				if r.crashed: break
			var row:Dictionary=scene.street.rows[34]
			check(row.blocks.any(func(ob): return ob.mesh==shapes.Bale) and not row.blocks.any(func(ob): return ob.mesh==shapes.Hay),"Harvest uses the low marked bale")
			check(not r.hits,"Cleared hay")
	scene.run=original
	scene.street.reset()
	scene.state="ready"

func _test() -> void:
	check_challenges()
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
	check_trucks(scene)
	check_bales(scene)
	check_edges(scene)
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
	if failures==0: print("PASS Dash 5 x 10.2 km, 13 golden deliveries, bonus routes, bale clearance, rescue, air turn, pause, 8 districts, board stance, flight heading, truck contacts, shoreline and repeated entry")
	quit(1 if failures else 0)
