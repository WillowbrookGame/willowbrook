extends SceneTree
## Run with --headless --fixed-fps 60. Drive the real player via analog inputs.
const Course := preload("res://game/balloon_climb/course.gd")
const Zone := preload("res://game/balloon_climb/climb.tscn")
const Schema := preload("res://game/network/browser/message_schema.gd")
var zone: Node
var failures := 0
var peak_decks := 0
var peak_specials := 0
var peak_nodes := 0
var full := [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27]
var express := [0,1,2,28,29,6,7,8,9,30,31,15,16,17,18,32,33,22,23,24,25,26,27]

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, why: String) -> void:
	if not value:
		failures+=1
		push_error(why)

func frames(n: int) -> void:
	for i in n: await physics_frame

func _check_boarding_pad() -> void:
	var saved_pad = zone.pad
	zone.pad = preload("res://game/gamepad_state.gd").new()
	zone.boarding = true
	zone._update_lock()
	var button := InputEventJoypadButton.new()
	button.device = 0
	for key in [JOY_BUTTON_X,JOY_BUTTON_A]:
		button.button_index = key
		button.pressed = true
		zone._input(button)
		zone._flight_prompt = true
		zone._input(button)
		check(zone._flight_prompt,"held button must not dismiss the flight")
		button.pressed = false
		zone._input(button)
		button.pressed = true
		zone._input(button)
		check(not zone._flight_prompt,"fresh controller press starts climbing")
		check(not zone._held_jump and zone.player.jump_buffer==0,"starting does not queue a jump")
		button.pressed = false
		zone._input(button)
	zone.boarding = false
	zone.pad = saved_pad
	zone._update_lock()

func _run() -> void:
	var previous := root.scaling_3d_scale
	set_meta("willowbrook_save_override","")
	set_meta("fishing_save_override","")
	set_meta("balloon_arrival",{"character":"female-a","style":"-----"})
	change_scene_to_packed(Zone)
	await scene_changed
	zone = current_scene
	await frames(25)
	_check_boarding_pad()
	check(zone.session.zone=="balloon_climb","session bound")
	check(zone.avatar.get_meta("avatar_id")=="female-a","wear chosen avatar")
	var row := {"id":7,"alias":"test","zone":"balloon_climb","x":1,"y":902.5,"z":-3185,"yaw":0,"moving":true,"grounded":false}
	var world := {"type":"world","zone":"balloon_climb","players":[row],"presence":[{"alias":"test","place":"On Balloon Climb"}]}
	check(Schema.valid(world),"accept summit jump")
	row.y = 920.01
	check(not Schema.valid(world),"reject above the climb")
	row.z = -3211
	row.y = 900
	check(not Schema.valid(world),"reject past station")
	row.y = 36
	row.z = -106
	row.zone = "airfield"
	check(not Schema.valid(world),"do not extend other zones")
	var peers := {}
	for i in 15:
		peers[i+1]={"position":Vector3(i,.1,-2),"alias":"Test","grounded":true,"moving":false,"yaw":.2}
	zone.lite = true
	zone._ghost_timer=0
	zone.session.rows=peers
	zone.session._draw_ghosts(1.0/60.0)
	check(zone.session._ghosts.size()==1,"stagger simultaneous arrivals")
	await frames(10)
	check(zone.session._ghosts.size()==3 and zone.session.rows.size()==15,"preserve all heights but cap full rigs")
	zone.session.rows={}
	await frames(5)
	check(zone.session._ghosts.is_empty(),"remove friends on leave")
	zone._press_jump()
	await frames(20)
	check(zone.can_boost(),"jump rises into the boost window")
	zone._press_jump()
	await frames(14)
	check(not zone.can_boost() and not zone.boost and zone.player.position.y>3,"one air jump per charge")
	zone._restart()
	await frames(20)
	zone._toggle_view()
	check(zone.looking_back and zone.camera.position.z<0,"see a friend behind")
	zone._toggle_view()
	check(Course.FLAGS.size()==52 and Course.STEPS.size()==610,"all legs generated")
	check(Course.at(Course.TOP)==Vector3(0,900,-3185),"station matches server")
	zone.course.phase = 0
	var from := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="): from = arg.get_slice("=",1).to_int()
		if arg.begins_with("--phase="): zone.course.phase = arg.get_slice("=",1).to_float()
	if from>0:
		zone._resume_at_flag(from)
		await frames(12)
		await drive(range(zone.checkpoint,Course.TOP+1),false)
		if not failures: print("PASS late route")
		quit(failures)
		return
	full.append_array(range(34,Course.TOP+1))
	await drive(full,true)
	if failures: quit(1); return
	zone.player.touch_motion = Vector2.UP
	zone._held_jump = true
	await frames(300)
	check(zone.finished and zone.player.is_on_floor() and zone.fireworks==4,"held input stays at orbital celebration")
	check(get_meta("willowbrook_profile").get_stars()==105,"all 105 pickups go to the wallet once")
	zone.player.touch_motion = Vector2.ZERO
	print("Peak decks %d, live special bodies/lasers %d, nodes under course %d"%[peak_decks,peak_specials,peak_nodes])
	zone._restart()
	await frames(20)
	check(zone.best>0 and zone.pins==0 and zone.checkpoint==0 and zone.course.pins[2].visible,"restart keeps best and resets pins")
	await drive(express,false)
	zone._restart()
	await frames(16)
	zone._continue()
	await frames(20)
	check(zone.checkpoint==Course.FLAGS[47] and zone.player.is_on_floor(),"resume final flag")
	zone._retry()
	await frames(18)
	check(zone.surface==Course.FLAGS[47] and zone.falls==1,"restore high flag")
	await drops()
	zone.falls = 1
	zone._resume_at_flag(15)
	await frames(20)
	var honey: int = zone.checkpoint
	await drive([honey,honey+1,honey+2],false)
	await frames(225)
	check(zone.surface==honey and zone.falls==2,"crumble and recover")
	zone._resume_at_flag(23)
	await frames(20)
	var hazard: int = zone.checkpoint+3
	check(zone.course.hit(zone.course.sweepers[hazard].position),"red beam hits")
	check(not zone.course.hit(zone.course.sweepers[hazard].position+Vector3.UP),"jump clears beam")
	zone._restart()
	await frames(20)
	zone._select(-44)
	zone._continue()
	await frames(20)
	check(zone.checkpoint==27,"regroup at a lower unlocked flag")
	var balance: int = get_meta("willowbrook_profile").get_stars()
	await drive([27,34,35,36,37,38,39,40,41],false)
	check(zone.balloon.visible and zone.rescue==41,"two stars earn a rescue")
	zone._miss(false)
	await frames(18)
	check(zone.surface==41 and not zone.balloon.visible and zone.rescue<0,"balloon catches once")
	zone._miss(false)
	await frames(18)
	check(zone.surface==27 and zone.pins==2,"spent balloon returns to flag with stars")
	check(get_meta("willowbrook_profile").get_stars()==balance+2,"rescue neither spends nor duplicates Stars")
	check(zone.highest==47 and zone.best>0,"resuming leaves best and progress intact")
	zone._restart()
	await frames(20)
	zone.player.touch_motion=Vector2.UP
	await frames(15)
	zone.set_zone_modal(true)
	var position: Vector3=zone.player.position
	await frames(15)
	check(zone.player.position==position and zone.player.touch_motion==Vector2.ZERO,"modal freezes motion and clears controls")
	zone.set_zone_modal(false)
	zone._return()
	await scene_changed
	await frames(12)
	var town: Node = current_scene
	check(town.current_zone_id()=="town" and town._at_balloon(),"return at basket")
	check(absf(town.player.global_position.y)<.4 and town.player.is_on_floor(),"Town marker is on walkable ground")
	check(town._interaction_text()=="Balloon Climb","Town shows the climb prompt")
	check(is_equal_approx(previous,root.scaling_3d_scale),"restore 3D scale")
	town._interact()
	await frames(30)
	check(current_scene!=town and current_scene.has_method("network_climb_pose"),"real Town interaction re-enters")
	if not failures: print("PASS Balloon Climb routes, pins, falls, session, peer limit and Town round-trip")
	quit(1 if failures else 0)

func drops() -> void:
	# Miss the edge of a silver split. Verify actual fall recovery and re-centring.
	for pair in [[6,6],[20,19],[50,47]]:
		zone._resume_at_flag(pair[0])
		await frames(18)
		var before: int = zone.falls
		zone.player.touch_motion = Vector2.RIGHT
		for tick in 165:
			await physics_frame
			if zone.falls>before: break
		zone.player.touch_motion = Vector2.ZERO
		await frames(15)
		check(zone.falls==before+1 and zone.surface==Course.FLAGS[pair[1]],"fall setback at flag %d"%(pair[0]+1))
		check(zone.course.active.has(zone.surface) and zone.player.is_on_floor(),"load a distant recovery flag")
		print("Fall from flag ",pair[0]+1," -> ",Course.leg(zone.surface)+1)
	zone._resume_at_flag(49)
	await frames(18)
	var first: int = Course.FLAGS[49]+7
	var now: float = zone.course.phase
	for sample in 360:
		zone.course.phase = now+sample/100.0
		var delay: float = zone.course.launch_window(first-1)
		var eta: float = zone.course.phase+delay+Course.flight(first-1)
		var left: float = zone.course.pulse_left(first,eta)
		check(left>=.37 and left<=zone.course.pulse_on(first)-.18,"pulse cue predicts a solid landing")
	zone.course.phase = now
	var peaks := []
	for n in [0,23,47]:
		zone._resume_at_flag(n)
		await frames(20)
		var h: float = zone.player.position.y
		var peak := 0.0
		zone._press_jump()
		for tick in 140:
			await physics_frame
			peak = maxf(peak,zone.player.position.y-h)
			if peak>0 and zone.player.is_on_floor():
				print("Jump at flag ",n+1," peak %.2f, %.2fs"%[peak,tick/60.0])
				break
		peaks.append(peak)
	check(peaks[0]<peaks[1] and peaks[1]<peaks[2] and peaks[2]>1.85*peaks[0],"feel lighter aloft")
	zone._resume_at_flag(47)
	await frames(20)
	await drive(range(561,586),false)
	check(zone.rescue==581 and zone.anchor==561,"four stars for a single mid-sector catch")
	zone._miss(false)
	await frames(20)
	check(zone.surface==581 and zone.reward_spent,"catch at fourth star")
	zone._miss(false)
	await frames(20)
	check(zone.surface==561 and not zone.balloon.visible,"second fall loses the full stretch")

func drive(route: Array, collect: bool) -> void:
	for n in range(1,route.size()):
		var id: int=route[n]
		var start: int=route[n-1]
		# Walk to a good takeoff spot, then steer in the air. Never set pose or velocity.
		var p := Course.at(id)
		var type := Course.kind(id)
		var duration := Course.flight(start)
		var approach := signf(zone.player.position.x-p.x)
		if approach==0: approach = 1
		if type=="rotor": p.x += approach*1.53
		if type=="gate": p.x += approach*1.78
		var moving: bool = zone.course.shuttles.has(id)
		var initial_falls: int=zone.falls
		if not Course.is_spring(start):
			var reach := 5.7*duration
			for i in 310:
				var t: float = zone.course.phase+duration
				if moving: p.x = Course.at(id).x+zone.course.slide_x(id,t)
				var lateral := Vector2(p.x-zone.player.position.x,p.z-zone.player.position.z)
				var clear := true
				if type in ["sweep","pendulum","rotor"]:
					clear = safe_landing(id,t,approach)
				if type=="pulse": clear = zone.course.launch_window(start)<.001
				if moving and not zone.course.fragile.has(start) and not zone.course.shuttles.has(start):
					clear = lateral.length()<reach+.25
				if start<=33 and id<=33 and lateral.length()>4.6:
					zone.player.touch_motion=lateral.normalized()
				elif not clear:
					zone.player.touch_motion=Vector2.ZERO
				else:
					break
				await physics_frame
			zone._jump()
		for i in 215:
			if Course.kind(start)=="boost" and i==roundi(24/Course.gravity(start)): zone._press_jump()
			if moving: p.x = Course.at(id).x+zone.course.slide_x(id,zone.course.phase+maxf(0,duration-i/60.0))
			var v := Vector2(p.x-zone.player.position.x,p.z-zone.player.position.z)
			var steer := (v*10).limit_length()
			if Course.kind(start)=="gate" and i<11: steer = Vector2.UP
			if Course.kind(start)=="wind": steer.x -= Course.drift(start)/5.7
			zone.player.touch_motion=Vector2.ZERO if Course.is_spring(start) else steer.limit_length()
			await physics_frame
			if zone.surface==id or zone.falls>initial_falls: break
		zone.player.touch_motion=Vector2.ZERO
		if zone.surface!=id:
			print("Miss ",zone.display.flash_text," kind ",Course.kind(id)," target ",p," phase ",zone.course.phase," laser ",zone.course.laser_x(id,zone.course.phase))
			check(false,"Failed %d to %d on %d at %s"%[start,id,zone.surface,zone.player.position])
			return
		if id in Course.FLAGS:
			peak_decks = maxi(peak_decks,zone.course.active.size())
			peak_nodes = maxi(peak_nodes,zone.course.find_children("*","",true,false).size())
			peak_specials = maxi(peak_specials,zone.course.shuttles.size()+zone.course.fragile.size()+zone.course.sweepers.size()+zone.course.obstacles.objects.size()+zone.course.pulses.size())
			check(zone.course.chunks.size()<=3 and zone.course.active.size()<=37,"limit active decks")
			if Course.leg(id)%4==3: print("At ",id," ",Course.NAMES[Course.stage(id)]," ",zone.player.position)
		if collect and id==9:
			zone.player.touch_motion=Vector2.LEFT
			await frames(110)
			zone.player.touch_motion=Vector2.ZERO
			check(zone.falls==1 and zone.checkpoint==9 and zone.surface==9,"fall returns to first flag")
			await frames(20)
	if route.back()!=Course.TOP: return
	check(zone.finished and (zone.resumed or zone.best>0),"summit reached")
	if collect: check(zone.pins==Course.PIN_COUNT,"collect all pins")
	print("Summit in %.2fs, %d pins, best chain %d"%[zone.elapsed,zone.pins,zone.high_chain])

func safe_landing(id: int,t: float,approach: float) -> bool:
	# Time a clear descent and leave enough of a gap to hop away.
	for dt in [-.17,.0,.16]:
		var theta := Course.Obstacles.angle(id,Course.leg(id),t+dt)
		match Course.kind(id):
			"sweep":
				if zone.course.laser_x(id,t+dt)*approach>-.88: return false
			"pendulum":
				if sin(.71*sin(theta))*4*approach> -1.35: return false
			"rotor":
				if absf(sin(theta))<.34 or (Course.leg(id)>=39 and absf(cos(theta))<.34): return false
	return true
