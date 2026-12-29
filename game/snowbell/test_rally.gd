extends SceneTree
## --headless --fixed-fps 60 -s res://game/snowbell/test_rally.gd
const Race := preload("res://game/snowbell/race.gd")
const Schema := preload("res://game/network/browser/message_schema.gd")
const Lobby := preload("res://game/snowbell/lobby.gd")
var failures := 0

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if ok: return
	push_error(message)
	failures += 1

func _test_grid() -> void:
	var track := Race.Course.new()
	var players := []
	for i in 5:
		var circuit := Race.Course.new(i%Race.Course.ROUTES.size())
		_check(circuit.outline[0]==circuit.outline[-1] and circuit.length_m>600,"Closed track map")
		players.append({"alias":"Guest %d"%i,"character":"female-ivy"})
		var sim := Race.new(circuit,487+i,players)
		_check(sim.grid.size()==5 and sim.grid.filter(func(d):return d.bot).size()==4-i,"Grid count")
		_check(sim.events.has(0) and sim.events.has(1) and sim.events.has(2),"All lap events")
		var replica := Race.new(circuit,487+i,players)
		var commands := [10,10,10,10,10]
		for step in 11000:
			commands[0] = 10+roundi(8*sin(step*.035)) + (Race.GAS if step>=148 else 0) + (Race.USE if step%29==0 else 0)
			if step==540: commands[4] = -1
			sim.step(commands)
			replica.step(commands)
			if sim.done: break
		_check(sim.done and sim.grid[4].bot,"A departing racer hands off to the CPU")
		_check(sim.order[0].finish>0,"Finish line reachable")
		print(circuit.NAMES[circuit.id],"  ",circuit.length_m," m per lap, winner in ",sim.order[0].finish," s")
		_check(sim.gates==replica.gates,"Matching input streams agree on present winners")
		for j in 5:
			_check(sim.order[j].meters==replica.order[j].meters and sim.order[j].slot==replica.order[j].slot,"Matching input stream gives matching results")
	var neutral := Race.new(track,714,[{}])
	while not neutral.done: neutral.step([10])
	print("Idle driver ",neutral.grid[0].rank,". Finish times ",neutral.order.map(func(row):return row.finish))
	var sim := Race.new(track,4,[{}])
	var driver := sim.grid[0]
	sim.tick = 0
	driver.speed = 20
	for i in 40: sim.step([20|Race.DRIFT])
	sim.step([10])
	_check(driver.boost>0,"Drift release boosts")
	for i in range(1,Race.ITEMS.size()):
		driver.item = i
		driver.gift_tick = sim.tick
		sim.step([10|Race.USE])
		_check(not driver.item,"Gift is spent")
		sim.step([10])
	_check(driver.jump>0 and driver.shield>0,"Kite and snow globe")
	driver.next_gate = sim.gates.find(sim.delivery)
	driver.meters = sim.delivery.m-1.8
	driver.lane = sim.delivery.x
	sim.step([10])
	_check(sim.delivery.claimed_by==0 and driver.jump>2.6 and driver.boost>3,"Catching the special delivery launches a glider")

func _test_gifts() -> void:
	var track := Race.Course.new()
	var sim := Race.new(track,7,[{}])
	var d := sim.grid[0]
	while d.next_gate==0 and not sim.done: sim.step([10])
	_check(d.item>0 and d.boost>0 and sim.gates[0].claimed_by==0,"Driving through a present awards a speed burst and a power")
	var power := d.item
	var speed := d.speed
	var wait := d.gift_ticks()
	for i in wait-1:
		sim.step([10])
		if i==19: _check(d.speed>speed+3,"Pickup visibly accelerates the kart")
	_check(d.item==power,"Keep the full window for manual use")
	sim.step([10])
	_check(d.item==0 and d.showing_power,"Auto-use a gift without pressing a button")

	# Slot zero and one cross the same gift within a physics tick. Slot one
	# is a fraction ahead. A later, perfectly aligned kart gets nothing.
	sim = Race.new(track,12,[{},{},{},{},{}])
	sim.tick = 0
	var gate := sim.gates[0]
	for i in 3:
		var kart := sim.grid[i]
		kart.meters = gate.m-[1.97,1.71,4.0][i]
		kart.speed = 25
		kart.lane = [-1.0,1.0,0.0][i]
	for i in 10: sim.step([10,10,10,10,10])
	_check(gate.claimed_by==1 and sim.grid[1].item>0 and not sim.grid[0].item and not sim.grid[2].item,"First contact wins one shared gift")
	sim.step([10,10|Race.USE,10,10,10])
	_check(sim.grid[1].item==0 and sim.grid[1].showing_power,"Manual use fires the collected power early")
	sim = Race.new(track,25,[{},{}])
	sim.tick = 0
	sim.grid[0].meters = sim.gates[0].m-1.8
	sim.grid[0].speed = 24
	sim.grid[0].lane = -4.3
	sim.step([10,10])
	_check(sim.gates[0].claimed_by==-1 and sim.grid[0].next_gate==1,"A missed gift stays available")
	sim.grid[1].meters = sim.gates[0].m-1.8
	sim.grid[1].speed = 24
	sim.grid[1].lane = 0
	sim.step([10,10])
	_check(sim.gates[0].claimed_by==1,"The following racer can take the missed gift")

func _test_tricks() -> void:
	var track := Race.Course.new()
	for trick: int in [Race.DUCKS,Race.GUM]:
		for protected: bool in [false,true]:
			var sim := Race.new(track,42,[{},{}])
			var sender := sim.grid[0]
			var target := sim.grid[1]
			sim.tick = 0
			sender.meters = 9 if trick==Race.DUCKS else 14
			target.meters = 14 if trick==Race.DUCKS else 9
			sender.lane = 0
			target.lane = 0
			sender.speed = 25
			target.speed = 25
			sender.item = trick
			sender.gift_tick = sim.tick
			if protected:
				target.item = Race.GLOBE
				sim._open(target)
			sim._rank()
			sim.step([10|Race.USE,10])
			if trick==Race.GUM: _check(sim.gum.size()==1,"Drop a visible patch behind the kart")
			for i in 22: sim.step([10,10])
			_check(not sender.item and not sender.wobble and sim.gum.is_empty(),"One use and no self-hit")
			if protected:
				_check(target.wobble==0 and target.speed>=24 and sender.note.ends_with("blocked!"),"Shield blocks "+Race.ITEMS[trick])
			else:
				_check(target.wobble>0 and target.prank==trick and target.speed<21,"Rival loses speed to "+Race.ITEMS[trick])
				for i in 85: sim.step([10,10])
				_check(target.wobble==0,"Trick wears off quickly")

func _test_pack_tricks() -> void:
	var sim := Race.new(Race.Course.new(),401,[{},{},{},{},{}])
	var sender := sim.grid[0]
	for i in 5:
		var row := sim.grid[i]
		row.meters = [0,11,-14,8,58][i]
		row.speed = 25
	sim.tick = 1
	sim._rank()
	sim.grid[3].shield = 4
	sender.item = Race.DISCO
	sim.step([10|Race.USE,10,10,10,10])
	_check(sim.grid[1].wobble>0 and sim.grid[2].wobble>0,"Disco reaches both sides of the pack")
	_check(not sender.wobble and not sim.grid[3].wobble and not sim.grid[4].wobble,"Disco respects range and shields")
	var leader := sim.grid[4]
	sender.item = Race.MINI
	sim._open(sender)
	for i in 18: sim.step([10,10,10,10,10])
	_check(leader.tiny>0 and leader.speed<22 and not leader.wobble,"Mini slows the leader without locking steering")
	leader.item = Race.GLOBE
	sim._open(leader)
	sender.item = Race.MINI
	sim._open(sender)
	_check(leader.tiny==0,"Shield clears and blocks Mini")
	leader.boost = 2.1
	sim.grid[1].boost = 1.6
	sender.item = Race.MAGNET
	sim._open(sender)
	_check(sim.grid[1].boost==0 and sender.boost>2.5 and leader.boost>2,"Magnet transfers an unprotected boost")
	sender.boost = 0
	sender.item = Race.MAGNET
	sim._open(sender)
	_check(sender.boost>0 and sender.boost<1.3 and leader.boost>2,"Magnet has a fallback if no jets are available")
	var seen := {}
	for i in 90:
		var previous := sender.last_item
		sender.item = Race.EMPTY
		sim._collect(sender,sim.gates[0])
		_check(sender.item!=previous,"No repeated power for the same racer")
		seen[sender.item] = true
	_check(seen.size()==Race.ITEMS.size()-1,"All powers can appear in the pack")

func _test_lobby() -> void:
	var history := []
	var room := Lobby.new(func(id,packet): history.append([id,packet]))
	for id in range(1,7):
		room.handle(id,{"zone":"snowbell","alias":"Test","appearance":{"character":"male-theo"}},"join",2 if id==1 else 3)
	_check(history.back()[1].action=="busy","No sixth seat")
	room.leave(1)
	room.handle(2,{"zone":"snowbell"},"start",10)
	var ready: Dictionary = history.back()[1]
	_check(ready.action=="start" and ready.people.size()==4 and ready.people[0].character=="male-theo","Waiting host migration")
	ready.type = "rally"
	_check(Schema.valid(ready) and ready.track==2,"Track survives lobby host migration")
	ready.track = 4
	_check(not Schema.valid(ready),"Reject invalid track IDs")
	room.leave(3)
	room.handle(4,{"zone":"snowbell"},"drive",10|Race.USE)
	room.advance(.06)
	var packet: Dictionary = history.back()[1]
	_check(packet.inputs==[10,-1,74,10],"Disconnect keeps the remaining slots stable")
	packet.type = "rally"
	_check(Schema.valid(packet),"Browser accepts frame")
	packet.inputs[2] = 521
	_check(not Schema.valid(packet),"Reject invalid control")
	packet.inputs[2] = 10
	packet.frame = 14259
	_check(Schema.valid(packet),"A long Cup still receives the final race")
	packet.frame = 14401
	_check(not Schema.valid(packet),"Reject frames beyond the Cup limit")
	for i in 5: room.leave(i+1)
	_check(room.seats.is_empty() and not room.racing,"Clear empty room")

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func _button(code: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.device = 14
	event.button_index = code
	event.pressed = true
	root.push_input(event,true)
	event.pressed = false
	root.push_input(event,true)

func _test_cup() -> void:
	var club := preload("res://game/snowbell/club.gd").new()
	club.active = true
	club.begin()
	var sim := Race.new(Race.Course.new(),331,[{},{}])
	var me := sim.grid[0]
	sim.tick = 0
	me.air = 1.24
	me.jump = 1.24
	sim.step([10|Race.DRIFT,10])
	_check(me.stunt and me.stunts==0,"Trick requires an airborne press")
	for n in 77: sim.step([10|Race.DRIFT,10])
	_check(me.stunts==1 and me.boost>0 and not me.stunt,"One boost on landing")
	me.finish = 43
	sim.first_finish = sim.tick
	sim.settle()
	_check(not sim.done,"Another family driver is still racing")
	for j in 5: sim.step([10|Race.USE,10])
	_check(me.cheers==1,"One cheer per press across repeated frames")
	sim.grid[1].finish = 45
	for n in range(2,5): sim.grid[n].meters = sim.course.length_m*3-10
	sim.settle()
	_check(sim.done and sim.order.back().finish>0,"The CPU tail resolves immediately")
	for n in 4:
		var track := Race.Course.new(n)
		var start: int = track.SPLIT[n]
		_check(track.fork_frame(start,true)==track.frame(start) and track.fork_frame(start+96,true)==track.frame(start+96),"Split joins without a seam")
		_check(track.fork_frame(start+48,true).origin.distance_to(track.frame(start+48).origin)>6,"Real lane separation")
		sim = Race.new(track,9,[{}])
		sim.tick = 120
		me = sim.grid[0]
		me.meters = start-.15
		me.lane = 3.8
		me.speed = 28
		sim.step([10])
		_check(me.express and me.shortcuts==1,"Right-hand shortcut")
		me.lane = 1
		sim.step([0])
		_check(me.lane>=.97,"No crossing the divider")
		# The two inner rails are close in lane coordinates but on separate roads.
		me.meters = start+48.1
		me.lane = .98
		sim.gum = [{"m":start+48.0,"x":-.98,"owner":1,"expires":sim.tick+60}]
		sim._check_gum()
		_check(me.wobble==0 and sim.gum.size()==1,"Gum cannot jump across the gap between roads")
		var inside := sim.grid[1]
		inside.meters = me.meters
		inside.lane = 1.23
		inside.express = true
		inside.speed = me.speed
		sim.step([10])
		_check(me.lane>=Race.INNER_RAIL and inside.lane-me.lane>=1.659,"A collision cannot push a kart through the inner rail")
		me.drift_count = 3
		me.shortcuts = 3
		me.stunts = 1
		me.best_lap = 22
		for j in 5:
			sim.grid[j].finish = 65+j
			sim.grid[j].rank = j+1
		club.score(sim,0)
	_check(club.total==[40,28,20,12,4] and club.medals==[1,0,0],"Four rounds award one Cup")
	_check(club.records==[22.0,22.0,22.0,22.0] and club.badges==15,"Best laps and cosmetic milestones")
	for i in 4:
		club.cycle(i)
		club.cycle(i)
	_check(club.kit==80,"All part selections fit into the lobby code")
	# Three wins still secure a medal if the last race times out. Only
	# the podium reward applies in that round, never a lap or stunt reward.
	var late := preload("res://game/snowbell/club.gd").new()
	late.active = true
	late.begin()
	late.round_id = 3
	late.total = [30,21,15,9,3]
	me.finish = 0
	me.meters = 10
	sim._rank()
	late.score(sim,0)
	_check(late.standings[0]==1 and late.standings[1]==0 and late.total[0]==30,"A timeout awards zero points")
	_check(late.cups==1 and late.medals==[0,1,0] and late.badges==1 and late.records[3]==0,"Cup honors follow the podium even after a timeout")
	var packets := []
	var room := Lobby.new(func(_id,p):packets.append(p))
	room.handle(7,{"zone":"snowbell","alias":"Guest"},"join",1024+32*80+16+4+3)
	room.handle(7,{},"leave",10)
	_check(packets[0].cup and packets[0].level==2 and packets[0].track==3 and packets[0].people[0].kit==80,"Native Cup selection")
	var start: Dictionary = packets[0].duplicate(true)
	start.type = "rally"
	_check(Schema.valid(start),"A full kit is accepted by the browser")
	start.people[0].kit = 81
	_check(not Schema.valid(start),"Reject invalid kit codes")
	start.people[0].kit = 0
	start.level = 3
	_check(not Schema.valid(start),"Reject unsupported difficulty")

func _run() -> void:
	_test_cup()
	_test_grid()
	_test_gifts()
	_test_tricks()
	_test_pack_tricks()
	_test_lobby()
	change_scene_to_file("res://game/airfield/airfield.tscn")
	await scene_changed
	var field := current_scene
	field.player.position = field.get_node("Field/Plane").position + Vector3.BACK*3
	_key(KEY_E)
	_key(KEY_LEFT)
	_key(KEY_ENTER)
	_check(field.flight.trip==4 and field.display.passed==0,"No license needed for island flight")
	for i in 1500:
		await physics_frame
		if current_scene!=field: break
	if not current_scene: await scene_changed
	var w := current_scene
	if w.current_zone_id()!="snowbell":
		push_error("Failed to reach Snowbell")
		quit(1)
		return
	for i in 360: await physics_frame
	_check(w.display.mode=="walk" and w.player.is_on_floor(),"Landing returns control")
	w.player.held.up = true
	for i in 310:
		await physics_frame
		if w.display.mode=="menu": break
	if w.display.mode!="menu":
		push_error("Unable to reach grid on foot "+str(w.player.position))
		quit(1)
		return
	_check(w.fx.voices.any(func(v):return v.stream==w.fx.CRUNCH),"Walking to the gate plays snow steps")
	for clip in [w.fx.WIND,w.fx.KART,w.fx.DRIFT]:
		_check(clip.loop,"Continuous wind, engine and skid loops")
	_key(KEY_M)
	_check(w.music.muted and not w.fx.quiet and w.fx.bed.playing,"Wind continues with music off")
	_key(KEY_M)
	_key(KEY_F)
	_check(w.fx.quiet and not w.music.muted and not w.fx.bed.playing,"Mute effects separately")
	_key(KEY_F)
	_key(KEY_LEFT)
	_check(w.course.id==Race.Course.CITY and not w.art.terminal.visible,"Previous track wraps to the city")
	_key(KEY_RIGHT)
	_check(w.course.id==Race.Course.SNOW and w.art.terminal.visible,"Return to Snowbell")
	w.display.boxes.next = Rect2(0,0,50,50)
	w._pointer(Vector2(20,20),0,true)
	w._pointer(Vector2(20,20),0,false)
	_check(w.course.id==Race.Course.COAST,"Tap to choose the coast")
	_key(KEY_ENTER)
	_check(w.display.mode=="race" and w.karts.size()==5 and w.race.course.id==Race.Course.COAST,"Choose solo with keyboard")
	_check(w.karts[0].pilot.get_meta("avatar_id")==w.arena_avatar.get_meta("avatar_id"),"Driver matches walking avatar")
	_key(KEY_ESCAPE)
	_check(w.display.quit_prompt,"Confirm exit")
	_check(w.music.muted and w.fx.quiet and not w.fx.engine.playing,"Pause silences the kart and music")
	_key(KEY_ENTER)
	_check(not w.display.quit_prompt,"Resume")
	await physics_frame
	_check(w.fx.engine.playing and w.fx.bed.stream==w.fx.SURF and not w.music.muted,"Restart engine and surf on resume")
	var count_boxes := func():
		return w.art.pickups.filter(func(node):return node.visible and node.mesh==w.art.tokens[Race.PRESENT]).size()
	_check(count_boxes.call()==1,"One floating present on the opening straight")
	for i in 450:
		await physics_frame
		if w.race.grid[0].item: break
	_check(w.race.grid[0].item>0,"Player receives a present in the actual scene")
	var follower := Race.Driver.new()
	follower.meters = 10
	w.art.show_gates(w.race,follower)
	_check(count_boxes.call()==0,"The trailing camera sees the claimed present disappear")
	_key(KEY_E)
	for i in 2: await physics_frame
	_check(w.race.grid[0].item==0 and w.race.grid[0].showing_power,"E uses the power immediately")
	for i in 11000:
		await physics_frame
		if w.display.mode=="results": break
	_check(w.display.mode=="results","Show results after racing")
	_check(not w.fx.engine.playing and not w.fx.tires.playing,"The kart is silent at the podium")
	var old_seed: int = w._last_seed
	w._gamepad.attach(14)
	_button(JOY_BUTTON_DPAD_RIGHT)
	_check(w.course.id==Race.Course.CANYON,"Change track from results with the D-pad")
	_key(KEY_ENTER)
	_check(w.display.mode=="race" and w._last_seed!=old_seed and w.race.course.id==Race.Course.CANYON,"Rematch on the new track")
	# Simulate two concurrent fingers and release on focus loss. Headless
	# tests don't draw Control nodes, so supply a pair of button bounds.
	w.display.boxes = {"left":Rect2(0,0,70,70),"drift":Rect2(200,0,70,70)}
	for i in 2:
		var tap := InputEventScreenTouch.new()
		tap.index = i
		tap.position = Vector2(30+200*i,30)
		tap.pressed = true
		root.push_input(tap,true)
	_check(w._drive_input()==Race.DRIFT,"Steer and drift together")
	w.display.boxes.item = Rect2(300,0,70,70)
	w._pointer(Vector2(325,25),2,true)
	_check(w._drive_input()==(Race.DRIFT|Race.USE),"Tap a trick while steering and drifting")
	w._on_window_blur()
	_check(w.fx.quiet and w.music.muted and not w.fx.engine.playing,"Leaving the window silences Snowbell")
	w._on_window_focus()
	_check(w._drive_input()==10,"Release touches after blur")
	w.display.boxes.exit = Rect2(0,90,70,70)
	w._pointer(Vector2(30,30),0,true)
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = Vector2(30,110)
	root.push_input(drag,true)
	w._pointer(drag.position,0,false)
	_check(not w.display.quit_prompt,"Sliding off a steering arrow cannot activate Exit")
	w._gamepad.attach(14)
	_button(JOY_BUTTON_X)
	_check(bool(w._drive_input()&Race.USE),"X uses a gift")
	_button(JOY_BUTTON_B)
	_button(JOY_BUTTON_DPAD_RIGHT)
	_button(JOY_BUTTON_A)
	_check(w.display.mode=="walk" and w.player.is_physics_processing() and w.art.terminal.visible and w.plane.visible,"Leave restores the airport and walking")
	_test_practice_preview(w)
	_test_series_scene(w)
	w.player.held.up = true
	for i in 270:
		await physics_frame
		if w._interaction_text()=="Fly home": break
	w.player.held.clear()
	_check(w._interaction_text()=="Fly home","Return walk leads to the plane")
	_key(KEY_E)
	for i in 280: await physics_frame
	_check(current_scene.current_zone_id()=="airfield","Return flight")
	for i in 435: await physics_frame
	_check(current_scene.flight.phase==0 and current_scene.display.passed==0,"Return did not advance flight school")
	unload_current_scene()
	# The dummy audio driver runs on wall time even under --fixed-fps.
	OS.delay_msec(260)
	for i in 6: await process_frame
	print("SNOWBELL_PASSED" if failures==0 else "SNOWBELL_FAILED")
	quit(0 if failures==0 else 1)

func _test_practice_preview(w: Node) -> void:
	var track: int = w._selected
	var kit: int = w.club.kit
	w.reuse_practice_preview = true
	w._selected = Race.Course.SNOW
	w._garage()
	var preview: Node = w.karts[0]
	w._command("practice")
	_check(w.karts.size()==1 and w.karts[0]==preview,"Snow practice keeps the showroom kart")
	w._garage()
	preview = w.karts[0]
	w.club.kit = (kit+1)%81
	w._command("practice")
	_check(w.karts[0]!=preview and w.race.grid[0].kit==w.club.kit,"A changed kit replaces the preview")
	w.club.kit = kit
	w._garage()
	preview = w.karts[0]
	w._command("next")
	w._command("practice")
	_check(w.karts[0]!=preview,"Other courses build their own kart effects")
	w._back()
	w._selected = track
	w.reuse_practice_preview = false

func _test_series_scene(w: Node) -> void:
	w._garage()
	w._command("garage")
	w._command("wing")
	_check(w.club.part(2)==1 and w.karts[0].wing.visible,"Wing preview in the workshop")
	w._command("back")
	w._command("practice")
	_check(w.practice and w.race.grid.size()==1,"Practice lane has no rivals")
	w.club.auto_gas = true
	w.display.fingers[0] = "gas"
	w.race.tick = -1
	_check(bool(w._drive_input()&Race.GAS),"Manual gas during countdown")
	w.race.tick = 0
	_check(bool(w._drive_input()&Race.GAS),"Holding launch gas through GO keeps accelerating")
	w.display.fingers[0] = "coast"
	_check(not w._drive_input()&Race.GAS,"A new touch can coast after GO")
	w.club.auto_gas = false
	w.display.fingers.clear()
	w.race.grid[0].jump = 1.0
	w.race.grid[0].air = 1.24
	w.display.boxes.drift = Rect2(0,0,60,60)
	w._pointer(Vector2(12,12),0,true)
	w._pointer(Vector2(12,12),0,false)
	w._play(Race.DT)
	_check(w.race.grid[0].stunt,"A quick spin tap between physics frames counts")
	w.race.tick = 1500
	w.race.grid[0].lap = 1
	w.race.grid[0].last_split = 25
	w._resolve()
	_check(w.display.mode=="results" and w.club.round_id==0,"Practice cannot score Cup points")
	w._garage()
	w.club.level = 0
	w._mode("lobby")
	w._live = true
	var packet := {"action":"lobby","track":2,"level":2,"cup":true,"slot":0,"seed":751,"people":[w._local(),{"alias":"Friend"}]}
	w.rally_packet(packet)
	_check(w.club.level==0,"Lobby difficulty leaves the local preference alone")
	packet.action = "start"
	w.rally_packet(packet)
	var seen := []
	for j in 4:
		seen.append(w.course.id)
		var sim: Race = w.race
		_check(sim.level==2 and w.club.level==0,"The host selects the CPU level for this Cup only")
		if j==0:
			sim.grid[1].item = Race.GLOBE
			sim._open(sim.grid[1])
			_check(not w.fx.voices.any(func(v):return v.stream==w.fx.SHIELD and v.playing),"Another driver's shield stays quiet here")
			sim.grid[0].item = Race.GLOBE
			sim._open(sim.grid[0])
			_check(w.fx.voices.any(func(v):return v.stream==w.fx.SHIELD and v.playing),"The local shield plays its own cue")
		sim.tick = 4810
		sim.first_finish = sim.tick
		sim.grid[0].finish = 80
		if j==0:
			w._present(.017)
			_check(w.display.watching=="Friend","Finishers follow a human driver")
		for n in range(1,5): sim.grid[n].finish = 80+n
		sim._rank()
		sim.done = true
		w._resolve()
		if j<3:
			_check(w.display.mode=="interval" and w._live,"Lobby persists between Cup races")
			# Resume on the exact frame, with a disconnect in the next heat.
			w._interval = 1
			w._pending = [[10,10],[10,-1],[10,-1],[10,-1],[10,-1],[10,-1]]
			w._advance_frames()
			_check(w.race.tick==-179 and w.race.grid[1].bot,"Pending controls survive a Cup transition")
			w._pending.clear()
	_check(w._podium and not w._live and w.club.round_id==4 and w.club.total[0]==40,"One championship podium")
	_check(seen==[2,3,0,1],"Every course once, starting on the chosen course")
	w._back()
