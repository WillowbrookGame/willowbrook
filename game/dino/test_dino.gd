extends SceneTree
const Run := preload("res://game/dino/run.gd")
const Field := preload("res://game/dino/field.gd")
const Book := preload("res://game/dino/journal.gd")
const Room := preload("res://game/dino/room.gd")
const Profile := preload("res://game/progression/profile.gd")
const EXPECTED := [1170433032,2140925099,1299971617,39741250,821269801,205331293,1608066607,2076698949,316856728,941095096,1878022827,327602188,572006840]
const TOW_CHECKS := [1199200936,1986002291,641066300,1713422317,1889426183,211090896,953724272]
var failures := 0
var packets := {}

func _initialize() -> void:
	set_meta("willowbrook_save_override","")
	call_deferred("test")

func check(ok: bool,msg: String) -> void:
	if not ok:
		failures += 1
		push_error(msg)

static func drive(r: Run) -> int:
	var row: Dictionary = r.rows[r.index]
	var d := int(row.at)-r.s
	var goal := int(row.lane)
	if row.kind in Run.HAZARDS:
		var time := r.tick+1+floori((d-272.)/maxi(65,r.v))
		goal = 535 if r.target(r.index,time)<0 else -535
	if row.kind=="fork":goal = -430 if r.hp>=3 else 430
	var err := goal-r.x-int(r.dx*17/10)
	var cmd := 0 if absi(err)<30 else (1 if err<0 else 2)
	if row.kind in Run.WORK and r.tick>=r.retry_at[0] and d<r.window() and (absi(r.x-row.lane)<224 or row.kind=="raptor"):cmd |= 8
	if not r.spotted and d<=2900 and d>=1900:cmd |= 16
	return cmd

static func guide(r: Field) -> int:
	var side := int([100, -100, -100, -100, 80, -100, -80][r.tier])
	var change := int([110,115,70,145,-200,148,-120][r.tier])
	return (101+(side*r.origin_side if r.z<change else 0))<<5

static func reel(r: Field) -> int:
	return 16 if r.tick%46>=38 else 8

func test() -> void:
	var pair := Run.new(0,0,21,2)
	pair.tick = 20
	pair.s = 2340
	pair.v = 65
	pair.step([8,0])
	check(pair.points==0,"Too early for a shot")
	pair.s = 3250
	pair.step([0,8])
	check(pair.amber==11 and pair.credit==[0,1,0,0],"Independent cooldowns and precision bonus")
	var book := Book.new()
	var profile := Profile.new("")
	book.load_profile(profile)
	for mode in [4,5]:
		var task := Field.new(0,mode,77,2)
		for i in 20:task.step([0,0])
		check(not task.win and task.points==0,"Idle crew cannot earn a clear")
		if mode==4:
			for cell in task.goal:
				if task.soil[cell]==1:task.step([cell+33,0])
				if task.done:break
		else:
			for i in 60:task.step([8,0])
			check(task.wedged and task.hp==4,"Head-on wedge ends a healthy jeep's run")
			var stopped := task.z
			for i in 12:task.step([201<<5,8])
			check(task.z==stopped and task.wedged,"No pulling free after a wedge")
		check(task.done and not task.win,"Careless actions can fail")
	for level in 7:
		var rig := Field.new(level,Field.TOW,131+level*37,2)
		var checksum := 0
		while not rig.done and rig.tick<1500:
			rig.step([guide(rig),reel(rig)])
			checksum = (checksum*31+10000+rig.x+7*rig.z+13*rig.hp+17*rig.points+19*rig.amber+23*rig.strain+31*rig.credit[0]+43*rig.force)%2147483647
		check(rig.win and rig.points==2 and checksum==TOW_CHECKS[level],"Tow parity %d, got %d"%[level,checksum])
	var tow := Field.new(0,Field.TOW,91,2)
	while not tow.done:
		tow.step([guide(tow),reel(tow)])
	check(tow.win and tow.credit[0]>=2 and tow.credit[1]>=2,"Credit a guide who taps before the crew reels")
	var lobby := Room.new(func(id,p):packets[id]=p)
	for id in range(1,6):lobby.handle(id,{"alias":"Guest","zone":"dino"},"join",0)
	check(packets[5].action=="busy","Crew limit")
	lobby.leave(1)
	check(packets[2].slot==0,"New captain")
	lobby.handle(2,{"zone":"dino"},"start",0)
	lobby.leave(3)
	lobby.advance(.11)
	check(packets[4].inputs==[0,-1,0],"Fixed seats")
	for l in 13:
		var r := Run.new(l,3 if l>6 else l%3,98401+l*17)
		var sum := 0
		while not r.done and r.tick<3000:
			r.step([drive(r)])
			sum = (sum*31+r.x+7*r.s+13*r.hp+17*r.points+19*r.amber+23*r.shots+31*r.credit[0]+43*r.eggs)%2147483647
		check(sum==EXPECTED[l] and r.win and r.eggs>0,"Parity %d, got %d"%[l,sum])
		var previous := book.gain
		book.settle(r,0,l)
		check(book.gain>previous,"Streak payoff increases even at maximum multiplier")
		check(book.gain>0 and book.cargo>0,"Secured half the haul")
		if l<7:check(book.earned>=Run.PRIZES[l],"First clear")
	check(book.bank() and book.cargo==0,"Bank")
	check(book.unlocked(6,3) and book.data.best==13,"Extinction")
	var reload := Book.new()
	reload.load_profile(profile)
	check(reload.data==book.data,"Persistent journal")
	var idle := Run.new(0,0,8)
	while not idle.done:idle.step([0])
	check(not idle.win,"Idle play cannot win")
	await check_trip()
	unload_current_scene()
	# Give the dummy audio driver a chance to drain in real time.
	OS.delay_msec(260)
	for i in 6:await process_frame
	if not failures:print("PASS Dino Island drives, digs, recoveries, browser parity, family crew, bank and storage")
	quit(int(failures>0))

func check_trip() -> void:
	change_scene_to_file("res://game/airfield/airfield.tscn")
	await scene_changed
	var field := current_scene
	field._board(true)
	# Headless runs do not draw the dispatch board.
	field.display.tickets.resize(6)
	field.display.tickets[5] = Rect2(110,40,200,80)
	field.display.close = Rect2(0,0,38,38)
	for pressed in [true,false]:field._press_ticket(Vector2(12,12),pressed,3)
	check(not field.display.board and not field.flight.trip==5,"Close stays distinct from the new ticket")
	field._board(true)
	for pressed in [true,false]:field._press_ticket(Vector2(156,61),pressed,2)
	check(field.flight.trip==5,"Touch launches the unlicensed Dino flight")
	for i in 1500:
		await physics_frame
		if current_scene!=field:break
	if not current_scene:await scene_changed
	var w := current_scene
	check(w.current_zone_id()=="dino","Guided flight lands at Dino Island")
	if failures:return
	check(w.display.mode=="menu" and w._zone_blocks_world(),"Expedition desk")
	w._command("walk")
	w.player.position = w.park.HUB
	w._interact()
	check(w.display.mode=="menu","Camp trailhead")
	for clip in [w.fx.CAMP,w.fx.JEEP,w.fx.REEL]:
		check(clip.loop and clip.get_length()>1.,"Imported island loop")
	w._command("solo")
	w.fx.mix_island(w.game,.16)
	check(w.fx.motor.stream==w.fx.JEEP and w.fx.motor.playing,"Jeep starts in countdown")
	w._command("pause")
	check(w.fx.quiet and not w.fx.motor.playing and not w.fx.bed.playing,"Pause silences island loops")
	w._command("sound")
	var tick: int = w.game.tick
	w._physics_process(.15)
	check(w.game.tick==tick,"Solo pause freezes the run")
	w._command("resume")
	w.fx.mix_island(w.game,.1)
	w.fx.creature(0)
	check(w.fx.quiet and not w.fx.motor.playing and not w.fx.voices.any(func(v):return v.playing),"Mute lasts through resume")
	w._command("sound")
	w.fx.mix_island(w.game,.1)
	check(w.fx.motor.playing and w.fx.bed.playing,"Unmute restarts loops")
	w._command("menu")
	w._begin([w._local()],0,98401,false,4)
	for level in 7:
		while not w.game.done:
			w._step([drive(w.game)])
			if not w.game.done and w.game.tick%12==0:w.trail.present(.16,w._cmd)
		check(w.display.mode=="results" and w.game.win and w.book.gain>0,"Playable stage %d"%level)
		if not w.book.gain:return
		if level<6:
			w._command("push")
			check(w.game.level==level+1 and w.display.depth==level+1,"Keep driving")
		await process_frame
	var total: int = w.book.data.amber+w.book.cargo
	w._command("bank")
	check(w.book.data.amber==total and w.book.cargo==0 and w.book.data.cleared==127,"Win and bank")
	check(w.book.data.bones==0 and w.book.data.tows==0,"Driving does not award puzzle or recovery progress")
	w._command("site")
	check(w.display.stage==0,"Fossil digs have a separate frontier")
	w._command("solo")
	for level in 7:
		check(w.game is Field and w.game.mode==4 and not w.trail.run,"Separate dig board")
		for j in w.game.marks:w._excavate(j)
		w._command("brush")
		for cell in w.game.goal:w._excavate(cell)
		if level==0:
			check(not w.fx.motor.playing,"Dig site has no engine")
			for clip in [w.fx.PICK,w.fx.BRUSH]:
				check(w.fx.voices.any(func(v):return v.stream==clip),"Distinct tool cues")
		check(w.game.win and w.book.earned==Run.PRIZES[level],"Complete dig %d"%level)
		if not w.game.win:return
		if level<6:w._command("push")
		await process_frame
	w._command("bank")
	w._command("tow")
	check(w.display.stage==0,"Recovery has a separate frontier")
	w._command("solo")
	w.fx.mix_island(w.game,.2)
	check(not w.fx.motor.playing,"Idle winch stays quiet")
	w._step([8])
	w.fx.mix_island(w.game,.2)
	check(w.fx.motor.playing and w.fx.motor.stream==w.fx.REEL,"Reeling starts drum")
	w._step([16])
	w.fx.mix_island(w.game,.2)
	check(not w.fx.motor.playing,"Brake stops drum")
	for i in 100:
		if w.game.done:break
		w._step([8])
	check(w.display.wreck() and not w.game.win and not w.book.gain,"A wedge ends the run without rewards")
	check(not w.fx.motor.playing and w.fx.voices.any(func(v):return v.stream==w.fx.THUD),"Wedge cuts motor and plays impact")
	w._command("retry")
	w.display.boxes["carriage"] = Rect2(100,280,400,64)
	for end in [98.,500.,502.]:
		w._pointer(Vector2(end,300.),1,true)
		w._pointer(Vector2(260.,249.),1,true,true)
		w._pointer(Vector2(260.,249.),1,false)
		check(w._slider==81,"Grab either end of the rail and drag off its edge")
		w._slider = 0
	check(w.display.mode=="run" and w.game.z== -390 and not w.game.started,"Restart from the start line")
	w._command("menu")
	w._command("solo")
	for level in 7:
		while not w.game.done and w.game.tick<1400:
			var g: Field = w.game
			w._step([guide(g)|reel(g)])
			if not g.done and g.tick%20==0:w.station.present(.05)
		check(w.game.win and w.book.earned==Run.PRIZES[level],"Complete recovery %d"%level)
		if not w.game.win:return
		if level<6:w._command("push")
		await process_frame
	w._command("bank")
	check(w.book.data.tows==127 and w.book.data.bones==127,"Independent completion masks")
	w._command("route")
	w._command("nursery")
	var id: int = w.display.specimen
	for i in 3:w._command("crack")
	w._command("food%d"%w.display.DIET[id])
	w._command("release")
	check(bool(w.book.data.released&(1<<id)),"Raise and release a dinosaur")
	w._command("menu")
	w._command("museum")
	w._command("part%d"%w.display.part)
	check(w.book.data.mount!=0,"Add a recovered fossil to the skeleton")
	w._command("menu")
	w._command("paint")
	check(w.book.data.paint==1,"Equip an earned livery")
	w._command("route")
	w._command("route")
	w._command("route")
	w._command("solo")
	check(w.game.mode==3 and w.trail.released==id,"Returned family and endless mode")
	w._command("menu")
	w._command("exit")
	await scene_changed
	check(current_scene.current_zone_id()=="airfield" and current_scene.flight.returned,"Return to the airfield")
